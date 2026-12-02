"""Plot the paired mapped area and extracted slow-corner setup margin."""

import csv
from pathlib import Path
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt


matrix, output = map(Path, sys.argv[1:])
with matrix.open(newline="") as source:
    rows = [row for row in csv.DictReader(source) if row["corner"] == "nom_slow_1p08V_125C"]

labels = ["Unprotected", "Uniform SEC", "TMR", "Split SEC", "Compact SEC"]
colors = ["#798597", "#4c647c", "#4c647c", "#0c7663", "#4c647c"]
figure, axes = plt.subplots(1, 2, figsize=(9, 3.7), layout="constrained")
for axis, values, label in (
    (axes[0], [float(row["synth_cell_area_um2"]) / 1000 for row in rows],
     "Mapped cell area (×10³ µm²)"),
    (axes[1], [float(row["setup_ws_ns"]) for row in rows],
     "Worst setup slack at slow corner (ns)"),
):
    bars = axis.bar(labels, values, color=colors)
    axis.bar_label(bars, fmt="%.2f", padding=3, fontsize=8)
    axis.axhline(0, color="#333333", linewidth=0.6)
    axis.set_ylabel(label)
    axis.margins(y=0.18)
    axis.tick_params(axis="x", labelrotation=35, labelsize=8)
figure.suptitle("Matched SG13G2 APB core comparison at 50 MHz")
figure.savefig(output, dpi=180)
