"""Author the dispatch locomotive, its two-option sockets, and matching carriages."""
from math import pi
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from construct_railway_3d import (GAUGE, WHEEL_RADIUS, arch_roof, bake_palette, box, cylinder,
                                 export, group, marker, material, wheel)
from construct_duck_village import beam, duck_badge, ellipsoid


def palette():
    return {name: material(name, color, metal) for name, color, metal in [
        ("Livery", "aa342f", 0.10), ("Blue-black steel", "202930", .26), ("Satin brass", "e4ae58", .35),
        ("Dark brass", "a27036", .30), ("Signal red", "a93231", .04), ("Antique white", "f9d694", 0),
        ("Amber glazing", "f5bf6d", .04), ("Headlight lens", "ffe5a0", 0), ("Oak", "a46140", 0),
        ("Rose enamel", "e78393", 0), ("Leaf green", "4a7760", 0),
    ]}


def socket(name, at, first, second):
    mount = marker("Socket_" + name, at)
    for index, pieces in enumerate((first, second)):
        assembly = group(name + str(index), pieces, pivot=at)
        world = assembly.matrix_world.copy()
        assembly.parent = mount
        assembly.matrix_world = world


def chassis(f, car=False):
    steel, paint, brass = f["Blue-black steel"], f["Signal red"], f["Satin brass"]
    parts = [box("Forged underframe", (0, 0, .22), (.50, .85, .09), steel, .016),
             box("Running deck", (0, 0, .274), (.562, .90, .035), steel, .010)]
    for x in (-.267, .267):
        parts.append(box("Vermilion solebar", (x, 0, .249), (.025, .875, .062), paint, .006))
        parts.append(box("Brass edge", (x * 1.04, 0, .285), (.019, .868, .016), brass, .004))
    for end in (-1, 1):
        parts.append(box("Buffer beam", (0, end * .430, .219), (.562, .07, .096), paint, .012))
        for x in (-.174, .174):
            parts.append(cylinder("Buffer sleeve", (x, end * .468, .229), .038, .031, brass, "y", 12))
            parts.append(cylinder("Buffer face", (x, end * .487, .229), .029, .022, steel, "y", 12))
        if car or end == 1:
            parts.append(box("Coupling drawbar", (0, end * .500, .22), (.102, .132, .054), steel, .009))
    return parts


def running_gear(f, car=False):
    for side in (-1, 1):
        for y in (-.255, .255):
            wheel(y, side, f["Signal red"], f["Satin brass"], f["Blue-black steel"])
        if not car:
            x = side * (GAUGE * .5 + .052)
            box("RodLeft" if side < 0 else "RodRight", (x, 0, WHEEL_RADIUS + .044),
                (.031, .555, .042), f["Satin brass"], .008)
    marker("CouplerRear", (0, .49 * .86, .22))
    if car:
        marker("CouplerFront", (0, -.49 * .86, .22))


def cab_windows(parts, f, x, ys, height, width):
    glass, brass, steel = f["Amber glazing"], f["Satin brass"], f["Blue-black steel"]
    for y in ys:
        parts.extend([box("Window architrave", (x, y, height), (.026, width, .16), brass, .021),
                      box("Amber glass", (x * 1.059, y, height), (.020, width - .038, .122), glass, .013),
                      box("Window sash", (x * 1.10, y, height), (.015, .018, .128), steel, .003)])


def engine():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    f = palette()
    steel, brass, body = f["Blue-black steel"], f["Satin brass"], f["Livery"]
    frame = chassis(f)
    frame.extend([
        cylinder("Painted boiler", (0, -.06, .485), .191, .563, body, "y", 32),
        cylinder("Tapered smokebox", (0, -.365, .485), .189, .184, steel, "y", 32, cap=.180),
        cylinder("Smokebox beading", (0, -.445, .485), .177, .024, brass, "y", 32),
        cylinder("Bulged smokebox door", (0, -.466, .485), .155, .033, steel, "y", 32),
        cylinder("Front enamel badge", (0, -.488, .478), .083, .022, f["Dark brass"], "y", 24),
        box("Cab shell", (0, .262, .537), (.50, .305, .450), body, .033),
        cylinder("Brass dome foot", (0, -.047, .666), .081, .045, f["Dark brass"], sides=20),
        ellipsoid("Polished steam dome", (0, -.047, .697), (.068, .066, .079), brass),
        cylinder("Steam valve", (0, -.047, .772), .032, .041, brass, sides=12),
    ])
    # Keep the emblem shallow and inside the original buffer footprint.
    f["Brass"] = brass
    crest = []
    duck_badge(crest, 0, -.508, .474, f)
    for part in crest:
        part.location.x *= .55
        part.location.z = .474 + (part.location.z - .474) * .55
        part.scale *= .55
    frame.extend(crest)
    for y in (-.269, -.101, .094):
        frame.append(cylinder("Boiler band", (0, y, .485), .197, .027, brass, "y", 32))
    for side in (-1, 1):
        cab_windows(frame, f, side * .25, [.239], .618, .195)
        frame.extend([box("Cab handrail", (side * .27, .380, .50), (.028, .028, .237), brass, .008),
                      box("Cab step", (side * .289, .365, .290), (.114, .14, .040), steel, .008),
                      cylinder("Steam cylinder", (side * .235, -.34, .289), .079, .222, steel, "y", 20),
                      cylinder("Cylinder end", (side * .235, -.445, .289), .069, .025, brass, "y", 20),
                      box("Running handrail", (side * .185, -.088, .558), (.022, .466, .021), brass, .006)])
        for y in (-.286, .092):
            frame.append(box("Handrail post", (side * .171, y, .548), (.068, .022, .025), brass, .004))
    group("Locomotive", frame)
    socket("Chimney", (0, -.335, .659),
           [cylinder("Straight stack", (0, -.335, .748), .062, .19, steel, sides=24),
            cylinder("Rolled brass lip", (0, -.335, .843), .087, .039, brass, sides=24),
            cylinder("Hollow cap", (0, -.335, .864), .061, .010, steel, sides=20)],
           [cylinder("Flared crown", (0, -.335, .749), .062, .195, steel, sides=28, cap=.112),
            cylinder("Crown band", (0, -.335, .844), .116, .033, brass, sides=28),
            cylinder("Stack opening", (0, -.335, .863), .087, .009, steel, sides=24)])
    lamps = []
    for profile in ("Monocle", "Lantern"):
        if profile == "Monocle":
            assembly = [cylinder("Round headlamp body", (0, -.402, .662), .080, .106, steel, "y", 24),
                        cylinder("Round bezel", (0, -.461, .662), .075, .026, brass, "y", 24),
                        cylinder("Round glass", (0, -.477, .662), .058, .024, f["Headlight lens"], "y", 24)]
        else:
            assembly = [box("Lantern body", (0, -.412, .657), (.136, .095, .144), steel, .013),
                        box("Lantern glass", (0, -.466, .658), (.094, .016, .100), f["Headlight lens"], .014),
                        cylinder("Lantern hood", (0, -.416, .741), .104, .056, brass, sides=4, cap=.039)]
        lamps.append(assembly)
    socket("Headlamp", (0, -.405, .60), *lamps)
    socket("Roof", (0, .26, .721),
           [arch_roof("Curved steel roof", .259, .284, .736, .085, .391, steel),
            box("Gold cab fascia", (0, .062, .738), (.544, .022, .025), brass, .006)],
           [arch_roof("Painted crown", .259, .294, .735, .137, .410, body),
            box("Roof crest", (0, .259, .876), (.079, .348, .023), brass, .008),
            box("Gold cab fascia", (0, .049, .738), (.566, .026, .028), brass, .006)])
    socket("Front", (0, -.430, .184),
           [box("Pilot step", (0, -.493, .162), (.498, .098, .050), steel, .012),
            box("Pilot edge", (0, -.542, .159), (.49, .022, .025), brass, .005)],
           [box("Cowcatcher lip", (0, -.556, .083), (.545, .044, .035), brass, .006)] +
           [beam("Pilot bar", (i * .033, -.460, .221), (i * .044, -.547, .088), .031, f["Signal red"])
            for i in range(-5, 6)])
    socket("Whistle", (0, .090, .663),
           [cylinder("Single pipe", (0, .090, .735), .030, .13, brass, sides=12),
            cylinder("Pipe foot", (0, .09, .677), .041, .026, f["Dark brass"], sides=14)],
           [cylinder("Bell crown", (0, .09, .746), .068, .091, brass, sides=20, cap=.027),
            ellipsoid("Bell finial", (0, .09, .806), (.033, .034, .025), brass),
            cylinder("Bell bracket", (0, .09, .681), .023, .100, steel, sides=12)])
    satin, festive = [], []
    for side in (-1, 1):
        satin.append(box("Cab lining", (side * .254, .261, .455), (.023, .248, .036), brass, .008))
        for y in (-.244, -.096, .047):
            festive.append(ellipsoid("Festival garland", (side * .195, y, .646), (.048, .064, .041), f["Leaf green"]))
            festive.append(ellipsoid("Enamel rose", (side * .213, y - .024, .664), (.039, .032, .039), f["Rose enamel"]))
    socket("Trim", (0, 0, .51), satin, festive)
    marker("Exhaust", (0, -.335 * .86, .871))
    # Match the shared stock's established longitudinal and wheel-contact envelope.
    for obj in bpy.context.scene.objects:
        if obj.name.startswith(("Coupler", "Exhaust")):
            continue
        if obj.parent is not None:
            obj.location.y *= .86
        elif obj.type in ("EMPTY", "MESH"):
            obj.location.y *= .86
        if obj.type == "MESH" and not obj.name.startswith("Wheel_"):
            for vertex in obj.data.vertices:
                vertex.co.y *= .86
    running_gear(f)
    for obj in bpy.context.scene.objects:
        if obj.name.startswith(("Wheel_", "Rod")):
            obj.location.y *= .86
            if obj.name.startswith("Rod"):
                for vertex in obj.data.vertices:
                    vertex.co.y *= .86
    export("locomotive_parade")


def carriage(festival):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    f = palette()
    brass, steel, body = f["Satin brass"], f["Blue-black steel"], f["Livery"]
    parts = chassis(f, car=True)
    for side in (-1, 1):
        parts.append(box("Coaming", (side * .235, 0, .422), (.060, .83, .036), brass, .010))
        parts.append(box("Carriage panel", (side * .224, 0, .366), (.075, .83, .105), body, .018))
    if festival:
        parts.append(box("Open timber deck", (0, 0, .328), (.48, .82, .075), f["Oak"], .016))
        for y in (-.38, .38):
            parts.append(box("Festive endboard", (0, y, .399), (.495, .066, .169), body, .012))
        for i in range(4):
            x, y, h = ((i % 2) * .16 - .08, (i - 1.5) * .164, .09 + .045 * (i % 3))
            color = (f["Oak"], f["Rose enamel"], f["Leaf green"], f["Antique white"])[i]
            parts.append(box("Festival parcel", (x, y, .37 + h / 2), (.21, .168, h), color, .015))
            parts.append(box("Parcel ribbon", (x, y, .37 + h), (.028, .171, .015), brass, .004))
        for side in (-1, 1):
            for i in range(6):
                y = (i - 2.5) * .125
                edge = side * .268
                for y_offset in (-.055, .055):
                    parts.append(beam("Bunting pennant", (edge, y + y_offset, .434), (edge, y, .337),
                                      .022, (brass, f["Antique white"], f["Rose enamel"])[i % 3]))
    else:
        parts.extend([box("Glazed coach body", (0, 0, .488), (.454, .811, .345), body, .025),
                      arch_roof("Overhanging coach roof", 0, .266, .652, .083, .906, steel)])
        for side in (-1, 1):
            cab_windows(parts, f, side * .23, [-.299, -.156, 0, .156, .299], .535, .125)
            parts.append(box("Eave pinstripe", (side * .246, 0, .637), (.025, .818, .019), brass, .005))
    group("Carriage", parts)
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.location.y *= .86
            for vertex in obj.data.vertices:
                vertex.co.y *= .86
    running_gear(f, car=True)
    for obj in bpy.context.scene.objects:
        if obj.name.startswith("Wheel_"):
            obj.location.y *= .86
    export("carriage_festival" if festival else "carriage_passenger")


if __name__ == "__main__":
    engine()
    carriage(False)
    carriage(True)
