"""Build five original chapter-end illustrations in one editable Blender file."""

from math import cos, pi, sin
from pathlib import Path
from random import Random

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector


ROOT = Path(__file__).resolve().parent.parent
TABLE_TOP = 0.0
PAPER = 0.034
INK = "#604739"
GOLD = "#dfad60"
IVORY = "#f7e4b9"


def material(hex_code):
    name = f"Pigment {hex_code}"
    if name not in bpy.data.materials:
        swatch = bpy.data.materials.new(name)
        channels = [int(hex_code[offset:offset + 2], 16) / 255 for offset in (1, 3, 5)]
        swatch.diffuse_color = (*[value / 12.92 if value < 0.04045
                                  else ((value + 0.055) / 1.055) ** 2.4 for value in channels], 1.0)
    return bpy.data.materials[name]


def mesh(name, vertices, faces, pigment):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    data.materials.append(material(pigment))
    item = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(item)
    return item


def prism(name, points, bottom, top, pigment):
    assert top > bottom and len(points) > 2, name
    count = len(points)
    area = sum(x * points[(i + 1) % count][1] - y * points[(i + 1) % count][0]
               for i, (x, y) in enumerate(points))
    assert abs(area) > 0.000001, name
    perimeter = points if area > 0 else points[::-1]
    vertices = [(x, y, z) for z in (bottom, top) for x, y in perimeter]
    faces = [tuple(reversed(range(count))), tuple(range(count, count * 2))]
    faces += [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    return mesh(name, vertices, faces, pigment)


class Layout:
    """A sheet's overprinted shapes share its origin, angle, and paper face."""

    def __init__(self, x=0, y=0, angle=0):
        self.x = x
        self.y = y
        self.angle = angle

    def point(self, x, y):
        return (self.x + x * cos(self.angle) - y * sin(self.angle),
                self.y + x * sin(self.angle) + y * cos(self.angle))

    def slab(self, name, points, z, depth, pigment):
        return prism(name, [self.point(x, y) for x, y in points], z, z + depth, pigment)

    def rect(self, name, center, extent, z, depth, pigment):
        x, y = center
        w, h = (value * 0.5 for value in extent)
        return self.slab(name, [(x - w, y - h), (x + w, y - h),
                                (x + w, y + h), (x - w, y + h)], z, depth, pigment)

    def disc(self, name, center, radius, z, depth, pigment, faces=16):
        x, y = center
        outline = [(x + radius * cos(index * 2 * pi / faces), y + radius * sin(index * 2 * pi / faces))
                   for index in range(faces)]
        return self.slab(name, outline, z, depth, pigment)

    def line(self, name, points, width, z, pigment):
        curve = bpy.data.curves.new(name, "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = width * 0.5
        curve.bevel_resolution = 0
        curve.use_fill_caps = True
        spline = curve.splines.new("POLY")
        spline.points.add(len(points) - 1)
        for point, (x, y) in zip(spline.points, points, strict=True):
            point.co = (*self.point(x, y), z + width * 0.25, 1)
        curve.materials.append(material(pigment))
        item = bpy.data.objects.new(name, curve)
        bpy.context.scene.collection.objects.link(item)


def plate(name, width, length, pigment, layout, z=TABLE_TOP):
    page = layout.rect(name, (0, 0), (width, length), z, PAPER, pigment)
    assert abs(min(vertex.co.z for vertex in page.data.vertices) - z) < 0.000001
    return z + PAPER


def border(page, width, length, z, pigment):
    w, h = width * 0.5, length * 0.5
    page.line("Printed ruled edge", [(-w, -h), (w, -h), (w, h), (-w, h), (-w, -h)], 0.022, z, pigment)


def writing(page, start, widths, z, pigment=INK):
    rng = Random(733)
    x, y = start
    for index, width in enumerate(widths):
        baseline = y - index * 0.21
        points = [(x + width * pos / 16, baseline + rng.uniform(-0.026, 0.029)) for pos in range(17)]
        page.line(f"Handwritten rule {index + 1}", points, 0.024, z, pigment)


def mountains(page, from_x, y, span, z, pattern, pigment):
    step = span / (len(pattern) - 1)
    peaks = [(from_x + index * step, y + height) for index, height in enumerate(pattern)]
    page.slab("Printed ridge silhouette", [(from_x, y - 0.01), (from_x + span, y - 0.01), *reversed(peaks)],
              z, 0.002, pigment)


def photo_crew(page, z):
    """Four sepia silhouettes stand on the cinder path in the print."""
    ink, face, apron = "#534136", "#a68960", "#796246"
    for index, (x, height) in enumerate([(-2.15, 0.71), (-1.76, 0.84), (-1.35, 0.76), (-0.95, 0.99)]):
        feet = -1.06 + (index % 2) * 0.05
        shoulder = feet + height * 0.68
        for foot in (-0.064, 0.064):
            page.rect("Crew member's boot on the path", (x + foot, feet + 0.11), (0.082, 0.22), z, 0.002, ink)
        page.slab("Crew jacket in the photograph", [(x - 0.13, feet + 0.19), (x + 0.12, feet + 0.19),
                  (x + 0.14, shoulder - 0.08), (x + 0.075, shoulder + 0.04),
                  (x - 0.08, shoulder + 0.04), (x - 0.15, shoulder - 0.06)], z + 0.002, 0.002, ink)
        page.rect("Work apron in the photograph", (x + 0.016, feet + 0.31), (0.122, 0.23), z + 0.005, 0.001, apron)
        page.disc("Crew face in the photograph", (x + 0.016, shoulder + 0.132), 0.102, z + 0.005, 0.002, face, 10)
        if index == 3:
            for side in (-1, 1):
                ear = x + side * 0.05
                page.slab("Rabbit conductor's ear", [(ear - 0.026, shoulder + 0.18), (ear + 0.028, shoulder + 0.18),
                          (ear + side * 0.05, shoulder + 0.40), (ear - 0.012, shoulder + 0.465)],
                          z + 0.006, 0.002, ink)
            page.rect("Conductor's hat band", (x + 0.01, shoulder + 0.191), (0.23, 0.035), z + 0.009, 0.002, "#d0aa69")
        else:
            page.rect("Crew hat in the photograph", (x + 0.018, shoulder + 0.22), (0.244, 0.065), z + 0.007, 0.002, ink)


def photograph():
    page = Layout(-0.55, -0.03, -0.09)
    z = plate("Glass-negative photograph on card", 5.9, 3.55, IVORY, page)
    page.rect("Sepia sky", (0, 0.17), (5.43, 2.91), z, 0.003, "#caab78")
    z += 0.004
    page.disc("Sun in the photograph", (-1.53, 0.97), 0.35, z, 0.003, "#e6c68d")
    mountains(page, -2.71, 0.02, 5.42, z + 0.005, [0.23, 0.86, 0.35, 0.73, 1.22, 0.58, 0.81, 0.28], "#907557")
    mountains(page, -2.71, -0.68, 5.42, z + 0.009, [0.52, 0.91, 0.28, 0.58, 0.43, 0.97, 0.68], "#6c5a47")
    page.slab("Cinder path in the photograph", [(-2.71, -1.28), (2.71, -1.28), (2.71, -0.65),
              (0.95, -0.47), (-2.71, -0.68)], z + 0.012, 0.002, "#8c7052")
    for index in range(8):
        y = -1.22 + index * 0.108
        width = 0.67 - index * 0.069
        center = -0.24 + index * 0.105
        page.rect("Sleeper in the photograph", (center, y), (width * 2.0, 0.047), z + 0.016, 0.003, "#543f35")
    page.line("Left rail in the photograph", [(-0.77, -1.26), (0.30, -0.58), (0.66, -0.45)], 0.038, z + 0.022, "#ddbf85")
    page.line("Right rail in the photograph", [(0.27, -1.26), (0.61, -0.58), (0.73, -0.45)], 0.038, z + 0.022, "#ddbf85")
    photo_crew(page, z + 0.027)
    page.rect("Abandoned signal mast", (1.72, -0.11), (0.085, 1.69), z + 0.022, 0.002, "#4d3b31")
    page.rect("Abandoned signal face", (1.72, 0.66), (0.35, 0.47), z + 0.025, 0.002, "#4d3b31")
    page.disc("Abandoned signal lens", (1.72, 0.67), 0.091, z + 0.028, 0.002, "#af7646")
    writing(page, (-2.57, -1.51), [1.43], z, "#967555")
    sleeve = Layout(3.35, -0.86, 0.14)
    label_face = plate("Old shutter-release ticket", 1.57, 0.83, "#bf9560", sleeve)
    border(sleeve, 1.35, 0.61, label_face, "#8b5d48")
    writing(sleeve, (-0.52, 0.12), [1.02, 0.75], label_face)
    return (*page.point(1.72, 0.67), z + 0.031)


def letter():
    sleeve = Layout(-1.67, -0.06, -0.16)
    base = plate("Fogbrook envelope", 3.35, 2.2, "#b58358", sleeve)
    sleeve.slab("Open envelope flap", [(-1.65, 1.03), (1.65, 1.03), (0.56, 1.81), (-0.56, 1.81)],
                base, PAPER, "#c99b6b")
    sleeve.slab("Envelope left fold", [(-1.61, -1.04), (0.13, 0.04), (-1.61, 1.04)], base, PAPER, "#dbb782")
    sleeve.slab("Envelope right fold", [(1.61, 1.04), (-0.14, 0.05), (1.61, -1.04)], base + PAPER, PAPER, "#c99866")
    sleeve.disc("Cracked wax seal", (-0.94, -0.43), 0.23, base + PAPER * 2, 0.015, "#8a4b53")
    page = Layout(1.10, -0.02, 0.12)
    z = plate("Elio's letter", 4.02, 3.0, IVORY, page, base + PAPER * 2)
    border(page, 3.74, 2.74, z, "#bc9165")
    writing(page, (-1.63, 0.94), [1.84, 1.63, 2.40, 2.78, 2.12, 1.56, 1.03], z)
    page.rect("Unposted Frostpeak stamp", (1.34, 0.70), (0.93, 0.9), z, 0.005, "#7e9ca0")
    page.slab("Tower on Elio's stamp", [(1.10, 0.36), (1.51, 0.36), (1.40, 0.97), (1.20, 0.97)], z + 0.006, 0.003, "#3b5155")
    page.slab("Watchtower roof on stamp", [(1.13, 0.94), (1.50, 0.94), (1.30, 1.13)], z + 0.01, 0.003, "#314348")
    page.rect("Watchtower light on stamp", (1.30, 0.83), (0.104, 0.089), z + 0.012, 0.003, "#f2dba1")
    for index, x in enumerate([0.97, 1.23]):
        page.disc(f"Conductor's tap mark {index + 1}", (x, -1.02), 0.05, z, 0.006, "#764953")


def bell_shell(x, y):
    # Continuous outer and inner walls meet at the bell's flat seating lip.
    profile = [(1.08, 0.0), (1.10, 0.14), (0.89, 0.25), (0.69, 0.58), (0.57, 1.05), (0.37, 1.29),
               (0.22, 1.32), (0.29, 1.17), (0.45, 1.01), (0.55, 0.57), (0.76, 0.23), (0.92, 0.0)]
    count = 28
    vertices = [(x + radius * cos(index * 2 * pi / count), y + radius * sin(index * 2 * pi / count), z)
                for radius, z in profile for index in range(count)]
    faces = []
    for index in range(len(profile)):
        next_ring = (index + 1) % len(profile)
        for side in range(count):
            next_side = (side + 1) % count
            faces.append((index * count + side, index * count + next_side,
                          next_ring * count + next_side, next_ring * count + side))
    bell = mesh("Frostpeak cast signal bell", vertices, faces, "#bd8b46")
    assert min(vertex.co.z for vertex in bell.data.vertices) == TABLE_TOP
    bell.data.materials.append(material("#e9bd72"))
    for index, face in enumerate(bell.data.polygons):
        if index // count in (0, 4):
            face.material_index = 1
    stand = Layout(x, y)
    stand.disc("Signal bell crown", (0, 0), 0.23, 1.32, 0.13, "#795d45", 12)
    stand.disc("Brass crown pin", (0, 0), 0.11, 1.45, 0.14, "#cd9e59", 12)


def tower_tape():
    bell_shell(-2.35, 0.13)
    tape = Layout(0.88, -0.12, 0.07)
    z = plate("Decoded punched signal tape", 4.1, 1.58, "#edce9b", tape)
    border(tape, 3.91, 1.39, z, "#987857")
    for row, offsets in enumerate([[0, 1, 4, 6, 7, 10, 13, 14, 16], [0, 3, 4, 5, 8, 10, 11, 14, 16]]):
        for index in offsets:
            tape.disc("Telegraph tape punch", (-1.79 + index * 0.22, 0.39 - row * 0.78), 0.040, z, 0.002, "#715848", 8)
    for index, (x, width) in enumerate([(-1.48, 0.11), (-1.14, 0.12), (-0.55, 0.41),
                                        (0.18, 0.11), (0.56, 0.11), (1.32, 0.50)]):
        tape.rect(f"Recovered signal {index + 1}", (x, 0.02), (width, 0.12), z, 0.005, "#87583e")
    coil = Layout(3.08, 1.03, -0.14)
    coil.rect("Loose decoding card", (0, 0), (1.15, 0.7), TABLE_TOP, PAPER, "#a88968")
    writing(coil, (-0.40, 0.06), [0.8, 0.58], PAPER)
    return (*tape.point(0.56, 0.02), z + 0.012)


def book_pages():
    layout = Layout(-0.13, -0.03, -0.055)
    layout.rect("Brassbell archive ledger case", (0, 0), (6.88, 3.54), TABLE_TOP, 0.099, "#684844")
    for side in (-1, 1):
        origin = layout.point(side * 1.655, 0)
        page = Layout(*origin, layout.angle)
        z = plate("Printed schedule" if side < 0 else "Clerk's second ledger", 3.27, 3.29, IVORY, page, 0.099)
        border(page, 3.02, 3.05, z, "#b7a382")
        for idx in range(8):
            y = 1.11 - idx * 0.34
            page.line("Ledger cross rule", [(-1.38, y), (1.38, y)], 0.019, z, "#b6a189")
        for idx in range(4):
            x = -1.01 + idx * 0.53
            page.line("Ledger vertical rule", [(x, -1.24), (x, 1.18)], 0.021, z, "#b6a189")
        if side < 0:
            writing(page, (-1.3, 1.31), [1.70], z)
            for idx in range(4):
                page.rect("Official arrival mark", (-1.2 + idx * 0.54, 0.93 - (idx % 2) * 0.33), (0.16, 0.06), z, 0.006, INK)
            page.line("Archive cancellation mark", [(-1.06, -0.99), (0.94, -0.27)], 0.08, z, "#98564d")
            page.line("Archive cancellation crossbar", [(-0.67, -0.33), (0.45, -0.99)], 0.07, z, "#98564d")
        else:
            writing(page, (-1.3, 1.31), [1.93], z)
            stations = [(-1.15, -0.94), (-0.72, -0.44), (-0.03, -0.59), (0.56, 0.07), (1.13, 0.70)]
            page.line("Omitted Heartline on the second page", stations, 0.075, z, "#4c7777")
            for index, point in enumerate(stations):
                page.disc(f"Clerk's stop mark {index + 1}", point, 0.085, z + 0.025, 0.018, "#a75b4a")
    layout.rect("Exposed linen along the gutter", (0, 0), (0.075, 3.29), 0.099, PAPER, "#9a765a")
    pen = Layout(3.2, -1.78, -0.48)
    pen.rect("Archive pencil body", (0, 0), (1.45, 0.15), 0, 0.075, "#a16a42")
    pen.slab("Archive pencil point", [(0.72, -0.075), (1.07, 0), (0.72, 0.075)], 0, 0.072, "#e2bb80")


def survey():
    page = Layout(0.6, -0.03, 0.1)
    z = plate("Elio's complete Heartline survey", 6.58, 3.6, IVORY, page)
    border(page, 6.29, 3.32, z, "#b5966b")
    for x in (-1.65, 0, 1.65):
        page.line("Survey fold", [(x, -1.62), (x, 1.61)], 0.028, z, "#dbc392")
    for offset in (0, 0.15, 0.30):
        page.line("Survey contour", [(-2.99, 0.75 + offset), (-2.57, 1.09 + offset), (-1.94, 0.93 + offset),
                  (-1.4, 1.23 + offset), (-0.51, 1.03 + offset), (-0.12, 1.22 + offset)], 0.021, z, "#959d79")
        page.line("Survey contour", [(0.46, -1.39 + offset), (1.12, -1.21 + offset), (1.77, -1.36 + offset),
                  (2.51, -1.09 + offset), (2.92, -0.77 + offset)], 0.019, z, "#959d79")
    page.line("Floodplain river traced in blue", [(-2.1, -1.59), (-1.61, -1.02), (-0.92, -0.72), (-0.42, -0.06),
              (-0.78, 0.53), (-0.25, 1.08), (0.23, 1.60)], 0.14, z, "#8da9a0")
    route = [(-2.73, -0.98), (-2.10, -0.50), (-1.4, -0.63), (-0.64, -0.28), (0.17, -0.44), (0.91, 0.18),
             (1.67, 0.04), (2.00, 0.68), (2.68, 1.04)]
    page.line("Restored route in survey ink", route, 0.075, z + 0.022, "#9e5f54")
    for index, point in enumerate(route[::2]):
        page.disc(f"Survey stop {index + 1}", point, 0.072, z + 0.046, 0.015, "#6b493d")
    page.disc("Far station marked open", route[-1], 0.154, z + 0.049, 0.021, "#557561")
    page.disc("Far station lamp in survey ink", route[-1], 0.083, z + 0.070, 0.008, "#edc168")
    case = Layout(-3.18, -0.28, 0.53)
    case_top = PAPER + 0.34
    case.rect("Dry map case", (0, 0), (1.02, 2.53), PAPER, 0.34, "#5a4d49")
    for point in (-0.86, 0.86):
        case.rect("Brass map-case trim", (0, point), (1.02, 0.15), case_top, 0.024, GOLD)
    case.rect("Map-case spring latch housing", (0, -0.06), (0.55, 0.44), case_top, 0.039, "#98724c")
    case.rect("Seated spring latch tongue", (0, -0.071), (0.30, 0.23), case_top + 0.039, 0.029, "#e2b877")
    return (*page.point(*route[-1]), z + 0.08)


def compose(number, title, desk_color, artist):
    scene = bpy.data.scenes.new(title)
    bpy.context.window.scene = scene
    surface = Layout()
    surface.rect("Dispatcher's tabletop", (0, 0), (14, 12), -0.18, 0.18, desk_color)
    for index in range(8):
        surface.line("Desk board seam", [(-7, -5.2 + index * 1.45), (7, -5.2 + index * 1.45)],
                     0.026, -0.005, "#453a39")
    mark = artist()
    camera = bpy.data.objects.new("Illustration camera", bpy.data.cameras.new("Illustration camera"))
    scene.collection.objects.link(camera)
    camera.location = (0.0, -5.7, 10.8)
    camera.rotation_euler = (Vector((0, 0, 0.15)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 9.55
    scene.camera = camera
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "MATERIAL"
    shading.show_shadows = True
    shading.show_cavity = True
    shading.cavity_type = "BOTH"
    shading.cavity_ridge_factor = 0.62
    shading.cavity_valley_factor = 0.72
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.24
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 91
    scene.render.resolution_x = 1152
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(ROOT / "art" / f"chapter_{number:02d}.jpg")
    bpy.context.view_layer.update()
    if mark is not None:
        projected = world_to_camera_view(scene, camera, Vector(mark))
        assert 0.08 < projected.x < 0.92 and 0.08 < projected.y < 0.92, title
        print(f"Chapter {number} signal mark: ({projected.x:.4f}, {1.0 - projected.y:.4f})", flush=True)
    bpy.ops.render.render(write_still=True)
    meshes = [obj for obj in scene.objects if obj.type == "MESH"]
    assert meshes and len({obj.data for obj in meshes}) == len(meshes), title
    print(f"Chapter {number} assembled from {len(meshes)} single-user meshes", flush=True)
    return scene


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    starter = bpy.context.scene
    scenes = [compose(*definition) for definition in [
        (1, "Junction Nine · The old photograph", "#635044", photograph),
        (2, "Fogbrook · Elio's letter", "#395657", letter),
        (3, "Frostpeak · The signal tape", "#475863", tower_tape),
        (4, "Brassbell · The second ledger", "#6a5244", book_pages),
        (5, "Stormwatch · The recovered survey", "#454950", survey),
    ]]
    bpy.context.window.scene = scenes[0]
    bpy.data.scenes.remove(starter)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art_source" / "chapter_clues.blend"))


if __name__ == "__main__":
    main()
