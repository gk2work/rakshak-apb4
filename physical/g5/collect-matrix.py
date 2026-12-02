"""Read the mapped-state and post-route reports from the matched APB runs."""

import csv
import json
from pathlib import Path
import sys


root = Path(__file__).resolve().parents[2]
runs = root / "build/g5/runs"
cases = {"baseline": 64, "uniform": 104, "tmr": 291, "split": 109, "compact": 103}
corners = ("nom_fast_1p32V_m40C", "nom_typ_1p20V_25C", "nom_slow_1p08V_125C")
writer = csv.writer(sys.stdout, lineterminator="\n")
writer.writerow(("variant", "mapped_q_bits", "synth_cell_count", "synth_cell_area_um2",
                 "postroute_stdcell_area_um2", "corner", "setup_ws_ns", "hold_ws_ns",
                 "setup_tns_ns", "hold_tns_ns",
                 "setup_violations", "hold_violations", "vectorless_power_mw",
                 "route_drc_count"))

for name, count in cases.items():
    run = runs / f"core-{name}"
    synth_dir, = run.glob("*-yosys-synthesis")
    sta_dir, = run.glob("*-openroad-stapostpnr")
    mapped = json.loads((synth_dir / "rakshak_bench.nl.v.json").read_text())
    top = mapped["modules"]["rakshak_bench"]
    flops = [cell for cell in top["cells"].values() if "Q" in cell["connections"]]
    if any(cell["type"] != "sg13g2_dfrbpq_1" for cell in flops):
        raise ValueError(f"{name} mapped to an unexpected state cell")
    sites = [bit for cell in flops for bit in cell["connections"]["Q"]]
    if len(sites) != count or len(set(sites)) != count or not all(isinstance(site, int) for site in sites):
        raise ValueError(f"{name} has {len(set(sites))} distinct mapped Q outputs, expected {count}")

    synth = json.loads((synth_dir / "state_out.json").read_text())["metrics"]
    sta = json.loads((sta_dir / "state_out.json").read_text())["metrics"]
    for corner in corners:
        values = [sta[f"timing__{metric}__corner:{corner}"] for metric in (
            "setup__ws", "hold__ws", "setup__tns", "hold__tns",
            "setup_vio__count", "hold_vio__count",
        )]
        # LibreLane records the standard OpenSTA vectorless report per PVT corner.
        totals = [line.split() for line in (sta_dir / corner / "power.rpt").read_text().splitlines()
                  if line.startswith("Total")]
        total, = totals
        writer.writerow((name, len(sites), synth["design__instance__count"],
                         synth["design__instance__area"], sta["design__instance__area__stdcell"],
                         corner, *values, float(total[4]) * 1000,
                         sta["route__drc_errors"]))
