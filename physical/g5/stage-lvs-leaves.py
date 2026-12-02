"""Stage unmodified PDK layout leaves and schematic subcircuits for a replay."""

import re
from pathlib import Path

import klayout.db as db


pdk = Path("/pdk/ihp-sg13g2/libs.ref")
output = Path("/work/pdk-lvs-leaves")
output.mkdir(parents=True, exist_ok=True)
for library, names in (
    ("sg13g2_stdcell", ("sg13g2_inv_1",)),
    ("sg13g2_io", ("sg13g2_DCNDiode", "sg13g2_DCPDiode")),
):
    library_path = pdk / library
    layout = db.Layout()
    layout.read(str(library_path / "gds" / f"{library}.gds"))
    schematic = (library_path / "cdl" / f"{library}.cdl").read_text()
    for name in names:
        cell = layout.cell(name)
        if cell is None:
            raise ValueError(f"Missing layout cell {name}")
        options = db.SaveLayoutOptions()
        options.select_cell(cell.cell_index())
        layout.write(str(output / f"{name}.gds"), options)
        pattern = rf"^\.subckt[ \t]+{name}\b.*?^\.ends[^\n]*"
        reference, = re.findall(pattern, schematic, re.I | re.M | re.S)
        (output / f"{name}.cir").write_text("* PDK schematic leaf at the pinned revision.\n" +
                                            reference + "\n.END\n")
        print(name, cell.bbox(), layout.dbu)
