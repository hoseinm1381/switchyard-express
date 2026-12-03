extends RefCounted

const Props := preload("res://shell/yard3d/cosmetic_models.gd")
const DUCKPOND := preload("res://art/railway_3d/village_duckpond.glb")
const BAKERY := preload("res://art/railway_3d/village_bakery.glb")
const MILL_ROAD := preload("res://art/railway_3d/village_mill_road.glb")
const COTTAGE := preload("res://art/railway_3d/village_cottage.glb")
const WATERMILL := preload("res://art/railway_3d/village_watermill.glb")
const POND := Vector3(-6.30, 0.028, 2.25)
const POND_RADII := Vector2(2.05, 1.58)

var crossing_gates: Array[Node3D] = []
var ground_timber := Props.finish(Color("#614131"))
var rim := Props.finish(Color("#9d613e"))
var warm_brass := Props.finish(Color("#c69253"))
var cream := Props.finish(Color("#f4dfad"))
var lantern := Props.finish(Color("#ffd491"), true)
var green := Props.finish(Color("#49703d"))
var bloom := Props.finish(Color("#e785a1"))
var petal := Props.finish(Color("#ffc6c8"))
var rock := Props.finish(Color("#b4a68e"))


func place(yard: Node3D, occupied: Array[Vector3]) -> void:
	var first_prop := yard.get_child_count()
	var random := RandomNumberGenerator.new()
	random.seed = 81224
	_pond(yard, random)
	_landmark(yard, WATERMILL, Vector3(-7.83, 0.01, -3.96), -0.16, 1.00)
	for at: Vector3 in [Vector3(-7.83, 0, -3.96), POND, Vector3(0.25, 0, 4.48)]:
		occupied.append(at)
	for detail in [
		[Vector3(-0.68, 0.05, 4.52), -0.42, 1.0],
		[Vector3(0.68, 0.05, 4.76), 0.15, 1.15],
		[Vector3(-3.75, 0.08, -4.56), -0.36, 0.81],
	]:
		_landmark(yard, COTTAGE, detail[0], detail[1], detail[2])
		occupied.append(detail[0])
	for at: Vector3 in [Vector3(-8.38, 0, 3.72), Vector3(-4.3, 0, 4.68),
			Vector3(2.03, 0, 4.75), Vector3(5.85, 0, -4.68), Vector3(9.8, 0, 0.98)]:
		_blossom(yard, at, random)
		occupied.append(at)
	for at: Vector3 in [Vector3(-6.75, 0, -4.12), Vector3(-5.05, 0, -3.86),
			Vector3(6.1, 0, -3.33), Vector3(7.35, 0, 0.71), Vector3(8.95, 0, 3.02)]:
		_lamp(yard, at)
		occupied.append(at)
	for fence in [[Vector3(-8.4, 0, 4.81), Vector3(-5.63, 0, 5.44)],
			[Vector3(-1.68, 0, 5.31), Vector3(1.58, 0, 5.31)],
			[Vector3(3.2, 0, -4.58), Vector3(5.12, 0, -5.1)]]:
		_fence(yard, fence[0], fence[1], 8)
	for patch: Vector3 in [Vector3(-8.5, 0, 4.3), Vector3(-4.39, 0, 4.42), Vector3(-1.65, 0, 4.82),
			Vector3(0.20, 0, 5.13), Vector3(4.41, 0, -4.75), Vector3(8.8, 0, 1.23),
			Vector3(-4.85, 0, -3.75), Vector3(-1.90, 0, 0.34), Vector3(1.99, 0, 0.70)]:
		_flowers(yard, patch, random)
	_instance_static_props(yard, first_prop)
	_crossing(yard)


func station(yard: Node3D, node: String, rail: Vector3) -> Node3D:
	match node:
		"U": return _landmark(yard, DUCKPOND, Vector3(rail.x - 0.35, 0.01, rail.z - 1.05), 0.07, 1.08)
		"M": return _landmark(yard, BAKERY, Vector3(rail.x - 0.18, 0.01, rail.z - 1.08), 0.07, 1.03)
		"L": return _landmark(yard, MILL_ROAD, Vector3(rail.x - 0.18, 0.01, rail.z - 1.03), 0.07, 1.04)
	return null


func _landmark(yard: Node3D, scene: PackedScene, at: Vector3, turn: float, size: float) -> Node3D:
	var building := scene.instantiate() as Node3D
	building.position = at
	building.rotation.y = turn
	building.scale = Vector3.ONE * size
	yard.add_child(building)
	return building


func _pond(yard: Node3D, random: RandomNumberGenerator) -> void:
	var shallows := Props.finish(Color("#4e9990"))
	var pool := Props.finish(Color("#267e93"))
	var ripple := Props.finish(Color("#8bc4b8"))
	var rush := Props.finish(Color("#828641"))
	Props.cylinder(yard, POND, 1.0, 0.048, shallows, 38).scale = Vector3(POND_RADII.x, 1.0, POND_RADII.y)
	Props.cylinder(yard, POND + Vector3.UP * 0.029, 1.0, 0.013, pool, 40).scale = Vector3(1.88, 1.0, 1.45)
	for i in 24:
		var angle := TAU * i / 24
		var at := POND + Vector3(cos(angle) * POND_RADII.x, 0.04, sin(angle) * POND_RADII.y)
		if i in [10, 11, 12, 13, 14]:
			continue
		var size := random.randf_range(0.085, 0.21)
		var stone := Props.sphere(yard, at, Vector3(size * 1.75, size * 0.62, size), rock)
		stone.rotation.y = random.randf_range(0, TAU)
		if i % 3 == 0:
			for j in 3:
				var offset := Vector3((j - 1) * 0.075, 0.15, 0.032 * j)
				Props.cylinder(yard, at + offset, 0.014, 0.26 + j * 0.08, rush, 6).rotation.z = (j - 1) * 0.18
	for i in 10:
		var angle := i * 2.39
		var at := POND + Vector3(cos(angle) * 1.48, 0.05, sin(angle) * 1.0)
		if i % 3 == 0:
			Props.cylinder(yard, at, 0.145, 0.024, green, 12)
			Props.sphere(yard, at + Vector3.UP * 0.035, Vector3(0.068, 0.041, 0.065), petal)
		else:
			Props.box(yard, at, Vector3(random.randf_range(0.18, 0.42), 0.008, 0.024), ripple)


func _blossom(yard: Node3D, at: Vector3, random: RandomNumberGenerator) -> void:
	var crown := at + Vector3.UP * random.randf_range(1.02, 1.35)
	_beam(yard, at, crown, 0.12, ground_timber)
	for i in 6:
		var angle := i * TAU / 6
		var branch := crown + Vector3(cos(angle) * 0.49, 0.12 + 0.18 * (i % 2), sin(angle) * 0.42)
		_beam(yard, at.lerp(crown, 0.52), branch, 0.07, ground_timber)
		Props.sphere(yard, branch, Vector3(0.40, 0.30, 0.39), bloom)
		for detail in 4:
			var shift := Vector3(random.randf_range(-0.24, 0.24), random.randf_range(0.11, 0.33),
				random.randf_range(-0.24, 0.24))
			Props.sphere(yard, branch + shift, Vector3(0.20, 0.15, 0.17), petal)


func _flowers(yard: Node3D, at: Vector3, random: RandomNumberGenerator) -> void:
	for i in 7:
		var point := at + Vector3(random.randf_range(-0.38, 0.38), 0.078, random.randf_range(-0.15, 0.15))
		Props.sphere(yard, point, Vector3(0.107, 0.071, 0.094), green)
		Props.sphere(yard, point + Vector3.UP * 0.062, Vector3(0.049, 0.029, 0.048), petal if i % 3 else cream)


func _lamp(yard: Node3D, at: Vector3) -> void:
	Props.cylinder(yard, at + Vector3.UP * 0.052, 0.102, 0.10, ground_timber, 12)
	Props.cylinder(yard, at + Vector3.UP * 0.375, 0.030, 0.72, ground_timber, 10)
	Props.box(yard, at + Vector3.UP * 0.735, Vector3(0.129, 0.146, 0.128), lantern)
	Props.cylinder(yard, at + Vector3.UP * 0.841, 0.106, 0.080, warm_brass, 4)
	Props.sphere(yard, at + Vector3.UP * 0.90, Vector3.ONE * 0.032, warm_brass)


func _fence(yard: Node3D, start: Vector3, end: Vector3, count: int) -> void:
	for i in count:
		var at := start.lerp(end, float(i) / (count - 1))
		Props.box(yard, at + Vector3.UP * 0.175, Vector3(0.08, 0.35, 0.083), rim)
		Props.sphere(yard, at + Vector3.UP * 0.35, Vector3.ONE * 0.054, cream)
	for y in [0.12, 0.255]:
		_beam(yard, start + Vector3.UP * y, end + Vector3.UP * y, 0.046, rim)


func _crossing(yard: Node3D) -> void:
	var path: Transform3D = yard.paths.sample("J", "G", yard.paths.length("J", "G") * 0.50)
	var warning := Props.finish(Color("#be493a"))
	var path_dust := Props.finish(Color("#bc9869"))
	var deck := Props.finish(Color("#ab8359"))
	for plank in range(-2, 3):
		var board := Props.box(yard, path.origin + path.basis.z * (plank * 0.072) - Vector3.UP * 0.026,
			Vector3(0.91, 0.022, 0.066), deck)
		board.basis = path.basis
	for side in [-1, 1]:
		var path_section := Props.box(yard, path.origin + path.basis.x * (side * 0.74) - Vector3.UP * 0.122,
			Vector3(0.76, 0.028, 0.36), path_dust)
		path_section.basis = path.basis
		var gate := Node3D.new()
		yard.add_child(gate)
		gate.transform = path
		gate.position += path.basis.x * (side * 0.62) + Vector3.UP * 0.18
		Props.cylinder(yard, gate.position - Vector3.UP * 0.15, 0.054, 0.36, ground_timber, 10)
		if side == -1:
			gate.rotate_object_local(Vector3.UP, PI)
		for stripe in 9:
			Props.box(gate, Vector3(-0.067 * (stripe + 0.5), 0, 0),
				Vector3(0.068, 0.064, 0.050), warning if stripe % 2 == 0 else cream)
		crossing_gates.append(gate)
	set_gate(true)


func set_gate(closed: bool) -> void:
	for gate: Node3D in crossing_gates:
		gate.rotation.z = 0.0 if closed else -1.17


func _beam(yard: Node3D, start: Vector3, end: Vector3, width: float, material: Material) -> void:
	var beam := Props.box(yard, (start + end) / 2, Vector3(width, width, start.distance_to(end)), material)
	var direction := end - start
	beam.basis = Basis.looking_at(direction, Vector3.RIGHT if absf(direction.normalized().y) > 0.9 else Vector3.UP)


func _instance_static_props(yard: Node3D, first: int) -> void:
	var batches: Dictionary = {}
	for index in range(first, yard.get_child_count()):
		var piece := yard.get_child(index) as MeshInstance3D
		if piece == null:
			continue
		var source := piece.mesh
		var transform := piece.transform
		var key := "%s/%d" % [source.get_class(), piece.material_override.get_instance_id()]
		var unit: PrimitiveMesh
		if source is BoxMesh:
			unit = BoxMesh.new()
			transform = transform.scaled_local(source.size)
		elif source is SphereMesh:
			unit = source
		elif source is CylinderMesh:
			key += "/" + str(source.radial_segments)
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 1.0
			cylinder.bottom_radius = 1.0
			cylinder.height = 1.0
			cylinder.rings = 0
			cylinder.radial_segments = source.radial_segments
			unit = cylinder
			transform = transform.scaled_local(Vector3(source.top_radius, source.height, source.top_radius))
		else:
			continue
		var batch: Dictionary = batches.get_or_add(key, {"mesh": unit, "material": piece.material_override,
			"transforms": []})
		batch["transforms"].append(transform)
		piece.queue_free()
	for batch: Dictionary in batches.values():
		var instance := MultiMeshInstance3D.new()
		var instances := MultiMesh.new()
		var transforms: Array = batch["transforms"]
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = batch["mesh"]
		instances.instance_count = transforms.size()
		for index in transforms.size():
			instances.set_instance_transform(index, transforms[index])
		instance.multimesh = instances
		instance.material_override = batch["material"]
		yard.add_child(instance)
