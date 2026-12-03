"""Validate Blender's GLB outputs and their dispatch-coordinate interfaces."""

import csv
import json
from pathlib import Path
import struct


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "art" / "railway_3d"
STOCK = ("locomotive", "locomotive_streamliner", "locomotive_industrial", "coach", "mail_van", "freight_wagon", "work_wagon")
NAMED_BUILDS = tuple(f"locomotive_build_{index:02d}" for index in range(16))
SERVICE_BUILDS = tuple(f"locomotive_service_{kind}" for kind in (
    "passenger", "bakery", "maintenance", "rescue", "festival", "snowplow", "midnight", "runaway"))
GAUGE = 0.42
WHEEL_RADIUS = 0.145
EPSILON = 1e-5


def read_glb(path):
    data = path.read_bytes()
    magic, version, size, chunk_size, chunk_type = struct.unpack_from("<4sIII4s", data)
    assert magic == b"glTF" and version == 2 and size == len(data) and chunk_type == b"JSON", path
    return json.loads(data[20:20 + chunk_size].decode("utf-8"))


def validate_documents():
    with (ROOT / "ASSET_LICENSE_MANIFEST.csv").open(encoding="utf-8-sig", newline="") as stream:
        manifest = {entry["runtime_location"] for entry in csv.DictReader(stream)}
    documents = {}
    for path in sorted(ASSETS.glob("*.glb")):
        assert path.relative_to(ROOT).as_posix() in manifest, f"Missing manifest entry for {path.name}"
        document = read_glb(path)
        assert all("uri" not in buffer for buffer in document["buffers"]), f"External buffer in {path.name}"
        assert all("uri" not in image for image in document.get("images", [])), f"External image in {path.name}"
        assert document.get("scenes") and document.get("meshes"), f"No visible scene in {path.name}"
        accessors = document["accessors"]
        triangles = sum(accessors[primitive["indices"]]["count"] // 3
                        for mesh in document["meshes"] for primitive in mesh["primitives"])
        print(f"{path.stem:22} {triangles:5} mesh triangles, {len(document['materials']):2} materials")
        documents[path.stem] = document
    return documents


def validate_stock(name, document):
    nodes = {node["name"]: node for node in document["nodes"]}
    assert "CouplerRear" in nodes, f"{name} rear coupling socket"
    x, y, z = nodes["CouplerRear"]["translation"]
    assert abs(x) < EPSILON and abs(y - .22) < EPSILON and abs(z + .49 * .86) < EPSILON, name
    if name.startswith("locomotive"):
        for part in ("Exhaust", "RodLeft", "RodRight"):
            assert part in nodes, f"{name} {part}"
        assert any(material["name"] == "Headlight lens" for material in document["materials"])
    else:
        assert "CouplerFront" in nodes, f"{name} front coupling socket"
    wheels = []
    for side in ("L", "R"):
        for end in ("F", "B"):
            name_of_wheel = f"Wheel_{side}_{end}"
            node = nodes[name_of_wheel]
            x, y, z = node["translation"]
            meshes = document["meshes"][node["mesh"]]["primitives"]
            assert len(meshes) == 1 and "COLOR_0" in meshes[0]["attributes"], f"{name} {name_of_wheel} batched palette"
            tread = min(document["accessors"][mesh["attributes"]["POSITION"]]["min"][1] for mesh in meshes)
            assert abs(abs(x) - GAUGE / 2) < EPSILON, f"{name} {name_of_wheel} gauge"
            assert abs(y - WHEEL_RADIUS) < EPSILON and abs(y + tread) < EPSILON, f"{name} {name_of_wheel} contact"
            assert (z > 0) == (end == "F"), f"{name} {name_of_wheel} axes"
            wheels.append(node)
    assert len(wheels) == 4 and any(mat["name"] == "Livery" for mat in document["materials"])


def validate_silhouettes(assets, builds):
    silhouettes = set()
    for name in builds:
        document = assets[name]
        hull = next(node for node in document["nodes"] if node["name"] == "Locomotive")
        positions = [document["accessors"][part["attributes"]["POSITION"]]
                     for part in document["meshes"][hull["mesh"]]["primitives"]]
        fingerprint = tuple((position["count"], *position["min"], *position["max"]) for position in positions)
        assert fingerprint not in silhouettes, f"{name} repeats another build's geometry"
        silhouettes.add(fingerprint)


def validate_regional_props(assets):
    for name, document in assets.items():
        if not name.startswith("regional_"):
            continue
        mesh, = document["meshes"]
        primitive, = mesh["primitives"]
        attributes = primitive["attributes"]
        assert "COLOR_0" in attributes, f"{name}: no baked palette"
        bounds = document["accessors"][attributes["POSITION"]]
        assert abs(bounds["min"][1]) < EPSILON, f"{name}: pivot no longer touches the ground"
        width = max(abs(bounds["min"][0]), abs(bounds["max"][0]))
        depth = max(abs(bounds["min"][2]), abs(bounds["max"][2]))
        assert width * width + depth * depth < 0.90 ** 2, f"{name}: clearance radius"


if __name__ == "__main__":
    assets = validate_documents()
    critical_stock = ("locomotive_parade", "carriage_passenger", "carriage_festival")
    rolling_stock = STOCK + NAMED_BUILDS + SERVICE_BUILDS + critical_stock
    for stock in rolling_stock:
        validate_stock(stock, assets[stock])
    hero_nodes = {node["name"]: node for node in assets["locomotive_parade"]["nodes"]}
    for socket in ("Chimney", "Headlamp", "Roof", "Front", "Whistle", "Trim"):
        assert len(hero_nodes["Socket_" + socket]["children"]) == 2
        assert socket + "0" in hero_nodes and socket + "1" in hero_nodes
    validate_silhouettes(assets, NAMED_BUILDS + SERVICE_BUILDS + STOCK[:3])
    validate_regional_props(assets)
    print(f"KIT {len(assets)} self-contained assets and {len(rolling_stock)} checked rolling-stock rigs")
