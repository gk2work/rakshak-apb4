"""Compare observed GDS metal connectivity at the routed fixture's pin rectangles."""

import argparse
from collections import defaultdict
import csv
import json
from pathlib import Path
import sys

import klayout.db as db


METALS = dict(zip(("Metal1", "Metal2", "Metal3", "Metal4", "Metal5", "TopMetal1", "TopMetal2"),
                  (8, 10, 30, 50, 67, 126, 134), strict=True))
VIAS = (19, 29, 49, 66, 125, 133)
BRIDGES = {
    "short": ((368000, 104000, 450000, 106000), {"DATA_PAD[0]", "DATA_PAD[1]"}),
    "ground-short": ((105000, 1351000, 1615000, 1353000), {"VSS", "IOVSS"}),
}

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("gds")
parser.add_argument("probes", type=Path)
parser.add_argument("results", type=Path)
parser.add_argument("--control", choices=("open", *BRIDGES))
args = parser.parse_args()

layout = db.Layout()
layout.read(args.gds)
top = layout.cell("rakshak_chip")
if top is None:
    raise ValueError("Missing layout top")
expected = json.loads(args.probes.read_text())
endpoints = expected["endpoints"]
control_nets = {"open": {"_0001_"}, **{name: nets for name, (_, nets) in BRIDGES.items()}}
if args.control:
    endpoints = [row for row in endpoints if row[0] in control_nets[args.control]]
scale = 1 / (expected["units_per_micron"] * layout.dbu)
if args.control in BRIDGES:
    coordinates, _ = BRIDGES[args.control]
    layer = layout.layer(METALS["TopMetal2"], 0)
    top.shapes(layer).insert(db.Box(*(round(p * scale) for p in coordinates)))
elif args.control == "open":
    # Cut the first vertical Metal2 branch on routed signal _0001_ in the final DEF.
    layer = layout.layer(METALS["Metal2"], 0)
    gap = db.Box(*(round(p * scale) for p in (833940, 730000, 834540, 730200)))
    shapes = top.shapes(layer)
    cut = 0
    for shape in list(shapes.each_overlapping(gap)):
        geometry = shape.polygon
        if geometry is None:
            raise ValueError("Unexpected non-polygon in the open control")
        conductor = db.Region(geometry)
        if (conductor & db.Region(gap)).is_empty():
            continue
        remaining = conductor - db.Region(gap)
        shape.delete()
        shapes.insert(remaining)
        cut += 1
    if cut != 1:
        raise ValueError(f"Open control cut {cut} polygons instead of one")

extractor = db.LayoutToNetlist(top.begin_shapes_rec(layout.layer(8, 0)))
regions = []
for name, layer in METALS.items():
    drawing = extractor.make_polygon_layer(layout.layer(layer, 0), name + "_drawing")
    fill = extractor.make_polygon_layer(layout.layer(layer, 22), name + "_fill")
    slit = extractor.make_polygon_layer(layout.layer(layer, 24), name + "_slit")
    conductor = (drawing + fill) - slit
    extractor.register(conductor, name)
    extractor.connect(conductor)
    regions.append(conductor)
for index, layer in enumerate(VIAS):
    via = extractor.make_polygon_layer(layout.layer(layer, 0), f"via_{layer}")
    extractor.connect(regions[index], via)
    extractor.connect(via, regions[index + 1])
extractor.extract_netlist()

layers = dict(zip(METALS, regions, strict=True))
components = defaultdict(set)
groups = defaultdict(set)
missing = []
ambiguous = []
local = []
with args.results.open("w", newline="") as stream:
    writer = csv.writer(stream)
    writer.writerow(("expected_net", "endpoint", "mask_components"))
    for expected_net, endpoint, boxes in endpoints:
        observed = set()
        for metal, x1, y1, x2, y2 in boxes:
            if metal not in layers:
                continue
            center = db.Point(round((x1 + x2) * scale / 2), round((y1 + y2) * scale / 2))
            net = extractor.probe_net(layers[metal], center)
            if net is not None:
                observed.add((net.circuit().name, net.cluster_id))
        writer.writerow((expected_net, endpoint, " ".join(f"{cell}:{i}" for cell, i in sorted(observed))))
        if not observed:
            missing.append(endpoint)
        if len(observed) > 1:
            ambiguous.append(endpoint)
        if any(cell != top.name for cell, _ in observed):
            local.append(endpoint)
        for component in observed:
            components[component].add(expected_net)
            groups[expected_net].add(component)

split = {net: ids for net, ids in groups.items() if len(ids) > 1}
merged = {component: names for component, names in components.items() if len(names) > 1}
print(f"Probed {len(endpoints)} endpoints across {len(groups)} observed expected nets")
print(f"Missing endpoints: {len(missing)}")
print(f"Endpoints spanning multiple components: {len(ambiguous)}")
print(f"Endpoints with unresolved hierarchical components: {len(local)}")
print(f"Expected nets split across components: {len(split)}")
print(f"Components with multiple expected nets: {len(merged)}")
for key, examples in (("missing", missing), ("ambiguous", ambiguous), ("split", sorted(split)),
                      ("merged", sorted(tuple(sorted(names)) for names in merged.values()))):
    print(f"{key} examples: {examples[:10]}")
if args.control in BRIDGES:
    if not any(control_nets[args.control] <= names for names in merged.values()):
        print("Short control did not merge both targeted pads", file=sys.stderr)
        sys.exit(2)
elif args.control == "open":
    if "_0001_" not in split:
        print("Open control did not split the targeted net", file=sys.stderr)
        sys.exit(2)
if args.control:
    print(f"Confirmed the intended {args.control} control")
sys.exit(bool(missing or ambiguous or local or split or merged))
