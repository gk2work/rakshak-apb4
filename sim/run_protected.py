"""Run the protected-variant scoreboard under Verilator."""

import argparse
from pathlib import Path
from xml.etree import ElementTree

from cocotb_tools.runner import get_runner


root = Path(__file__).resolve().parent.parent
variants = ("uniform", "tmr", "split", "compact")
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("variant", choices=variants)
args = parser.parse_args()
build_dir = root / "build" / f"g4-sim-{args.variant}"
top = "rakshak_apb_protected"
runner = get_runner("verilator")
runner.build(
    sources=[root / "rtl" / f"rakshak_{name}.sv"
             for name in ("apb_access", "hamming", "state_code", "apb_protected")],
    hdl_toplevel=top,
    defines={"RAKSHAK_VERIFY": 1},
    parameters={"VARIANT": variants.index(args.variant)},
    build_dir=build_dir,
    timescale=("1ns", "1ps"),
)
results = runner.test(
    hdl_toplevel=top,
    test_module="test_protected",
    test_dir=build_dir,
    build_dir=build_dir,
    seed=20261201,
    results_xml="results.xml",
)
cases = ElementTree.parse(results).findall(".//testcase")
if len(cases) != 2 or any(list(case) for case in cases):
    raise SystemExit(f"Protected simulation failed or skipped checks. Inspect {results}")
