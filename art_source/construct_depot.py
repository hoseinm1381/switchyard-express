"""Build and render the game's miniature raised platforms with Blender."""

from pathlib import Path
from mathutils import Vector
import bpy


ROOT = Path(__file__).resolve().parent.parent
BASE_Z = 0.18
WALL_H = 0.95
EAVE_Z = BASE_Z + WALL_H
THEMES = [
    ("whistlewood", "#aa4f46", "#f1d4a1", "#567a65"),
    ("fogbrook", "#426360", "#c3ae88", "#2f514f"),
    ("frostpeak", "#688aa0", "#e8ead7", "#4a646d"),
    ("brassbell", "#a77343", "#d6b794", "#585e59"),
    ("stormwatch", "#786484", "#a9b9ac", "#414c53"),
    ("heartline", "#a9664e", "#e1c895", "#496753"),
]


def color(hex_code):
    channels = [int(hex_code[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(value / 12.92 if value < 0.04045 else ((value + 0.055) / 1.055) ** 2.4
                 for value in channels) + (1,)


def material(name, hex_code):
    result = bpy.data.materials.new(name)
    result.diffuse_color = color(hex_code)
    return result


def mesh(name, vertices, polygons, style):
    geometry = bpy.data.meshes.new(name)
    geometry.from_pydata(vertices, [], polygons)
    geometry.update()
    result = bpy.data.objects.new(name, geometry)
    bpy.context.scene.collection.objects.link(result)
    result.data.materials.append(style)
    return result


def block(name, style, start, end):
    x0, y0, z0 = start
    x1, y1, z1 = end
    vertices = [(x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),
                (x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)]
    faces = [(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]
    return mesh(name, vertices, faces, style)


def seats(upper, lower):
    top = max(vertex.co.z for vertex in lower.data.vertices)
    bottom = min(vertex.co.z for vertex in upper.data.vertices)
    gap = bottom - top
    if abs(gap) > 1e-5:
        raise ValueError(f"{upper.name} to {lower.name}: {gap:+.6f} m")
    print(f"Verified {upper.name} bottom = {lower.name} top @ {top:.3f} m")


def build(depot):
    name, roof_hex, wall_hex, trim_hex = depot
    roof_mat = material("Painted roof", roof_hex)
    plaster = material("Warm plaster", wall_hex)
    trim = material("Painted frames", trim_hex)
    foundation = material("Stone platform", "#81736b")
    glass = material("Warm window light", "#ffe0a0")
    base = block("Stone platform", foundation, (-1.56,-0.82,0), (1.56,0.76,BASE_Z))
    walls = block("Station walls", plaster, (-1.23,-0.54,BASE_Z), (1.23,0.57,EAVE_Z))
    roof = mesh("Gabled oak roof",
                [(-1.42,-.71,EAVE_Z),(1.42,-.71,EAVE_Z),(1.42,.77,EAVE_Z),(-1.42,.77,EAVE_Z),
                 (-1.42,.03,1.63),(1.42,.03,1.63)],
                [(3,2,1,0),(0,1,5,4),(2,3,4,5),(0,4,3),(1,2,5)], roof_mat)
    seats(walls, base)
    seats(roof, walls)
    block("Fascia below eaves", trim, (-1.32,-.616,1.055), (1.32,-.536,1.12))
    block("Entrance frame", trim, (-.23,-.59,BASE_Z), (.23,-.53,.9))
    block("Door glass", glass, (-.15,-.60,.51), (.15,-.575,.79))
    for panel_num, x in enumerate((-.75, .75), 1):
        block(f"Window {panel_num} casing", trim, (x-.2,-.59,.51), (x+.2,-.54,.9))
        block(f"Window {panel_num} glazing", glass, (x-.146,-.600,.565), (x+.146,-.588,.845))
        block(f"Window {panel_num} sash", trim, (x-.025,-.610,.565), (x+.025,-.596,.845))
        block(f"Window {panel_num} stone sill", foundation, (x-.25,-.65,.46), (x+.25,-.53,.51))
    block("Brass station plate", glass, (-.26,-.618,.953), (.26,-.614,1.022))
    block("Platform step", foundation, (-.39,-.98,0), (.39,-.815,.105))
    return name


def render(name):
    # Presentation is added after the dimensions and assembly checks pass.
    data = bpy.data.cameras.new("Depot sprite camera")
    camera = bpy.data.objects.new("Depot sprite camera", data)
    bpy.context.scene.collection.objects.link(camera)
    camera.location = (4, -8, 5.7)
    camera.rotation_euler = (Vector((0,0,.76)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    data.type = "ORTHO"
    data.ortho_scale = 4.4
    scene = bpy.context.scene
    scene.camera = camera
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.display.shading.cavity_type = "BOTH"
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_x = 192
    scene.render.resolution_y = 144
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(ROOT / "art" / f"depot_{name}.png")
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera, do_unlink=True)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    all_depots = []
    for theme in THEMES:
        model = build(theme)
        objects = list(bpy.context.scene.collection.objects)
        render(model)
        collection = bpy.data.collections.new(model.capitalize() + " Depot")
        all_depots.append(collection)
        for obj in objects:
            collection.objects.link(obj)
            bpy.context.scene.collection.objects.unlink(obj)
    for index, collection in enumerate(all_depots):
        bpy.context.scene.collection.children.link(collection)
        for obj in collection.objects:
            obj.location.x += index * 3.7
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art_source" / "valley_depots.blend"))
