"""Translate a powered Rakshak netlist to CDL with PDK pin ordering."""

import argparse
import collections
import json
import os
from pathlib import Path
import re
import subprocess


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("netlist", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--top", choices=("rakshak_chip", "rakshak_bench"), default="rakshak_chip")
args = parser.parse_args()
netlist, output = args.netlist.resolve(), args.output.resolve()
pdk = Path(os.environ["G5_PDK_ROOT"])
pin = "89d42ee6d2fd9b50b86a1aada6fee6673c3e6008"
if (pdk / "ciel/ihp-sg13/current").read_text().strip() != pin:
    raise SystemExit("Use the pinned SG13G2 PDK")
libraries = pdk / "ihp-sg13g2/libs.ref"
library_names = ["sg13g2_stdcell"]
if args.top == "rakshak_chip":
    library_names.append("sg13g2_io")
models = [(libraries / lib / "cdl" / f"{lib}.cdl").read_text() for lib in library_names]
pins = {}
for model in models:
    for definition in re.finditer(r"^\.subckt[ \t]+(\S+)[ \t]+(.+)$",
                                  re.sub(r"\n\+", " ", model), re.IGNORECASE | re.MULTILINE):
        pins[definition[1].lower()] = definition[2].split()

json_path = output.with_suffix(".json")
subprocess.run(["yosys", "-Q", "-q", "-p", f'read_verilog "{netlist}"; write_json "{json_path}"'],
               check=True)
top = json.loads(json_path.read_text())["modules"][args.top]
nets = {}
for port, description in top["ports"].items():
    bits = description["bits"]
    for index, bit in enumerate(bits):
        name = f"{port}[{index}]" if len(bits) > 1 else port
        if not isinstance(bit, int) or bit in nets:
            raise ValueError(f"Unexpected top-level alias {name}")
        nets[bit] = name

subcircuit = [f".SUBCKT {args.top} " + " ".join(nets.values())]
bondpads = []
dummy_outputs = 0
for index, cell in enumerate(top["cells"].values(), 1):
    kind = cell["type"]
    connections = {name.lower(): bits for name, bits in cell["connections"].items()}
    if kind == "bondpad_70x70_novias" and set(connections) == {"pad"}:
        bit, = connections["pad"]
        bondpads.append(nets[bit])
        continue
    arguments = []
    ordered = pins[kind.lower()]
    difference = set(connections) ^ {name.lower() for name in ordered}
    if difference and (kind != "sg13g2_inv_1" or difference != {"y"} or "y" in connections):
        raise ValueError(f"{kind}: inconsistent pin mapping {difference}")
    for name in ordered:
        if name.lower() not in connections:
            # OpenROAD CTS connects only the input of these dummy loads.
            arguments.append(f"NC{index}")
            dummy_outputs += 1
            continue
        bit, = connections[name.lower()]
        if not isinstance(bit, int):
            raise ValueError(f"Unexpected literal {bit} on {kind}.{name}")
        arguments.append(nets.get(bit, f"N{bit}"))
    subcircuit.append(f"X{index} " + " ".join(arguments) + f" {kind}")

if args.top == "rakshak_chip":
    if len(bondpads) != 52 or collections.Counter(bondpads) != collections.Counter(nets.values()):
        raise ValueError("The 52 one-terminal physical bondpads must cover exactly the external nets")
elif bondpads:
    raise ValueError("The standalone core cannot contain bondpads")
subcircuit.append(f".ENDS {args.top}")
output.write_text("\n".join(["* Powered Rakshak schematic with pinned IHP CDL device models.",
                              *subcircuit, *models, ".END", ""]))
print(f"Exported {len(nets)} pins and {len(subcircuit)-2} instances. "
      f"Physical one-terminal bondpads: {len(bondpads)}. Open CTS dummy outputs: {dummy_outputs}.")
