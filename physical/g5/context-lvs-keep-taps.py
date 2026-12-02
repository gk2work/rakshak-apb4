"""Build a context-expanded CDL without merging tap or supply connectivity."""

import importlib.util
from pathlib import Path
import re
import sys


path = Path("/work/scripts/lvs_top.py")
spec = importlib.util.spec_from_file_location("lvs_top", path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
original_config = module.load_config


def config_without_rail_join():
    config = original_config()
    config.pop("join", None)
    return config


# Keep the pinned helper's hierarchy expansion and preserve all taps as devices.
module.load_config = config_without_rail_join
module.tap_merge = lambda block, substrate: None
module.main()

reference = Path(sys.argv[sys.argv.index("-o") + 1])
reference_text = reference.read_text()
pattern = re.compile(r"^X(\S+ +\S+ +\S+ +[pn]tap1 +[^\n]+)", re.M | re.I)
result, taps = pattern.subn(
    lambda match: "R" + re.sub(r"\bP=3\.16(?=\s|$)", "P=3.16u", match[1], flags=re.I),
    reference_text,
)
if not taps:
    raise ValueError("No tap calls left to normalize")
top = next(line for line in result.splitlines() if line.startswith(".SUBCKT rakshak_chip "))
if not {"VSS", "IOVSS"} <= set(top.split()[2:]):
    raise ValueError("The reference collapsed core and I/O ground ports")
reference.write_text(result)
print(f"Preserved {taps} tap devices and both external ground ports")
