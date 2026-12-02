"""Verify the generic production netlist implements every modeled Q site."""

import json
import os
from pathlib import Path
import subprocess


root = Path(__file__).resolve().parent.parent
top = "rakshak_apb_protected"
variants = {"uniform": 104, "tmr": 291, "split": 109, "compact": 103}
build = root / "build"
build.mkdir(exist_ok=True)
yosys = os.environ.get("YOSYS", "yosys")
subprocess.run([yosys, "-V"], check=True)
sources = " ".join(f"rtl/rakshak_{name}.sv"
                   for name in ("apb_access", "hamming", "state_code", "apb_protected"))
apb_ports = {"PCLK", "PRESETn", "PSEL", "PENABLE", "PWRITE", "PADDR",
             "PWDATA", "PSTRB", "PPROT", "PREADY", "PSLVERR", "PRDATA"}

for variant, (name, count) in enumerate(variants.items()):
    stem = f"build/g4-audit-{name}"
    command = (f"read_verilog -sv {sources}; hierarchy -top {top} -chparam VARIANT {variant}; "
               f"synth -top {top} -flatten; check -assert; write_json {stem}.json")
    print(command, flush=True)
    subprocess.run([yosys, "-Q", "-q", "-l", f"{stem}.log", "-p", command],
                   cwd=root, check=True)
    with (root / f"{stem}.json").open() as file:
        netlist = json.load(file)["modules"][top]
    storage = netlist["netnames"]["storage"]["bits"]
    assert set(netlist["ports"]) == apb_ports, (name, netlist["ports"])
    assert all(isinstance(bit, int) for bit in storage), name
    assert len(storage) == len(set(storage)) == count, name

    flops = [cell for cell in netlist["cells"].values() if "Q" in cell["connections"]]
    flop_bits = [bit for cell in flops for bit in cell["connections"]["Q"]]
    assert all(cell["type"] in {"$_SDFF_PN0_", "$_SDFFE_PN0P_"} for cell in flops), name
    assert len(flop_bits) == count and set(storage) == set(flop_bits), name
    print(f"PASS {name}: {count} independent Q outputs, APB-only production ports.")
