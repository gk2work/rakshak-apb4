"""Compare the streamed I/O definitions against pinned library mask geometries."""

import csv
import sys

import klayout.db as db


def read(path):
    layout = db.Layout()
    layout.read(path)
    return layout


stream = read(sys.argv[1])
library = read(sys.argv[2])
if stream.dbu != library.dbu:
    raise ValueError("GDS database units differ")
layers = sorted({(i.layer, i.datatype) for lay in (stream, library) for i in lay.layer_infos()})
writer = csv.writer(sys.stdout, lineterminator="\n")
writer.writerow(("cell", "mask_layers_compared", "geometry_mismatches"))
used = set()
failed = set()
top = stream.cell("rakshak_chip")
if top is None:
    raise ValueError("Missing chip top")
for index in sorted(top.called_cells(), key=lambda k: stream.cell(k).name):
    physical = stream.cell(index)
    original = library.cell(physical.name)
    if original is None:
        continue
    used.add(physical.name)
    differences = []
    populated = 0
    for layer, purpose in layers:
        mask = db.Region(physical.begin_shapes_rec(stream.layer(layer, purpose)))
        model = db.Region(original.begin_shapes_rec(library.layer(layer, purpose)))
        if mask.is_empty() and model.is_empty():
            continue
        populated += 1
        if not (mask ^ model).is_empty():
            differences.append(f"{layer}/{purpose}")
    if differences:
        failed.add(physical.name)
    writer.writerow((physical.name, populated, " ".join(differences)))
if len(used) < 7:
    raise ValueError(f"Expected at least the seven used I/O pad types, found {len(used)}")
sys.exit(bool(failed))
