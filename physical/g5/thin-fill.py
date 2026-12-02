"""Thin dummy shapes in a standalone Magic overlay, preserving routed layers."""

import pya


layout = pya.Layout(True)
layout.read(input_file)
if len(layout.top_cells()) != 1 or not layout.top_cell().name.endswith("_fill_pattern"):
    raise ValueError("Expected the original standalone Magic fill overlay")

for layer_number, value in ((30, m3), (50, m4), (67, m5)):
    percent = int(value)
    if not 0 < percent < 100:
        raise ValueError("Removal percentages must be between 1 and 99")
    layer = layout.find_layer(layer_number, 22)
    if layer is None:
        raise ValueError(f"Missing dummy layer {layer_number}/22")
    removed = 0
    area = 0
    for cell in layout.each_cell():
        shapes = cell.shapes(layer)
        for shape in shapes.each(pya.Shapes.SBoxes | pya.Shapes.SPolygons):
            box = shape.bbox()
            bucket = ((box.left * 73856093) ^ (box.bottom * 19349663)) % 100
            if bucket < percent:
                removed += 1
                area += shape.area()
                shapes.erase(shape)
    if not removed:
        raise ValueError(f"No shapes removed on dummy layer {layer_number}/22")
    print(f"{layer_number}/22: removed {removed} shapes, {area * layout.dbu**2:.3f} um²")
layout.write(output_file)
