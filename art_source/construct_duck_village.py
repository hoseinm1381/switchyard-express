"""Build the original painted village kit with Blender's background CLI."""
from math import cos, pi, sin
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from construct_railway_3d import box, cylinder, export, group, material, paint


def ellipsoid(name, at, radii, finish):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=at)
    obj = bpy.context.object
    obj.name = name
    obj.scale = radii
    return paint(obj, finish, smooth=True)


def beam(name, start, end, width, finish):
    from mathutils import Vector
    direction = Vector(end) - Vector(start)
    part = box(name, (Vector(start) + Vector(end)) / 2, (width, width, direction.length), finish, width * .15)
    part.rotation_euler = direction.to_track_quat('Z', 'Y').to_euler()
    return part


def finishes():
    return {name: material(name, color, metallic) for name, color, metallic in [
        ("Plaster", "f0d1a1", 0), ("Old oak", "694331", 0), ("Oak edges", "a46a43", 0),
        ("Stone", "aaa093", 0), ("Paving", "d5bca0", 0), ("Terra cotta", "9f463c", 0),
        ("Clay highlights", "c1634e", 0), ("Forest tile", "346251", 0),
        ("Green highlights", "4d7c65", 0), ("Window amber", "ffd582", 0),
        ("Brass", "e3ad56", .26), ("Deep green", "263c37", 0),
        ("Canvas", "f9dbad", 0), ("Canvas red", "b94137", 0), ("Sack", "b99d73", 0),
        ("Bread", "df984b", 0), ("Ivory", "f9e5b4", 0),
    ]}


def roof(parts, x, y, eave, width, depth, rise, roof_colors, timber):
    """Lay overlapping beveled tiles over a solid gable with a timber ridge."""
    import math
    half = width / 2
    angle = math.atan2(rise, half)
    span = math.hypot(rise, half)
    for side in (-1, 1):
        board = box("Roof underlay", (x + side * half * .5, y, eave + rise * .5),
                    (span + .05, depth, .10), roof_colors[0], .023)
        board.rotation_euler.y = side * angle
        for row in range(4):
            t = (row + .53) / 4
            for col in range(7):
                at_y = y + (col - 3) * depth / 7
                tile = box("Glazed roof tile", (x + side * half * t, at_y, eave + rise * (1 - t) + .067),
                           (span / 4 + .052, depth / 7 + .012, .038),
                           roof_colors[(row * 5 + col * 3 + (side == 1)) % 7 < 2], .012)
                tile.rotation_euler.y = side * angle
                parts.append(tile)
        parts.append(board)
    parts.append(box("Ridge cap", (x, y, eave + rise + .051), (.145, depth + .045, .085), roof_colors[0], .032))
    for face in (-1, 1):
        line = y + face * depth * .51
        parts.extend(beam("Bargeboard", (x, line, eave + rise), (x + side * half, line, eave),
                          .08, timber) for side in (-1, 1))


def window(parts, x, y, z, f, wide=.235):
    parts.extend([box("Window surround", (x, y, z), (wide, .062, .27), f["Old oak"], .026),
                  box("Amber glazing", (x, y - .037, z), (wide * .74, .022, .207), f["Window amber"], .015),
                  box("Window sill", (x, y - .045, z - .138), (wide * 1.16, .115, .05), f["Oak edges"], .012),
                  box("Window mullion", (x, y - .052, z), (.021, .024, .22), f["Old oak"]),
                  box("Window transom", (x, y - .052, z), (wide * .78, .022, .021), f["Old oak"])])


def duck_badge(parts, x, y, z, f):
    parts.extend([ellipsoid("Duck emblem body", (x - .02, y, z - .016), (.084, .015, .046), f["Brass"]),
                  ellipsoid("Duck emblem head", (x + .042, y, z + .038), (.038, .018, .042), f["Brass"]),
                  ellipsoid("Duck emblem beak", (x + .083, y, z + .025), (.033, .016, .018), f["Brass"])])


def building(kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    f = finishes()
    station = kind in ("duckpond", "bakery", "mill_road")
    width, depth, eave = {
        "duckpond": (1.52, .94, .92), "bakery": (1.70, 1.05, .77),
        "mill_road": (1.48, .97, .81), "cottage": (1.06, .88, .76),
        "watermill": (1.22, 1.03, 1.35),
    }[kind]
    front = -depth / 2
    landing = .105
    parts = [box("Foundation", (0, -.07, .051), (width + .28, depth + .46, .102), f["Stone"], .042),
             box("Painted masonry", (0, 0, (landing + eave) / 2), (width, depth, eave - landing + .012), f["Plaster"], .022)]
    for i in range(9 if station else 6):
        count = 9 if station else 6
        x = (i + .5) * (width + .20) / count - (width + .20) / 2
        parts.append(box("Platform flagstone", (x, front - .19, .095),
                         ((width + .20) / count - .011, .337, .045), f["Paving"], .009))
    for side in (-1, 1):
        for y in (front - .021, -front + .021):
            parts.append(box("Corner timber", (side * (width * .5 - .033), y, (eave + landing) / 2),
                             (.064, .055, eave - landing), f["Old oak"], .008))
    parts.append(box("Lintel beam", (0, front - .025, eave - .055), (width, .067, .075), f["Old oak"], .007))
    parts.append(box("Door surround", (0, front - .022, .365), (.32, .070, .52), f["Old oak"], .027))
    parts.append(box("Enamel door", (0, front - .061, .365), (.244, .024, .44), f["Deep green"], .022))
    parts.append(cylinder("Door knob", (.068, front - .084, .34), .021, .034, f["Brass"], "y", 10))
    for x in (-width * .32, width * .32):
        window(parts, x, front - .01, eave - .28, f, width * .18)
    colors = (f["Forest tile"], f["Green highlights"]) if kind == "mill_road" else (f["Terra cotta"], f["Clay highlights"])
    roof(parts, 0, 0, eave, width + .19, depth + .23, .35 if kind == "watermill" else .28, colors, f["Old oak"])
    if kind == "duckpond":
        gable_y = front - .145
        parts.append(box("Clock tower", (0, gable_y + .10, .90), (.59, .40, .72), f["Plaster"], .020))
        roof(parts, 0, gable_y + .10, 1.24, .69, .47, .25, colors, f["Old oak"])
        parts.append(cylinder("Clock bezel", (0, gable_y - .111, 1.112), .147, .032, f["Old oak"], "y", 28))
        parts.append(cylinder("Clock dial", (0, gable_y - .134, 1.112), .118, .026, f["Ivory"], "y", 28))
        for index in range(12):
            angle = index * pi / 6
            parts.append(cylinder("Clock mark", (.096 * sin(angle), gable_y - .152, 1.112 + .096 * cos(angle)),
                                  .009, .009, f["Old oak"], "y", 8))
        for end in [(-.033, 1.168), (.068, 1.126)]:
            parts.append(beam("Clock hand", (0, gable_y - .155, 1.112), (end[0], gable_y - .155, end[1]),
                              .016, f["Old oak"]))
        parts.append(cylinder("Duck emblem backing", (0, gable_y - .108, .84), .129, .036, f["Deep green"], "y", 24))
        duck_badge(parts, 0, gable_y - .137, .84, f)
    elif kind == "bakery":
        for index in range(11):
            finish = f["Canvas" if index % 2 else "Canvas red"]
            x = (index - 5) * .136
            canopy = box("Striped canopy", (x, front - .17, .69), (.139, .34, .036), finish, .012)
            canopy.rotation_euler.x = .21
            parts.append(canopy)
            parts.append(box("Canopy valance", (x, front - .328, .637), (.139, .030, .076), finish, .014))
        parts.append(box("Display counter", (0, front - .118, .368), (1.31, .22, .089), f["Old oak"], .017))
        for index in range(7):
            parts.append(ellipsoid("Loaf", ((index - 3) * .166, front - .155, .426),
                                   (.071, .053, .047), f["Bread"]))
        parts.extend([cylinder("Bread sign", (0, front - .108, .925), .153, .055, f["Deep green"], "y", 28),
                      ellipsoid("Sign loaf", (0, front - .150, .926), (.112, .026, .057), f["Bread"])])
        for x in (-.054, 0, .054):
            parts.append(beam("Loaf scoring", (x - .016, front - .174, .912), (x + .013, front - .174, .95), .013, f["Ivory"]))
    elif kind == "mill_road":
        for side in (-1, 1):
            parts.append(beam("Depot cross brace", (side * .33, front - .049, .18), (side * .67, front - .049, .72),
                              .055, f["Old oak"]))
        for index in range(4):
            parts.append(ellipsoid("Flour sack", (.52 + (index % 2) * .16, front - .18, .161 + (index // 2) * .093),
                                   (.087, .078, .066), f["Sack"]))
    else:
        parts.append(box("Chimney", (width * .30, .20, eave + .255), (.18, .172, .46), f["Stone"], .017))
        parts.append(box("Chimney crown", (width * .30, .20, eave + .468), (.22, .21, .047), f["Paving"], .008))
    if kind == "watermill":
        window(parts, 0, front - .03, 1.13, f, .31)
        for side in (-1, 1):
            parts.append(beam("Mill frame", (side * .055, front - .062, .70), (side * .53, front - .062, 1.28),
                              .078, f["Old oak"]))
        # Two spaced hoops and slats leave clear water gaps around the axle.
        center = (.675, .01, .585)
        parts.append(cylinder("Mill axle", center, .084, .41, f["Old oak"], "x", 16))
        for index in range(16):
            angle = index * pi / 8
            at_y = center[1] + .51 * cos(angle)
            at_z = center[2] + .51 * sin(angle)
            parts.append(beam("Wheel paddle", (.64, at_y, at_z), (1.01, at_y, at_z), .095, f["Oak edges"]))
            for x in (.65, .996):
                next_y, next_z = center[1] + .51 * cos(angle + pi / 8), center[2] + .51 * sin(angle + pi / 8)
                parts.append(beam("Wood rim", (x, at_y, at_z), (x, next_y, next_z), .075, f["Old oak"]))
                if index % 2 == 0:
                    parts.append(beam("Wheel spoke", (x, center[1], center[2]), (x, at_y, at_z), .059, f["Oak edges"]))
    group(kind, parts)
    export("village_" + kind)


if __name__ == "__main__":
    for module in ("duckpond", "bakery", "mill_road", "cottage", "watermill"):
        building(module)
