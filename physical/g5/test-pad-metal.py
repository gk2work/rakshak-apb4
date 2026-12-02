"""Build positive and cross-layer-short controls for check-pad-metal.lvs."""

from pathlib import Path
import sys

import klayout.db as db


directory = Path(sys.argv[1])
directory.mkdir(parents=True, exist_ok=True)
layout = db.Layout()
layout.dbu = 0.001
top = layout.create_cell("rakshak_chip")
top_metal = top.shapes(layout.layer(134, 0))
labels = top.shapes(layout.layer(134, 25))
metal_below = top.shapes(layout.layer(126, 0))
vias = top.shapes(layout.layer(133, 0))
names = [f"DATA_PAD[{i}]" for i in range(32)] + [f"REQ_PAD[{i}]" for i in range(12)]
names += ["RESP_PAD[0]", "RESP_PAD[1]", "CLK_PAD", "RESET_N_PAD",
          "VDD", "VSS", "IOVDD", "IOVSS"]
for i, name in enumerate(names):
    x = i * 10000
    top_metal.insert(db.Box(x, 0, x + 4000, 4000))
    labels.insert(db.Text(name, x + 2000, 2000))
layout.write(str(directory / "distinct.gds"))

# Bridge the two ground pads through TopVia2 and TopMetal1.
ground_positions = [names.index(label) * 10000 for label in ("VSS", "IOVSS")]
metal_below.insert(db.Box(min(ground_positions), 0, max(ground_positions) + 4000, 4000))
for x in ground_positions:
    vias.insert(db.Box(x + 1000, 1000, x + 3000, 3000))
layout.write(str(directory / "ground-short.gds"))
