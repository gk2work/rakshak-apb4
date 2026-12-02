"""Export placed pin rectangles and expected nets from a routed OpenDB design."""

import json
from pathlib import Path

import odb


def placed_point(orient, x, y):
    return {
        "R0": (x, y), "R90": (-y, x), "R180": (-x, -y), "R270": (y, -x),
        "MX": (x, -y), "MY": (-x, y), "MXR90": (y, x), "MYR90": (-y, -x),
    }[orient]


database = odb.dbDatabase.create()
odb.read_db(database, "/work/rakshak_chip.odb")
block = database.getChip().getBlock()
endpoints = []
for net in block.getNets():
    for terminal in net.getBTerms():
        boxes = [box for pin in terminal.getBPins() for box in pin.getBoxes()]
        shapes = [[b.getTechLayer().getName(), b.xMin(), b.yMin(), b.xMax(), b.yMax()]
                  for b in boxes]
        endpoints.append([net.getName(), "PIN/" + terminal.getName(), shapes])
    for terminal in net.getITerms():
        instance = terminal.getInst()
        master = instance.getMaster()
        x0, y0 = instance.getOrigin()
        orient = instance.getOrient()
        mterm = terminal.getMTerm()
        shapes = []
        for pin in mterm.getMPins():
            for box in pin.getGeometry():
                # The no-via bondpad terminates the externally exposed top metal.
                # Its lower LEF access rectangles need not contain pad metal.
                if (master.getName() == "bondpad_70x70_novias"
                        and box.getTechLayer().getName() != "TopMetal2"):
                    continue
                a = placed_point(orient, box.xMin(), box.yMin())
                b = placed_point(orient, box.xMax(), box.yMax())
                shapes.append([box.getTechLayer().getName(), x0 + min(a[0], b[0]),
                               y0 + min(a[1], b[1]), x0 + max(a[0], b[0]), y0 + max(a[1], b[1])])
        endpoints.append([net.getName(), instance.getName() + "/" + mterm.getName(), shapes])

if len(endpoints) < 1000 or sum(name.startswith("PIN/") for _, name, _ in endpoints) != 52:
    raise ValueError("Unexpected routed fixture pin inventory")
Path("/work/probes.json").write_text(json.dumps(
    {"units_per_micron": block.getDbUnitsPerMicron(), "endpoints": sorted(endpoints)}, indent=1
) + "\n")
print("Exported", len(endpoints), "placed endpoints")
