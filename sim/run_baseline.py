"""Build and run the G3 scoreboard with the pinned cocotb runner."""

import argparse
from pathlib import Path
from xml.etree import ElementTree

from cocotb_tools.runner import get_runner


root = Path(__file__).resolve().parent.parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("simulator", choices=("verilator", "icarus"))
args = parser.parse_args()
simulator = args.simulator
build_dir = root / "build" / f"g3-{simulator}"
runner = get_runner(simulator)
runner.build(
    sources=[root / "rtl" / name for name in ("rakshak_apb_access.sv", "rakshak_apb_baseline.sv")],
    hdl_toplevel="rakshak_apb_baseline",
    build_dir=build_dir,
    timescale=("1ns", "1ps"),
)
results = runner.test(
    hdl_toplevel="rakshak_apb_baseline",
    test_module="test_baseline",
    test_dir=build_dir,
    build_dir=build_dir,
    seed=20261201,
    results_xml="results.xml",
)
cases = ElementTree.parse(results).findall(".//testcase")
if not cases or any(list(case) for case in cases):
    raise SystemExit(f"Baseline simulation failed or skipped checks. Inspect {results}")
