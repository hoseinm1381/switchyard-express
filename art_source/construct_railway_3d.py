"""Build the shared dispatch-scale models with Blender's background CLI.

Blender +Z is up and -Y is the engine nose. glTF converts these to Godot +Y
and +Z, respectively. The vehicle origin sits at the top of the rails.
Rebuild with blender --background --factory-startup --python this_file.py.
"""

from pathlib import Path
from math import cos, pi, sin
import sys

import bpy


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "art" / "railway_3d"
GAUGE = 0.42
WHEEL_RADIUS = 0.145

LOCOMOTIVE_BUILDS = (
    ("branch", "berry"), ("branch", "beehive"), ("streamliner", "royal"),
    ("branch", "dragon"), ("branch", "blossom"), ("industrial", "alpine"),
    ("industrial", "clockwork"), ("branch", "forest"), ("streamliner", "rocket"),
    ("industrial", "cocoa"), ("branch", "firefly"), ("streamliner", "star"),
    ("branch", "marigold"), ("streamliner", "moonstone"), ("branch", "peppermint"),
    ("industrial", "golden"),
)
SERVICE_BUILDS = {
    "passenger": ("branch", "passenger"),
    "bakery": ("branch", "bakery"),
    "maintenance": ("industrial", "maintenance"),
    "rescue": ("industrial", "rescue"),
    "festival": ("branch", "festival"),
    "snowplow": ("industrial", "winter"),
    "midnight": ("streamliner", "midnight"),
    "runaway": ("industrial", "runaway"),
}


def color(hex_code):
    channels = [int(hex_code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c < 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels) + (1,)


def material(name, hex_code, metallic=0.0):
    result = bpy.data.materials.new(name)
    result.diffuse_color = color(hex_code)
    result.use_nodes = True
    surface = result.node_tree.nodes.get("Principled BSDF")
    surface.inputs["Base Color"].default_value = result.diffuse_color
    surface.inputs["Metallic"].default_value = metallic
    surface.inputs["Roughness"].default_value = 0.61
    return result


def paint(obj, finish, smooth=False):
    obj.data.materials.append(finish)
    if smooth:
        for polygon in obj.data.polygons:
            polygon.use_smooth = len(polygon.vertices) == 4
    return obj


def box(name, point, dimensions, finish, chamfer=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=point)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, scale=True, rotation=False)
    if chamfer:
        edge = obj.modifiers.new("Cut edges", "BEVEL")
        edge.width = chamfer
        edge.segments = 1
        bpy.ops.object.modifier_apply(modifier=edge.name)
    return paint(obj, finish)


def cylinder(name, point, radius, depth, finish, axis="z", sides=16, cap=None):
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=radius if cap is None else cap,
                                   depth=depth, location=point)
    obj = bpy.context.object
    obj.name = name
    if axis == "x":
        obj.rotation_euler.y = pi / 2
    if axis == "y":
        obj.rotation_euler.x = pi / 2
    return paint(obj, finish, smooth=True)


def arch_roof(name, center_y, half_width, base, height, depth, finish):
    cross_section = [(-half_width, base), (-half_width * 0.82, base + height * 0.65),
                     (-half_width * 0.42, base + height), (half_width * 0.42, base + height),
                     (half_width * 0.82, base + height * 0.65), (half_width, base)]
    count = len(cross_section)
    positions = [(x, center_y + face * depth / 2, z) for face in (-1, 1)
                 for x, z in cross_section]
    polygons = [tuple(range(count)), tuple(range(count * 2 - 1, count - 1, -1))]
    polygons.extend(((i + 1) % count, i, i + count, (i + 1) % count + count) for i in range(count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(positions, [], [tuple(reversed(face)) for face in polygons])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return paint(obj, finish)


def group(name, objects, pivot=(0, 0, 0)):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    scene = bpy.context.scene
    scene.cursor.location = pivot
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    obj.name = name
    return obj


def bake_palette(obj, kept_names=()):
    """Use one fixed-palette surface while retaining live paint and glass slots."""
    mesh = obj.data
    original = list(mesh.materials)
    kept = [finish for finish in original if finish.name in kept_names]
    colors = mesh.color_attributes.new(name="Paint", type="FLOAT_COLOR", domain="CORNER")
    face_slots = []
    for polygon in mesh.polygons:
        finish = original[polygon.material_index]
        is_kept = finish in kept
        shade = (1.0, 1.0, 1.0, 1.0) if is_kept else finish.diffuse_color
        for corner in polygon.loop_indices:
            colors.data[corner].color = shade
        face_slots.append(kept.index(finish) + 1 if is_kept else 0)
    mesh.color_attributes.active_color = colors
    mesh.materials.clear()
    mesh.materials.append(material(obj.name + " palette", "ffffff"))
    for finish in kept:
        mesh.materials.append(finish)
    for polygon, index in zip(mesh.polygons, face_slots):
        polygon.material_index = index
    mesh.update()


def marker(name, position):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = position
    return obj


def wheel(y, side, brake, brass, iron):
    # Tyre centerline sits directly over the rail centerline.
    x = side * GAUGE * 0.5
    center = (x, y, WHEEL_RADIUS)
    parts = [cylinder("Iron tyre", center, WHEEL_RADIUS, 0.056, iron, "x"),
             cylinder("Painted wheel", (x + side * 0.029, y, WHEEL_RADIUS),
                      WHEEL_RADIUS * 0.82, 0.014, brake, "x")]
    for spoke in range(6):
        angle = spoke * pi / 3
        reach = 0.073
        obj = box("Wheel spoke", (x + side * 0.038, y + cos(angle) * reach,
                                  WHEEL_RADIUS + sin(angle) * reach), (0.012, 0.081, 0.016), brass)
        obj.rotation_euler.x = angle
        parts.append(obj)
    parts.append(cylinder("Hub", (x + side * 0.040, y, WHEEL_RADIUS), 0.035, 0.02, brass, "x", 12))
    result = group("Wheel_%s_%s" % ("L" if side < 0 else "R", "F" if y < 0 else "B"), parts, center)
    bake_palette(result)
    assert abs(result.location.z - WHEEL_RADIUS) < 1e-6


def train(wagon=None, profile="branch", variant="", filename=""):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    iron = material("Graphite", "3c464e")
    brass = material("Satin brass", "d8a95f", 0.35)
    brake = material("Vermilion", "952e2c")
    body = material("Livery", "be5343")
    glass = material("Window blue", "354c58")
    cream = material("Ivory panels", "f4d89b")

    parts = [box("Chassis", (0, 0, 0.24), (0.53, 0.89, 0.10), iron, 0.018),
             box("Painted solebar", (0, 0, 0.288), (0.53, 0.93, 0.047), brake, 0.007)]
    for end in (-1, 1):
        parts.append(box("Buffer beam", (0, end * 0.424, 0.232), (0.565, 0.085, 0.095), brake, 0.008))
        for x in (-0.18, 0.18):
            parts.append(cylinder("Buffing plate", (x, end * 0.469, 0.232), .034, .045, iron, "y", 10))
    for end in (-1, 1) if wagon else (1,):
        parts.append(box("Coupling drawbar", (0, end * .509, .225), (.098, .133, .048), iron, .009))
    if wagon == "coach":
        parts.extend([box("Coach sides", (0, 0, .46), (.46, .81, .30), body, .028),
                      arch_roof("Curved coach roof", 0, .26, .61, .10, .86, iron)])
        for side in (-1, 1):
            parts.append(box("Coach waistline", (side * .234, 0, .388), (.019, .79, .039), brass))
            for y in (-.277, -.093, .093, .277):
                parts.extend([box("Window architrave", (side * .232, y, .515), (.020, .128, .116), cream, .011),
                              box("Window glazing", (side * .244, y, .518), (.010, .092, .080), glass, .009)])
    elif wagon == "mail_van":
        parts.extend([box("Van shell", (0, 0, .434), (.47, .80, .30), body, .029),
                      arch_roof("Overhanging curved roof", 0, .265, .588, .09, .85, iron)])
        for side in (-1, 1):
            parts.extend([box("Painted door casing", (side * .239, 0, .433), (.02, .34, .22), brass, .016),
                          box("Sliding door", (side * .251, 0, .44), (.015, .29, .185), body, .011),
                          box("Brass mail plaque", (side * .264, -.018, .452), (.012, .12, .079), cream, .004)])
            for y in (-.288, .288):
                parts.append(box("Exterior strut", (side * .246, y, .434), (.029, .024, .255), iron, .005))
    elif wagon in ("freight_wagon", "work_wagon"):
        oak = material("Unpainted oak", "b88954")
        parts.append(box("Plank floor", (0, 0, .333), (.49, .84, .035), oak, .007))
        for side in (-1, 1):
            parts.append(box("Painted open side", (side * .235, 0, .397), (.037, .80, .14), body, .008))
            for y in (-.34, -.13, .13, .34):
                parts.append(box("Reinforcing strap", (side * .259, y, .396), (.019, .033, .158), iron))
        for y in (-.39, .39):
            parts.append(box("Wagon end", (0, y, .404), (.46, .041, .164), body, .01))
        if wagon == "freight_wagon":
            for x, y, height in [(-.092, -.21, .20), (.074, .045, .26), (-.079, .250, .17)]:
                parts.append(box("Crated cargo", (x, y, .350 + height / 2), (.24, .212, height), oak, .009))
                for stripe in (-1, 1):
                    parts.append(box("Binding band", (x + stripe * .075, y, .358 + height),
                                     (.026, .218, .014), brass))
        else:
            parts.extend([box("Tool locker", (0, -.251, .42), (.35, .19, .14), iron, .012),
                          cylinder("Crane turret", (0, .105, .385), .125, .10, brass),
                          box("Crane pedestal", (0, .105, .484), (.15, .15, .19), body, .018)])
            boom = box("Crane boom", (0, -.017, .651), (.081, .33, .071), brass, .011)
            boom.rotation_euler.x = -.52
            parts.extend([cylinder("Hoist rope", (0, -.150, .636), .011, .15, iron, sides=8),
                          box("Hook block", (0, -.150, .564), (.075, .052, .055), iron, .011)])
    else:
        parts.extend([cylinder("Boiler", (0, -.136, .488), .197, .62, body, "y", 24),
                      cylinder("Smokebox", (0, -.396, .472), .181, .115, iron, "y", 24),
                      cylinder("Fire door rim", (0, -.456, .472), .131, .044, brass, "y", 24),
                      cylinder("Fire door", (0, -.484, .472), .108, .019, iron, "y"),
                      cylinder("Door handle", (0, -.499, .472), .029, .028, brass, "y"),
                      box("Cabin", (0, .263, .522), (.489, .31, .45), body, .016),
                      arch_roof("Cab roof", .265, .284, .731, .088, .365, iron),
                      cylinder("Chimney foot", (0, -.338, .632), .09, .043, brass),
                      cylinder("Flared chimney", (0, -.338, .735), .057, .18, iron, cap=.073),
                      cylinder("Chimney rim", (0, -.338, .83), .099, .048, brass),
                      cylinder("Chimney mouth", (0, -.338, .855), .072, .008, iron),
                      cylinder("Steam dome", (0, -.018, .652), .081, .13, brass, cap=.065),
                      cylinder("Whistle", (0, .10, .687), .024, .112, brass, sides=12)])
        for y in (-.29, .028):
            parts.append(cylinder("Boiler hoop", (0, y, .488), .202, .025, brass, "y", 24))
        for side in (-1, 1):
            parts.extend([box("Cab window frame", (side * .249, .256, .601), (.028, .175, .178), brass, .012),
                          box("Cab window glass", (side * .267, .256, .601), (.011, .133, .138), glass, .009),
                          box("Cab sash", (side * .275, .256, .599), (.010, .14, .018), brass),
                          box("Cab sill", (side * .258, .256, .483), (.045, .186, .025), cream),
                          box("Running board", (side * .236, -.129, .327), (.149, .62, .031), iron, .006),
                          box("Side tank", (side * .183, -.041, .422), (.137, .43, .17), body, .02),
                          box("Enamel side lining", (side * .255, -.043, .455), (.009, .36, .024), cream)])
        if profile == "streamliner":
            parts = [part for part in parts if part.name not in {
                "Chimney foot", "Flared chimney", "Chimney rim", "Chimney mouth", "Steam dome",
                "Whistle", "Headlight housing", "Fire door rim", "Fire door", "Door handle",
            }]
            retained = set(parts)
            for obj in list(bpy.context.scene.objects):
                if obj.type == "MESH" and obj not in retained:
                    bpy.data.objects.remove(obj, do_unlink=True)
            parts.extend([arch_roof("Streamlined mantle", -.130, .246, .51, .228, .64, body),
                          cylinder("Raked nose", (0, -.445, .486), .192, .135, body, "y", 24, cap=.155),
                          cylinder("Nose crest", (0, -.516, .476), .10, .023, brass, "y", 16)])
            for side in (-1, 1):
                parts.append(box("Express waistband", (side * .254, -.11, .519), (.014, .61, .022), brass))
            chimney = cylinder("Flush exhaust", (0, -.30, .751), .047, .062, iron, sides=12)
            parts.append(chimney)
        elif profile == "industrial":
            parts.extend([box("Square saddle tank", (0, -.108, .565), (.489, .482, .234), body, .022),
                          box("Tank water filler", (0.146, -.16, .695), (.122, .121, .058), brass, .011),
                          box("Heat shield on cab roof", (0, .274, .818), (.426, .24, .043), iron, .007),
                          box("Contrasting buffer strip", (0, -.47, .274), (.317, .018, .043), cream)])
            for side in (-1, 1):
                parts.append(box("Long access panel", (side * .251, -.119, .576), (.012, .36, .108), iron, .007))
                for index in range(5):
                    parts.append(box("Tank panel louvre", (side * .261, -.246 + .063 * index, .580),
                                     (.011, .021, .072), brass, .003))
        parts.extend([box("Headlight housing", (0, -.435, .648), (.144, .105, .135), iron, .025),
                      cylinder("Headlight rim", (0, -.494, .648), .062, .033, brass, "y"),
                      cylinder("Headlight glass", (0, -.515, .648), .049, .017,
                               material("Headlight lens", "ffe5a0"), "y")])
        exhaust = (0, -.30, .79) if profile == "streamliner" else (0, -.338, .86)
        if variant:
            exhaust = locomotive_build(parts, variant, exhaust, body, brass, iron, cream, glass)
        marker("Exhaust", exhaust)
    body_shell = group("Wagon" if wagon else "Locomotive", parts)
    bake_palette(body_shell, ("Livery", "Satin brass", "Headlight lens"))
    for side in (-1, 1):
        for y in (-.255, .255):
            wheel(y, side, brake, brass, iron)
        if not wagon:
            x = side * (GAUGE * .5 + .052)
            box("RodLeft" if side < 0 else "RodRight", (x, 0, WHEEL_RADIUS + .044),
                (.024, .557, .035), brass, .003)
    marker("CouplerRear", (0, .49, .22))
    if wagon:
        marker("CouplerFront", (0, -.49, .22))
    for obj in bpy.context.scene.objects:
        obj.location.y *= 0.86
        if obj.type == "MESH" and not obj.name.startswith("Wheel_"):
            for vertex in obj.data.vertices:
                vertex.co.y *= 0.86
    export(filename or wagon or ("locomotive" if profile == "branch" else f"locomotive_{profile}"))


def locomotive_build(parts, variant, exhaust, body, brass, iron, cream, glass):
    """Each build has its own upper-body outline on the common running gear."""
    def roof(name, y, width, base, rise, depth, finish):
        parts.append(arch_roof(name, y, width, base, rise, depth, finish))

    def block(name, at, dimensions, finish, chamfer=.012):
        parts.append(box(name, at, dimensions, finish, chamfer))

    def round_part(name, at, radius, depth, finish, axis="z", top=None):
        parts.append(cylinder(name, at, radius, depth, finish, axis, 16, cap=top))

    def stack(height, width, cap_width, finish):
        for part in list(parts):
            if part.name in {"Flared chimney", "Chimney rim", "Chimney mouth"}:
                parts.remove(part)
                bpy.data.objects.remove(part, do_unlink=True)
        round_part("Stack", (0, -.338, .653 + height / 2), width, height, finish, top=cap_width)
        round_part("Stack lip", (0, -.338, .653 + height), cap_width + .019, .025, brass)
        return (0, -.338, .669 + height)

    if variant == "berry":
        roof("Low orchard cab", .25, .300, .760, .122, .385, body)
        return stack(.227, .075, .094, iron)
    if variant == "beehive":
        roof("Honeycomb water casing", -.022, .278, .57, .145, .45, body)
        for level in range(4):
            round_part("Hive course", (0, -.031, .686 + level * .034), .128 - level * .022, .040, brass)
        return stack(.171, .053, .078, iron)
    if variant == "royal":
        roof("Raised saloon roof", .219, .293, .737, .139, .46, body)
        for side in (-1, 1):
            block("Saloon window", (side * .265, .159, .706), (.018, .23, .084), glass)
    elif variant == "dragon":
        wedge = box("Cattle guard", (0, -.509, .167), (.55, .204, .089), iron, .019)
        wedge.rotation_euler.x = -.34
        parts.append(wedge)
        for y, height in [(.02, .105), (.15, .147), (.28, .190)]:
            roof("Cab crest", y, .11, .73, height, .095, brass)
        return stack(.197, .076, .115, iron)
    elif variant == "blossom":
        roof("Blossom veranda", .226, .337, .747, .19, .48, body)
        for side in (-1, 1):
            block("Veranda stanchion", (side * .29, .41, .591), (.043, .047, .35), brass)
        return stack(.165, .068, .091, iron)
    elif variant == "alpine":
        roof("Alpine cab gable", .249, .321, .770, .215, .41, cream)
        for side in (-1, 1):
            block("Downswept snow shield", (side * .205, -.405, .412), (.123, .204, .23), body)
    elif variant == "clockwork":
        for side in (-1, 1):
            round_part("Gear case", (side * .273, -.045, .563), .145, .045, iron, "x")
            for angle in [index * pi / 6 for index in range(12)]:
                block("Gear tooth", (side * .295, -.045 + .138 * sin(angle), .563 + .138 * cos(angle)),
                      (.028, .038, .039), brass, 0)
        block("Tall sand locker", (0, .08, .776), (.26, .22, .205), body)
    elif variant == "forest":
        block("Open forestry rack", (0, .27, .793), (.51, .34, .075), iron)
        for y in (.17, .24, .31):
            round_part("Rack timber", (0, y, .84), .038, .46, cream, "x")
        return stack(.235, .041, .128, iron)
    elif variant == "rocket":
        for side in (-1, 1):
            round_part("Rocket side pod", (side * .245, -.097, .554), .104, .57, body, "y", top=.063)
            round_part("Pod end ring", (side * .245, .179, .554), .114, .035, brass, "y")
        roof("Tail fin", .23, .105, .76, .201, .39, iron)
    elif variant == "cocoa":
        block("Square insulated cab", (0, .235, .776), (.534, .43, .228), body, .027)
        block("Flat copper cap", (0, .235, .899), (.572, .47, .047), brass)
        return stack(.167, .082, .071, iron)
    elif variant == "firefly":
        block("Beacon base", (0, .207, .826), (.23, .23, .09), brass)
        block("Square beacon", (0, .207, .911), (.18, .18, .142), cream)
        roof("Beacon hood", .207, .128, .964, .083, .24, iron)
        return stack(.158, .061, .083, iron)
    elif variant == "star":
        roof("Long high observation dome", .113, .286, .729, .162, .62, glass)
        block("Observation dome rider", (0, .112, .896), (.12, .31, .042), brass)
        for side in (-1, 1):
            block("Star headboard wing", (side * .125, -.531, .542), (.105, .032, .113), brass)
    elif variant == "marigold":
        for y in (-.065, .07):
            round_part("High brass boiler dome", (0, y, .721), .099, .17, brass, top=.084)
            round_part("Steam dome cap", (0, y, .81), .109, .030, cream)
        return stack(.242, .062, .101, iron)
    elif variant == "moonstone":
        roof("Split glass pilothood", -.192, .277, .682, .161, .49, glass)
        for y in (-.17, .083):
            round_part("Polished dome", (0, y, .827), .100, .125, cream, top=.063)
        block("Twin window ridge", (0, .022, .874), (.057, .33, .038), brass)
    elif variant == "peppermint":
        roof("Barrel-roof rear cab", .266, .277, .75, .18, .43, body)
        for side in (-1, 1):
            for y in (.16, .28, .39):
                block("Cab stripe", (side * .273, y, .784), (.023, .048, .149), cream)
        return stack(.261, .052, .062, iron)
    elif variant == "golden":
        for x, y, height in [(-.118, .12, .208), (0, .063, .300), (.118, .12, .208)]:
            round_part("Whistle organ", (x, y, .675 + height / 2), .044, height, brass)
        block("Organ manifold", (0, .103, .715), (.33, .173, .083), iron)
    elif variant == "passenger":
        roof("Wide cab awning", .263, .329, .742, .145, .435, cream)
        return stack(.177, .048, .083, iron)
    elif variant == "bakery":
        roof("Bakery warming locker", -.032, .288, .566, .154, .43, body)
        block("Bread locker face", (0, -.243, .578), (.36, .042, .176), cream)
        return stack(.151, .058, .077, iron)
    elif variant == "maintenance":
        block("Works valve pedestal", (0, .203, .773), (.179, .21, .190), cream)
        round_part("Works valve wheel", (0, .148, .915), .097, .046, brass, "y")
    elif variant == "rescue":
        for x in (-.124, .124):
            block("Rescue lantern frame", (x, -.394, .714), (.128, .142, .164), iron)
            block("Rescue lantern pane", (x, -.47, .718), (.091, .030, .118), cream)
        roof("Cab brow", .237, .324, .756, .11, .339, body)
    elif variant == "festival":
        roof("Festival marquee", .254, .334, .750, .208, .413, body)
        block("Marquee valance", (0, .039, .780), (.58, .044, .075), cream)
        return stack(.184, .055, .082, iron)
    elif variant == "winter":
        roof("Snow cab snow-shed", .249, .290, .771, .225, .401, cream)
        block("Snow equipment rack", (0, .064, .728), (.38, .228, .104), body)
    elif variant == "midnight":
        roof("Night conductor dome", .235, .315, .739, .196, .482, glass)
        block("Night roof ridge", (0, .26, .941), (.073, .23, .039), brass)
    elif variant == "runaway":
        for side in (-1, 1):
            block("Freight counterweight", (side * .263, -.139, .450), (.10, .418, .231), iron)
        roof("Freight bluff cab", .258, .306, .761, .13, .47, body)
        return stack(.217, .073, .083, iron)
    return exhaust


def service_details():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    metal = material("Oxide silver", "91b4bc", .30)
    brass = material("Buff metal", "deb372", .30)
    vermilion = material("Valve red", "bf5146")
    cream = material("Gold cream", "ffe5b9")
    violet = material("Parade lilac", "af80ae")
    for name in ["snow_plow", "rescue_badge", "festival_flags", "midnight_disc"]:
        if name == "snow_plow":
            parts = []
            for side in (-1, 1):
                blade = box("Plow wing", (side * .132, -.44, .123), (.297, .053, .192), metal, .017)
                blade.rotation_euler.z = side * .52
                parts.append(blade)
            parts.append(cylinder("Nose rivet", (0, -.512, .135), .031, .03, brass, "y"))
        elif name == "rescue_badge":
            parts = []
            for side in (-1, 1):
                x = side * .272
                parts.extend([box("Rescue enamel plate", (x, .0, .449), (.016, .14, .14), cream, .008),
                              box("Enamel cross across", (x + side * .009, 0, .449), (.011, .10, .027), vermilion),
                              box("Enamel cross upright", (x + side * .011, 0, .449), (.012, .027, .104), vermilion)])
        elif name == "festival_flags":
            parts = [cylinder("Parade upright", (0, y, .753), .015, .14, brass, sides=8) for y in (-.32, .32)]
            parts.append(box("Parade cord", (0, 0, .806), (.021, .65, .021), brass))
            for index in range(5):
                part = box("Parade pennant", (0, -.251 + index * .125, .779), (.029, .088, .075),
                           violet if index % 2 else cream)
                part.rotation_euler.x = (2 - index) * .16
                parts.append(part)
        else:
            parts = [cylinder("Midnight brass disc", (0, -.455, .476), .083, .024, brass, "y", 16),
                     cylinder("Moon badge", (0, -.470, .476), .055, .017, cream, "y", 12)]
        bake_palette(group(name, parts))
        export(name, selected=True)


def station_details(name, window):
    oak = material("Platform iron and wood", "54433c")
    stone = material("Cut platform stone", "a59683")
    brass = material("Weathered brass", "c6a065")
    if name == "whistlewood":
        cream = material("Ivory porch joinery", "efd3a7")
        red = material("Porch terracotta", "a74832")
        return [box("Porch valance", (0, -.687, 1.06), (1.23, .21, .073), cream, .009),
                arch_roof("Porch gable", -.675, .65, 1.09, .25, .39, red),
                *[box("Porch post", (x, -.735, .63), (.073, .073, .91), cream) for x in (-.55, .55)],
                *[box("Doorstep flower box", (x, -.67, .244), (.395, .17, .12), oak) for x in (-.93, .93)]]
    if name == "fogbrook":
        patina = material("Moss-stained timber", "40594e")
        return [box("Boardwalk canopy", (0, -.584, 1.13), (2.45, .70, .093), patina, .016),
                *[box("Canopy post", (x, -.719, .63), (.075, .072, .91), oak) for x in (-1.05, -.42, .42, 1.05)],
                *[box("Hanging lantern", (x, -.741, .96), (.11, .12, .18), window, .016) for x in (-.78, .78)],
                *[box("Boardwalk plank", (x, -.812, .16), (.136, .326, .043), patina)
                  for x in (-1.07, -.92, -.77, -.62, .62, .77, .92, 1.07)]]
    if name == "frostpeak":
        snow = material("Roof snow", "e5f2f5")
        slate = material("Slate", "627e91")
        parts = [box("Station chimney", (.85, .24, 1.53), (.265, .255, .53), slate, .015),
                 box("Snow chimney cap", (.85, .24, 1.813), (.315, .305, .084), snow, .02),
                 arch_roof("Treetop shelter", -.67, .61, 1.08, .28, .53, slate),
                 arch_roof("Shelter snow", -.67, .63, 1.105, .285, .54, snow)]
        for side in (-1, 1):
            parts.append(box("Shelter support", (side * .52, -.77, .625), (.09, .09, .895), oak))
            parts.append(box("Snow piled at platform end", (side * 1.225, -.675, .227), (.47, .18, .12), snow, .035))
        return parts
    if name == "brassbell":
        copper = material("Oxidized platform copper", "44756c")
        brick = material("Brassbell brick", "944e3a")
        parts = [arch_roof("Curved iron-and-copper canopy", -.53, 1.44, 1.14, .24, .83, copper),
                 box("Station pediment", (0, -.51, 1.55), (.61, .26, .48), brick, .012),
                 arch_roof("Station pediment cap", -.51, .365, 1.78, .15, .36, copper),
                 cylinder("Pediment clock frame", (0, -.654, 1.632), .169, .033, brass, "y", 20),
                 cylinder("Pediment clock face", (0, -.677, 1.632), .133, .021, stone, "y", 20),
                 box("Clock hand", (0, -.692, 1.676), (.019, .014, .103), oak)]
        for x in (-1.23, -.58, .58, 1.23):
            parts.extend([box("Canopy iron pillar", (x, -.76, .665), (.075, .075, .965), oak),
                          box("Canopy pillar foot", (x, -.76, .239), (.14, .14, .13), stone)])
        return parts
    if name == "stormwatch":
        zinc = material("Storm roof metal", "50727b")
        parts = [box("Long corrugated canopy", (0, -.62, 1.08), (2.71, .69, .10), zinc, .013),
                 box("Rain gutter", (0, -.977, 1.065), (2.75, .064, .065), oak)]
        for x in (-1.14, -.44, .44, 1.14):
            parts.append(box("Braced canopy column", (x, -.765, .618), (.083, .083, .89), oak))
        for x in (-1.01, 1.01):
            parts.append(box("Storm platform lantern", (x, -.81, 1.028), (.15, .15, .10), window, .016))
        return parts
    slate = material("Heartline weathered roof slate", "56675d")
    cream = material("Heartline limestone", "c1ab89")
    parts = [box("Station gable wall", (0, -.55, 1.247), (.71, .23, .59), cream, .013),
             arch_roof("Gabled entrance roof", -.57, .43, 1.50, .27, .55, slate),
             cylinder("Rose window frame", (0, -.689, 1.36), .174, .035, oak, "y", 16),
             cylinder("Rose window", (0, -.711, 1.36), .135, .021, window, "y", 16),
             box("Rose window mullion", (0, -.728, 1.36), (.029, .019, .239), oak)]
    for x in (-1.22, 1.22):
        parts.extend([box("Corner stone pilaster", (x, -.555, .662), (.205, .16, .975), stone, .012),
                      box("Pilaster cap", (x, -.578, 1.129), (.27, .23, .083), cream, .009)])
    return parts


def depots():
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "art_source" / "valley_depots.blend"))
    for name in ("whistlewood", "fogbrook", "frostpeak", "brassbell", "stormwatch", "heartline"):
        collection = bpy.data.collections.get(f"{name.title()} Depot")
        if collection is None:
            raise ValueError(f"Missing depot collection {name}, found {[item.name for item in bpy.data.collections]}")
        objects = list(collection.objects)
        offset = objects[0].location.copy()
        for obj in objects:
            obj.location -= offset
            for finish in obj.data.materials:
                finish.use_nodes = True
                shader = finish.node_tree.nodes.get("Principled BSDF")
                shader.inputs["Base Color"].default_value = finish.diffuse_color
                shader.inputs["Roughness"].default_value = 0.82
        window_material = next(finish for obj in objects for finish in obj.data.materials
                               if finish.name.startswith("Warm window light"))
        objects.extend(station_details(name, window_material))
        depot = group(name.title() + "Depot", objects)
        window = window_material.name
        for finish in depot.data.materials:
            if finish.name == window:
                shader = finish.node_tree.nodes.get("Principled BSDF")
                shader.inputs["Emission Color"].default_value = finish.diffuse_color
                shader.inputs["Emission Strength"].default_value = 0.28
        bake_palette(depot, (window,))
        export(f"depot_{name}", selected=True)


def town():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    stone = material("Sandstone", "ab9475")
    reddish = material("Kiln brick", "935140")
    terrace = material("Maple sandstone", "e5be88")
    roof = material("Patinated copper", "4b6962")
    glass = material("Lamp glass", "ffd999")
    wood = material("Walnut", "633d2c")
    brass = material("Burnished brass", "c9975a", 0.22)
    soot = material("Blue-black", "323a3e")
    for name, tower in [("workshop", False), ("clock_tower", True)]:
        width, depth, height = (0.88, 0.88, 2.12) if tower else (1.57, 1.04, 1.27)
        parts = [box("Raked masonry plinth", (0, 0, .07), (width + .16, depth + .16, .14), stone, .018),
                 box("Brickwork", (0, 0, height * .5 + .14), (width, depth, height), reddish, .028),
                 box("Carved sandstone cornice", (0, 0, height + .15), (width + .105, depth + .105, .12),
                     terrace, .013),
                 arch_roof("Raised copper roof", 0, width / 2 + .10, height + .20,
                           .29 if tower else .40, depth + .20, roof)]
        for y_sign in (-1, 1):
            facade_y = y_sign * (depth * .5 + .02)
            if tower:
                center = (0, facade_y, 1.92)
                parts.append(cylinder("Clock's brass rim", center, .27, .055, brass, "y", 24))
                parts.append(cylinder("Clock dial", (0, facade_y + y_sign * .03, 1.92), .23, .023,
                                      terrace, "y", 24))
                for direction in range(12):
                    angle = direction * pi / 6
                    hand = box("Clock tick", (.188 * sin(angle), facade_y + y_sign * .045,
                                              1.92 + .188 * cos(angle)), (.016, .012, .026), soot)
                    hand.rotation_euler.y = angle
                    parts.append(hand)
                parts.extend([box("Minute hand", (0, facade_y + y_sign * .050, 1.99), (.025, .02, .14), soot),
                              box("Hour hand", (.061, facade_y + y_sign * .052, 1.92), (.122, .018, .025), soot)])
            for x in ([-.24, .24] if tower else [-.53, .53]):
                parts.extend([box("Upper sash", (x, facade_y, 1.04), (.22, .051, .33), wood, .014),
                              box("Warm pane", (x, facade_y + y_sign * .035, 1.04), (.155, .021, .26), glass, .009),
                              box("Pane crossbar", (x, facade_y + y_sign * .05, 1.08), (.17, .018, .022), wood),
                              box("Bevelled sill", (x, facade_y, .86), (.25, .095, .055), terrace, .01)])
            parts.extend([box("Dispatch doorway", (0, facade_y, .445), (.30 if tower else .66, .064, .64), wood, .016),
                          box("Transom", (0, facade_y + y_sign * .040, .65), (.21 if tower else .52, .031, .12), glass),
                          box("Entry step", (0, facade_y + y_sign * .050, .1), (.42 if tower else .71, .24, .18), stone)])
        if not tower:
            parts.extend([box("Chimney", (.45, .30, 1.69), (.23, .24, .67), reddish),
                          box("Chimney cap", (.45, .30, 2.02), (.30, .31, .09), stone)])
        bake_palette(group(name.title().replace("_", ""), parts), ("Lamp glass", "Burnished brass"))
        export(name, selected=True)


def export(name, selected=False):
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / f"{name}.glb"), export_format="GLB",
                              use_selection=selected, export_animations=False, export_vertex_color="ACTIVE")


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    if "--build-probe" in sys.argv:
        train(profile="branch", variant="berry", filename="locomotive_build_00")
        sys.exit(0)
    build_only = "--build-variants-only" in sys.argv
    if not build_only:
        train()
        train(profile="streamliner")
        train(profile="industrial")
        for profile in ("coach", "mail_van", "freight_wagon", "work_wagon"):
            train(wagon=profile)
        service_details()
        town()
        depots()
    for index, (profile, variant) in enumerate(LOCOMOTIVE_BUILDS):
        train(profile=profile, variant=variant, filename=f"locomotive_build_{index:02d}")
    for kind, (profile, variant) in SERVICE_BUILDS.items():
        train(profile=profile, variant=variant, filename=f"locomotive_service_{kind}")
