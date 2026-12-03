"""Build the miniature display shed in Godot metres, then export as glTF."""
from pathlib import Path
import sys
import bpy

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)


def paint(name, hex_color, metallic=0, roughness=.8):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    channels = [int(hex_color[i:i+2], 16) / 255 for i in (0, 2, 4)]
    linear = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in channels]
    shader.inputs["Base Color"].default_value = (*linear, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return material


def block(name, center, size, material):
    x, up, depth = center
    wide, tall, deep = size
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -depth, up))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (wide, deep, tall)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    return obj


brick = paint("Rosewood brick", "744D42")
brick_lit = paint("Fired clay", "98674F")
brick_dark = paint("Dark fired clay", "60453B")
mortar = paint("Shadow mortar", "483831")
iron = paint("Deep petrol enamel", "24433E", .14, .56)
brass = paint("Oiled copper", "B9834D", .35, .55)
wood = paint("Oiled oak", "875C3D")
wood_end = paint("Endgrain", "5B3A2D")
sills = paint("Chipped limestone", "AE8B69")
glass = paint("Honeyed glazing", "D4A064", .12, .33)
glass_dusk = paint("Dusk glazing", "A97C53", .13, .4)
stone = [paint("Floor tile " + v, v) for v in ("5D5550", "635951", "716150", "665B4D")]
canvas = paint("Workshop canvas", "9B8060")
lamp = paint("Porcelain", "F8C87D", 0, .35)
plinth_radius = 1.32
floor_level = -.27

block("Floor slab", (0, floor_level - .10, 0), (9, .20, 8), mortar)
for row in range(11):
    for column in range(12):
        x, z = (column - 5.5) * .68, (row - 5) * .68
        if abs(x) < plinth_radius - .35 and abs(z) < plinth_radius - .35:
            continue
        block("Sandstone paver", (x, floor_level + .012, z), (.662, .024, .662),
              stone[(column * 13 + row * 7 + column * row) % len(stone)])

back_face = -1.89
for center_x, opening_width in [(-2.12, 1.62), (0, 1.64), (2.12, 1.62)]:
    block("Window opening shadow", (center_x, 1.43, back_face - .065),
          (opening_width + .13, 1.46, .14), iron)
    for row in range(3):
        for column in range(4):
            x = center_x + (column - 1.5) * (opening_width / 4)
            up = 1.43 + (row - 1) * .39
            block("Window pane", (x, up, back_face + .012), (opening_width / 4 - .033, .36, .03),
                  glass if (row + column) % 4 else glass_dusk)
    block("Stone sill", (center_x, .79, back_face + .08), (opening_width + .22, .12, .24), sills)
    block("Pressed lintel", (center_x, 2.08, back_face + .036), (opening_width + .22, .13, .20), sills)
block("Lower wall mortar bed", (0, .30, back_face - .12), (7.2, 1.12, .24), mortar)
for row in range(7):
    for column in range(18):
        x = (column - 8.5) * .40 + (.2 if row % 2 else 0)
        block("Lower fired brick", (x, -.19 + row * .162, back_face + .015), (.386, .146, .054),
              [brick, brick, brick_lit, brick_dark][(column * 5 + row * 3 + column * row) % 4])
block("Upper wall", (0, 2.70, back_face - .10), (7.2, .82, .24), brick)
for x in (-3.22, -1.06, 1.06, 3.22):
    block("Timber pilaster", (x, 1.44, back_face + .085), (.24, 3.38, .24), wood_end)
    block("Pilaster foot", (x, -.13, back_face + .112), (.38, .22, .37), sills)
    block("Copper collar", (x, .85, back_face + .09), (.28, .075, .26), brass)
block("Lintel beam", (0, 2.40, back_face + .085), (7.15, .18, .23), wood_end)
block("Workshop plaque", (-.54, 1.57, back_face + .218), (1.74, .29, .088), brass)
block("Enamel plaque face", (-.54, 1.57, back_face + .274), (1.67, .226, .029), iron)
block("Copper kickplate", (0, .075, back_face + .10), (7.0, .074, .065), brass)

for x in (-2.10, 1.45):
    block("Lamp bracket", (x, 2.73, back_face + .26), (.047, .062, .50), iron)
    block("Lamp cap", (x, 2.675, back_face + .48), (.27, .09, .25), brass)
    block("Lamp shade", (x, 2.602, back_face + .48), (.19, .072, .17), lamp)

for x, z, scale in [(-1.43, -.92, 1.0), (-1.83, -1.23, .78), (1.34, -1.22, .83)]:
    width, height, depth = .36 * scale, .32 * scale, .33 * scale
    center = floor_level + height * .5
    block("Crate body", (x, center, z), (width, height, depth), wood)
    for delta in (-.132, .132):
        block("Crate face batten", (x + scale * delta, center, z + depth * .5 + .006),
              (.048 * scale, height, .022), wood_end)
    block("Crate label", (x, center + .034, z + depth * .5 + .009), (.11, .06, .023), canvas)

bench_x = 1.57
for x in (bench_x - .26, bench_x + .26):
    for z in (-1.54, -1.25):
        block("Bench leg", (x, -.042, z), (.061, .42, .061), iron)
block("Workbench", (bench_x, .191, -1.40), (.69, .095, .43), wood)
block("Copper tool case", (bench_x + .14, .281, -1.41), (.25, .083, .22), brass)
block("Tool case handle", (bench_x + .14, .327, -1.40), (.09, .026, .036), wood_end)

# Join the visible panes by material for inexpensive Web rendering.
batches = {}
for obj in bpy.context.scene.objects:
    batches.setdefault(obj.data.materials[0].name, []).append(obj)
for label, parts in batches.items():
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    parts[0].name = label

bpy.ops.export_scene.gltf(filepath=str(Path(sys.argv[-1])), export_format="GLB",
                          export_yup=True, export_animations=False, export_cameras=False,
                          export_lights=False, export_extras=False)

