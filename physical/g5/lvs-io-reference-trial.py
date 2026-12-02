"""Stage isolated IHP cells and test a schematic-only tap syntax correction."""

import re
from pathlib import Path

import klayout.db as db


PDK = Path("/pdk/ihp-sg13g2/libs.ref")
WORK = Path("/work")
TAP = re.compile(
    r"^X(?P<rest>\S+\s+\S+\s+\S+\s+[pn]tap1\s+[^\n]+)", re.I | re.M
)
BARE_PERIMETER = re.compile(r"(?<=\sP=)3\.16(?=\s|$)", re.I)


def normalize_taps(schematic):
    def replace(match):
        return "R" + BARE_PERIMETER.sub("3.16u", match["rest"])

    return TAP.subn(replace, schematic)


groups = {
    "sg13g2_stdcell": ("sg13g2_inv_1",),
    "sg13g2_io": (
        "sg13g2_io_inv_x1", "sg13g2_io_nand2_x1", "sg13g2_DCNDiode",
        "sg13g2_DCPDiode", "sg13g2_IOPadIn", "sg13g2_IOPadInOut16mA",
        "sg13g2_IOPadOut30mA", "sg13g2_IOPadVdd", "sg13g2_IOPadVss",
        "sg13g2_IOPadIOVdd", "sg13g2_IOPadIOVss",
    ),
}
names = []
for library, cells in groups.items():
    library_path = PDK / library
    layout = db.Layout()
    layout.read(str(library_path / "gds" / f"{library}.gds"))
    model = (library_path / "cdl" / f"{library}.cdl").read_text()
    for name in cells:
        names.append(name)
        work = WORK / name
        work.mkdir()
        options = db.SaveLayoutOptions()
        options.select_cell(layout.cell(name).cell_index())
        layout.write(str(work / "layout.gds"), options)
        stock = f"* Pinned IHP library comparison of {name}\n{model}\n.END\n"
        patched, count = normalize_taps(stock)
        (work / "stock.cdl").write_text(stock)
        (work / "normalized.cdl").write_text(patched)
        print(name, f"{count} tap syntax changes in the library reference")

(work := WORK / "rakshak_chip").mkdir()
schematic = (WORK / "chip-stock.cdl").read_text()
patched, count = normalize_taps(schematic)
if not count or TAP.search(patched):
    raise ValueError("Expected X-form taps in the powered chip reference")
(work / "normalized.cdl").write_text(patched)
print("rakshak_chip", f"{count} tap syntax changes in the full schematic")
(WORK / "cells.txt").write_text("\n".join(names) + "\n")
