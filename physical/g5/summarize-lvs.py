"""Report circuit and object comparison statuses saved by KLayout."""

import argparse
from collections import Counter
import csv
import gzip
from pathlib import Path
import shutil
import sys
import tempfile

import klayout.db as db


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("database", type=Path)
parser.add_argument("--require-top", help="Return failure unless this layout circuit matched")
args = parser.parse_args()
source = args.database
comparison = db.LayoutVsSchematic()
if source.suffix == ".gz":
    with tempfile.TemporaryDirectory() as temp:
        expanded = Path(temp) / "mask.lvsdb"
        with gzip.open(source, "rb") as compressed, expanded.open("wb") as output:
            shutil.copyfileobj(compressed, output)
        comparison.read(str(expanded))
else:
    comparison.read(str(source))

xref = comparison.xref()
writer = csv.writer(sys.stdout, lineterminator="\n")
writer.writerow(("layout_cell", "schematic_cell", "status", "pin_pairs", "net_pairs",
                 "device_pairs", "subcircuit_pairs"))
top_matches = 0
for pair in xref.each_circuit_pair():
    left, right = pair.first(), pair.second()
    if left and left.name == args.require_top and str(pair.status()) == "Match":
        top_matches += 1
    counts = []
    for iterator in (xref.each_pin_pair, xref.each_net_pair, xref.each_device_pair,
                     xref.each_subcircuit_pair):
        statuses = Counter(str(item.status()) for item in iterator(pair))
        counts.append(" ".join(f"{key}={n}" for key, n in sorted(statuses.items())))
    writer.writerow((left.name if left else "", right.name if right else "", str(pair.status()),
                     *counts))

if args.require_top and top_matches != 1:
    sys.exit(f"Expected one exact LVS match for {args.require_top}, found {top_matches}")
