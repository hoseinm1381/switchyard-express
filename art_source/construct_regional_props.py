"""Build low-poly regional vignettes with ground pivots and a single palette surface."""

from math import cos, pi, sin
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from construct_railway_3d import OUTPUT, bake_palette, box, cylinder, export, group, material


def ball(name, xyz, radii, finish, subdivisions=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1, location=xyz)
    obj = bpy.context.object
    obj.name = name
    obj.scale = radii
    obj.data.materials.append(finish)
    return obj


def cottage(p):
    parts = [box("Stone footing", (0, 0, .045), (1.23, .87, .09), p["stone"]),
             box("Plaster walls", (0, 0, .355), (1.12, .76, .53), p["cream"])]
    for side in (-1, 1):
        roof = box("Clay roof slope", (side * .319, 0, .759), (.73, .92, .075), p["roof"])
        roof.rotation_euler.y = side * .47
        parts.append(roof)
        for index in range(4):
            x = side * (.11 + index * .153)
            parts.append(box("Tile course", (x, 0, .956 - abs(x) * .51), (.022, .932, .029), p["tile"]))
    parts.extend([box("Cottage door", (.02, -.388, .264), (.21, .032, .36), p["wood"]),
                  box("Flue", (.32, .20, .863), (.146, .15, .27), p["tile"]),
                  box("Flue cap", (.32, .20, 1.003), (.191, .192, .041), p["stone"])])
    for x in (-.34, .34):
        parts.extend([box("Window frame", (x, -.39, .423), (.22, .04, .19), p["wood"]),
                      box("Window glass", (x, -.414, .423), (.153, .012, .126), p["gold"]),
                      box("Planter", (x, -.439, .296), (.28, .116, .086), p["wood"])])
        for n in range(3):
            parts.append(ball("Window box flowers", (x + (n - 1) * .071, -.449, .359),
                              (.039, .037, .044), p["pink"]))
    return parts


def wetland(p):
    parts = [ball("Low mossy bank stone", (-.281, .04, .108), (.35, .26, .126), p["moss"]),
             ball("Bank shale", (.30, .105, .086), (.31, .21, .09), p["stone"]),
             box("Weathered platform", (.02, -.024, .078), (.67, .47, .11), p["wood"])]
    for x in (-.20, .24):
        parts.extend([box("Water landing support", (x, -.17, .067), (.079, .076, .132), p["iron"]),
                      box("Mooring post", (x, -.17, .145), (.064, .066, .132), p["wood"])])
    for i in range(4):
        x = -.48 + i * .10
        stem = cylinder("Reed", (x, .186, .166), .018, .32 + .04 * (i % 2), p["moss"], sides=5)
        stem.rotation_euler.y = (i - 1.5) * .10
        parts.append(stem)
    return parts


def snowbank(p):
    parts = []
    for x, y, height, radius in [(-.38, .10, .47, .25), (-.04, -.03, .72, .26), (.26, .09, .53, .22)]:
        rock = ball("Blue schist ridge", (x, y, height * .43), (radius, .24, height * .57), p["ice"])
        rock.rotation_euler.y = -.24
        parts.extend([rock, ball("Snow mantle", (x - .018, y, height * .81),
                                  (radius * .82, .204, height * .183), p["snow"])])
    parts.append(ball("Snow skirt", (0, -.01, .058), (.63, .31, .081), p["snow"]))
    return parts


def market(p):
    parts = [box("Cobble platform", (0, 0, .034), (1.07, .72, .068), p["stone"]),
             box("Produce counter", (0, -.168, .345), (.91, .33, .093), p["wood"]),
             box("Counter cabinet", (0, -.118, .172), (.78, .26, .22), p["roof"])]
    for x in (-.449, .449):
        for y in (-.221, .24):
            parts.append(box("Awning post", (x, y, .386), (.056, .057, .64), p["wood"]))
    for i in range(7):
        x = (i - 3) * .149
        strip = box("Canvas awning", (x, -.033, .727), (.15, .715, .035),
                    p["cream"] if i % 2 else p["roof"])
        strip.rotation_euler.x = .136
        parts.append(strip)
    for i in range(5):
        parts.append(ball("Fruit", ((i - 2) * .128, -.21, .419), (.047, .05, .048),
                          p["moss"] if i % 2 else p["gold"]))
    return parts


def storm(p):
    parts = [box("Maintenance pallet", (-.118, .082, .045), (.98, .53, .09), p["wood"]),
             box("Emergency crate", (-.215, .09, .245), (.48, .36, .30), p["iron"]),
             box("Aid kit lid", (-.215, .09, .412), (.50, .39, .055), p["cream"]),
             box("Aid cross upright", (-.215, .09, .446), (.054, .197, .014), p["roof"]),
             box("Aid cross bar", (-.215, .09, .448), (.194, .055, .014), p["roof"])]
    for i in range(3):
        x = .20 + .11 * i
        parts.append(box("Sandbag", (x, -.205 + .066 * (i % 2), .07), (.22, .213, .14), p["cream"], .043))
    parts.extend([box("Beacon foot", (.385, .207, .051), (.22, .22, .102), p["iron"]),
                  cylinder("Beacon stem", (.385, .207, .253), .029, .31, p["iron"], sides=8),
                  cylinder("Amber emergency lamp", (.385, .207, .461), .075, .111, p["gold"], sides=8),
                  cylinder("Beacon hood", (.385, .207, .525), .096, .032, p["iron"], sides=8)])
    return parts


def ruin(p):
    parts = [box("Masonry base", (0, 0, .045), (1.29, .49, .09), p["stone"])]
    for side in (-1, 1):
        x = side * .44
        for row in range(3):
            parts.append(box("Old abutment course", (x, 0, .174 + row * .174), (.38, .36, .171),
                             p["stone"] if row % 2 == 0 else p["ice"], .025))
        parts.append(ball("Ivy at the foot", (x - side * .085, -.18, .128),
                          (.185, .18, .148), p["moss"]))
    for i in range(9):
        angle = i * pi / 8
        wedge = box("Arch voussoir", (.43 * cos(angle), 0, .522 + .43 * sin(angle)),
                    (.23, .343, .178), p["stone"], .024)
        wedge.rotation_euler.y = -angle
        parts.append(wedge)
    for x, height in [(-.47, .40), (-.59, .49), (.37, .46)]:
        parts.append(ball("Ivy on masonry", (x, -.171, height), (.132, .08, .15), p["moss"]))
    return parts


def duck(p):
    return [
        ball("Swimming body", (0, .026, .109), (.141, .225, .109), p["cream"], 2),
        ball("Head", (0, -.139, .221), (.085, .091, .083), p["cream"], 2),
        ball("Raised tail", (0, .192, .152), (.099, .083, .067), p["cream"]),
        ball("Flattened bill", (0, -.224, .204), (.049, .062, .025), p["gold"]),
        *[ball("Eye", (side * .073, -.164, .246), (.012, .012, .012), p["iron"]) for side in (-1, 1)],
        *[ball("Folded wing", (side * .116, .041, .125), (.032, .135, .062), p["snow"])
          for side in (-1, 1)],
    ]


def garden(p):
    parts = [box("Garden border", (0, 0, .064), (1.32, .58, .128), p["wood"], .045),
             box("Potting soil", (0, 0, .117), (1.20, .47, .045), p["soil"], .035)]
    for row, y in enumerate((-.146, .03, .17)):
        for column in range(6):
            x = -.49 + .193 * column + .03 * (row % 2)
            stem = .179 + .031 * ((column + row * 3) % 4)
            bloom = (p["pink"], p["cream"], p["gold"])[(column + row) % 3]
            parts.append(cylinder("Flower stalk", (x, y, stem), .016, .13, p["moss"], sides=5))
            parts.append(ball("Garden bloom", (x, y, stem + .075), (.060, .056, .043), bloom))
    return parts


def halt(p):
    parts = [box("Abandoned planked platform", (0, -.02, .076), (1.42, .63, .15), p["wood"], .028),
             box("Galvanized canopy", (0, .105, .753), (1.13, .49, .072), p["iron"], .019),
             box("Bench seat", (0, .05, .289), (.56, .196, .059), p["wood"]),
             box("Bench back", (0, .16, .37), (.56, .047, .147), p["wood"])]
    for x in (-.475, .475):
        parts.extend([box("Canopy post", (x, .25, .403), (.073, .08, .56), p["wood"]),
                      box("Canopy bracket", (x, .17, .673), (.072, .236, .08), p["wood"])])
    for x in (-.55, -.46, .42, .56):
        parts.append(ball("Fern", (x, -.24, .175), (.149, .079, .137), p["moss"]))
    parts.extend([box("Lamp casing", (.398, -.112, .609), (.129, .109, .151), p["iron"]),
                  box("Amber lantern glass", (.398, -.171, .612), (.083, .025, .104), p["gold"])])
    return parts


def ridge(p):
    parts = [ball("Snow drift", (0, .01, .07), (.69, .35, .113), p["snow"])]
    for x, y, width, height in [(-.39, -.04, .22, .82), (-.05, .051, .295, 1.56), (.32, .08, .24, 1.04)]:
        face = ball("Glacial peak", (x, y, height * .49), (width, .251, height * .51), p["ice"])
        face.rotation_euler.y = .17
        summit = ball("Snow cornice", (x + .035, y - .025, height * .78),
                      (width * .76, .201, height * .205), p["snow"])
        summit.rotation_euler.y = .21
        parts.extend([face, summit])
    return parts


def works(p):
    parts = [box("Boiler shed foundation", (0, 0, .047), (1.39, .80, .094), p["stone"]),
             box("Brick walls", (-.17, 0, .392), (.95, .67, .65), p["tile"], .012),
             box("Timber loading door", (-.26, -.343, .333), (.31, .043, .46), p["iron"]),
             box("Upper brick belt", (-.17, 0, .643), (.985, .692, .068), p["roof"]),
             box("Zinc roof", (-.17, 0, .747), (1.04, .76, .087), p["iron"], .017),
             cylinder("Chimney", (.096, .14, .855), .101, .967, p["roof"], sides=8),
             cylinder("Chimney crown", (.096, .14, 1.341), .133, .074, p["iron"], sides=8),
             cylinder("Condensate tank", (.49, .093, .275), .17, .45, p["iron"], sides=9)]
    for height in (.14, .28, .42):
        parts.append(cylinder("Riveted tank belt", (.49, .093, height), .183, .032, p["gold"], sides=9))
    for x in (-.49, .07):
        parts.append(box("Factory window", (x, -.352, .526), (.161, .023, .163), p["cream"]))
    return parts


def pump(p):
    parts = [box("Pump skid", (-.105, 0, .054), (1.18, .66, .108), p["wood"], .025),
             box("Transfer pump casing", (-.18, -.012, .303), (.58, .39, .44), p["ochre"], .045),
             box("Access panel", (-.21, -.218, .331), (.36, .027, .216), p["iron"], .012),
             box("Safety stripe", (-.21, -.234, .318), (.362, .012, .036), p["gold"]),
             cylinder("Transfer hose upright", (.415, .102, .225), .095, .39, p["iron"], sides=8),
             cylinder("Threaded collar", (.415, .102, .382), .122, .089, p["stone"], sides=8)]
    hose = cylinder("Hose outlet", (.289, .102, .43), .074, .33, p["iron"], sides=8)
    hose.rotation_euler.y = pi * .5
    parts.append(hose)
    return parts


def lantern_gate(p):
    parts = [box("Garden path foundation", (0, 0, .041), (1.27, .62, .082), p["stone"], .028)]
    for side in (-1, 1):
        x = side * .49
        parts.extend([box("Festival pole", (x, .04, .586), (.079, .081, 1.09), p["wood"]),
                      ball("Pole finial", (x, .04, 1.167), (.062, .062, .086), p["gold"]),
                      box("Lantern bracket", (x, -.083, .957), (.045, .27, .046), p["iron"]),
                      box("Lantern", (x, -.198, .843), (.155, .141, .205), p["gold"], .024)])
    points = [(x, 1.11 - .17 * (1 - abs(x) / .49)) for x in (-.49, -.32, -.16, 0, .16, .32, .49)]
    for index, ((left, h0), (right, h1)) in enumerate(zip(points, points[1:])):
        cord = box("Bunting cord", ((left + right) / 2, .04, (h0 + h1) / 2), (.205, .022, .024), p["wood"])
        cord.rotation_euler.y = -.70 if index >= 3 else .70
        parts.append(cord)
        flag_x = (left + right) / 2
        flag_z = (h0 + h1) / 2
        mesh = bpy.data.meshes.new("Festival pennant")
        mesh.from_pydata([(flag_x - .066, .025, flag_z), (flag_x + .066, .025, flag_z),
                          (flag_x, -.01, flag_z - .118)], [], [(0, 1, 2), (2, 1, 0)])
        mesh.materials.append((p["roof"], p["gold"], p["ice"])[index % 3])
        pennant = bpy.data.objects.new("Festival pennant", mesh)
        bpy.context.collection.objects.link(pennant)
        parts.append(pennant)
    return parts


bpy.ops.wm.read_factory_settings(use_empty=True)
palette = {name: material(name.title(), value) for name, value in {
    "stone": "858274", "cream": "e9d5a7", "roof": "a9483b", "tile": "c66b4f",
    "wood": "735040", "gold": "f4b85c", "pink": "e787a4", "moss": "537455",
    "ice": "7b9ead", "snow": "eff7fa", "iron": "495357", "soil": "624e35", "ochre": "b97d43",
}.items()}
OUTPUT.mkdir(parents=True, exist_ok=True)
for name, recipe in [
    ("regional_cottage", cottage), ("regional_wetland", wetland), ("regional_snowbank", snowbank),
    ("regional_market", market), ("regional_storm", storm), ("regional_ruin", ruin),
    ("regional_duck", duck),
    ("regional_garden", garden),
    ("regional_halt", halt),
    ("regional_ridge", ridge),
    ("regional_works", works),
    ("regional_pump", pump),
    ("regional_lantern_gate", lantern_gate),
]:
    model = group(name, recipe(palette))
    bpy.context.view_layer.update()
    bounds = [model.matrix_world @ Vector(vertex) for vertex in model.bound_box]
    ground = min((model.matrix_world @ vertex.co).z for vertex in model.data.vertices)
    assert abs(ground) <= .14, (name, ground)
    offset = model.matrix_world.inverted().to_3x3() @ Vector((0, 0, -ground))
    for vertex in model.data.vertices:
        vertex.co += offset
    assert max(Vector((point.x, point.y)).length for point in bounds) <= .90, name
    bake_palette(model)
    export(name, selected=True)
