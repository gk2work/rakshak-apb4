"""Exercise the actual SG13G2 synthesis netlist and its distinct Q sites."""

import json
import os
from pathlib import Path
import re
import subprocess
import sys


root = Path(__file__).resolve().parents[2]
pdk = Path(os.environ["G5_PDK_ROOT"])
pin = "89d42ee6d2fd9b50b86a1aada6fee6673c3e6008"
if (pdk / "ciel/ihp-sg13/current").read_text().strip() != pin:
    raise SystemExit("Wrong SG13G2 PDK revision")
liberty = pdk / "ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib"
build = root / "build/g5"
variants = {"baseline": 64, "uniform": 104, "tmr": 291, "split": 109, "compact": 103}
# Liberty produces zero-delay cell functions, including the asynchronous
# reset model. Icarus cannot drive the PDK timing model's delayed inputs.
models = build / "mapped_models.v"
subprocess.run(["yosys", "-Q", "-q", "-p",
                f'read_liberty -ignore_miss_func "{liberty}"; write_verilog -noattr "{models}"'],
               check=True)

for variant in sys.argv[1:] or variants:
    expected = variants[variant]
    synth, = (build / "runs" / f"core-{variant}").glob("*-yosys-synthesis")
    top = json.loads((synth / "rakshak_bench.nl.v.json").read_text())["modules"]["rakshak_bench"]
    cells = {name: cell for name, cell in top["cells"].items() if "Q" in cell["connections"]}
    sites = [site for cell in cells.values() for site in cell["connections"]["Q"]]
    if len(cells) != expected or len(sites) != expected or len(set(sites)) != expected:
        raise ValueError(f"{variant}: expected {expected} distinct Q outputs")
    netlist = synth / "rakshak_bench.nl.v"
    instances = re.findall(r"^  sg13g2_dfrbpq_1 (\w+) \($", netlist.read_text(), re.MULTILINE)
    if len(set(instances)) != expected or any(cell["type"] != "sg13g2_dfrbpq_1"
                                             for cell in cells.values()):
        raise ValueError(f"{variant}: mapped Verilog and JSON disagree on the flip-flops")

    names = sorted(instances) if variant != "baseline" else []
    include = [f"localparam integer INJECTIONS = {len(names)};"]
    include += ["task inject(input integer site);", "    case (site)"]
    for index, path in enumerate(names):
        q = f"dut.{path}.Q"
        include.append(f"        {index}: if ({q} === 1'b0) force {q} = 1'b1; "
                       f"else if ({q} === 1'b1) force {q} = 1'b0; "
                       'else $fatal(1, "Unknown uncorrupted Q");')
    include += ["    endcase", "endtask",
                "task restore(input integer site);", "    case (site)"]
    include += [f"        {index}: release dut.{path}.Q;" for index, path in enumerate(names)]
    if not names:
        include += ["        default: ;"]
        include.insert(3, "        default: ;")
    include += ["    endcase", "endtask"]
    (build / "mapped_sites.svh").write_text("\n".join(include) + "\n")
    output = build / f"mapped-{variant}"
    print(f"{variant}: {expected} distinct mapped Q outputs", flush=True)
    subprocess.run(["iverilog", "-g2012", "-s", "mapped_tb", "-I", str(build),
                    "-o", str(output), str(models),
                    str(netlist), str(root / "physical/g5/mapped_tb.sv")], check=True)
    subprocess.run(["vvp", str(output)], check=True)
