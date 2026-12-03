extends RefCounted

const Paths := preload("res://shell/yard3d/rail_paths.gd")
const ENGINE := preload("res://art/railway_3d/locomotive_parade.glb")
const PASSENGER := preload("res://art/railway_3d/carriage_passenger.glb")
const FESTIVAL_CAR := preload("res://art/railway_3d/carriage_festival.glb")
const PART_SOCKETS := ["Chimney", "Headlamp", "Roof", "Front", "Whistle", "Trim"]
# Starter, Touring, Festival, Royal. Each bit selects the second mesh in a named socket.
const PART_PRESETS := [0b001000, 0b000011, 0b101110, 0b011101]
const CATALOG_PRESETS := [2, 1, 3, 1, 2, 1, 3, 1, 3, 0, 2, 3, 2, 3, 2, 3]
const STREAMLINER := preload("res://art/railway_3d/locomotive_streamliner.glb")
const INDUSTRIAL := preload("res://art/railway_3d/locomotive_industrial.glb")
const MODEL_PATH := "res://art/railway_3d/locomotive_%s.glb"
const SERVICE_MODELS := ["maintenance", "rescue", "snowplow", "midnight", "runaway"]
const WAGON := preload("res://art/railway_3d/coach.glb")
const Cosmetics := preload("res://shell/yard3d/cosmetic_models.gd")
const MAIL_VAN := preload("res://art/railway_3d/mail_van.glb")
const FREIGHT_WAGON := preload("res://art/railway_3d/freight_wagon.glb")
const WORK_WAGON := preload("res://art/railway_3d/work_wagon.glb")
const SNOW_PLOW := preload("res://art/railway_3d/snow_plow.glb")
const RESCUE_BADGE := preload("res://art/railway_3d/rescue_badge.glb")
const MIDNIGHT_DISC := preload("res://art/railway_3d/midnight_disc.glb")
const WHEEL_RADIUS := 0.145
const CRANK_RADIUS := 0.044
const LIVERIES := {
	"mail": Color("#bf5550"), "passenger": Color("#3b8790"), "bakery": Color("#d58755"),
	"freight": Color("#66774a"), "express": Color("#456775"), "maintenance": Color("#b18040"),
	"rescue": Color("#c26749"), "festival": Color("#9575a9"), "snowplow": Color("#81aaba"),
	"midnight": Color("#565088"), "runaway": Color("#a24f40"),
}

var engine: Node3D
var wagon: Node3D
var wheels: Array[Node3D] = []
var rods: Array[Node3D] = []
var history: Array[PackedStringArray] = []
var current_engine := Transform3D.IDENTITY
var current_wagon := Transform3D.IDENTITY
var previous_engine := Transform3D.IDENTITY
var previous_wagon := Transform3D.IDENTITY
var wheel_distance := 0.0
var previous_distance := 0.0
var vapor: Array[MeshInstance3D] = []
var exhaust: Node3D
var headlight: StandardMaterial3D
var coupler: MeshInstance3D
var _engine_shadow: MeshInstance3D
var _wagon_shadow: MeshInstance3D
static var _coupler_mesh: BoxMesh
static var _coupler_mat: StandardMaterial3D
static var _blob_mesh: CylinderMesh
static var _blob_mat: StandardMaterial3D


func _init(yard: Node3D, train: RailTrain, equipped: Dictionary) -> void:
	engine = engine_for(train.kind, equipped).instantiate()
	wagon = wagon_for(train.kind).instantiate()
	for vehicle in [engine, wagon]:
		yard.add_child(vehicle)
		for child: Node in vehicle.get_children():
			if child.name.begins_with("Wheel_"):
				wheels.append(child)
			elif child.name.begins_with("Rod"):
				rods.append(child)
	_init_shared_extras()
	coupler = MeshInstance3D.new()
	coupler.mesh = _coupler_mesh
	coupler.material_override = _coupler_mat
	coupler.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yard.add_child(coupler)
	if OS.has_feature("web"):
		_engine_shadow = _make_blob_shadow(yard, Vector3(0.42, 0.01, 0.72))
		_wagon_shadow = _make_blob_shadow(yard, Vector3(0.38, 0.01, 0.62))
	match train.kind:
		"snowplow":
			engine.add_child(SNOW_PLOW.instantiate())
		"rescue":
			wagon.add_child(RESCUE_BADGE.instantiate())
		"midnight":
			engine.add_child(MIDNIGHT_DISC.instantiate())
	Cosmetics.enable_vertex_palette(engine)
	Cosmetics.enable_vertex_palette(wagon)
	fit_parts(engine, train.kind, equipped)
	headlight = lamp_for(engine)
	exhaust = engine.find_child("Exhaust", true, false) as Node3D
	if exhaust != null:
		vapor = steam(yard, RailCatalog.item(equipped.get("4", "")))
	activate(train, equipped)


static func engine_for(kind: String, equipped := {}) -> PackedScene:
	if kind in ["mail", "passenger", "bakery", "festival"] or equipped.has("0"):
		return ENGINE
	if kind in SERVICE_MODELS:
		return load(MODEL_PATH % ("service_" + kind)) as PackedScene
	match kind:
		"express":
			return STREAMLINER
		"freight":
			return INDUSTRIAL
		_:
			return ENGINE


static func wagon_for(kind: String) -> PackedScene:
	match kind:
		"mail", "rescue":
			return MAIL_VAN
		"passenger":
			return PASSENGER
		"bakery", "festival":
			return FESTIVAL_CAR
		"freight", "runaway":
			return FREIGHT_WAGON
		"maintenance", "snowplow":
			return WORK_WAGON
		_:
			return WAGON


static func _init_shared_extras() -> void:
	if _coupler_mesh == null:
		_coupler_mesh = BoxMesh.new()
		_coupler_mesh.size = Vector3(0.08, 0.06, 1.0)
	if _coupler_mat == null:
		_coupler_mat = Cosmetics.finish(Color("#2d2c28"), 0.45)
	if _blob_mesh == null:
		_blob_mesh = CylinderMesh.new()
		_blob_mesh.top_radius = 1.0
		_blob_mesh.bottom_radius = 1.0
		_blob_mesh.height = 0.02
		_blob_mesh.radial_segments = 14
		_blob_mesh.rings = 0
	if _blob_mat == null:
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.albedo_color = Color(0.05, 0.08, 0.09, 0.34)


static func _make_blob_shadow(yard: Node3D, extents: Vector3) -> MeshInstance3D:
	var blob := MeshInstance3D.new()
	blob.mesh = _blob_mesh
	blob.material_override = _blob_mat
	blob.scale = extents
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yard.add_child(blob)
	return blob


func activate(train: RailTrain, equipped: Dictionary) -> void:
	history.clear()
	engine.show()
	wagon.show()
	if coupler != null:
		coupler.show()
	if _engine_shadow != null:
		_engine_shadow.show()
	if _wagon_shadow != null:
		_wagon_shadow.show()
	paint(engine, wagon, train.kind, equipped)


static func appearance_preset(kind: String, equipped: Dictionary) -> int:
	var item := RailCatalog.item(equipped.get("0", ""))
	if not item.is_empty():
		return CATALOG_PRESETS[item["mark"]]
	match kind:
		"passenger": return 0
		"bakery": return 1
		"festival": return 2
		_: return 0


static func part_mask(kind: String, equipped: Dictionary) -> int:
	var id: String = equipped.get("0", "")
	var override: Dictionary = equipped.get("part_overrides", {})
	var fallback: int = PART_PRESETS[appearance_preset(kind, equipped)]
	# Starter options apply to the standard engine, leaving role-specific presets intact.
	if id.is_empty() and kind in ["bakery", "festival"]:
		return fallback
	return override.get(id, fallback)


static func fit_parts(locomotive: Node3D, kind: String, equipped: Dictionary) -> void:
	var preset := part_mask(kind, equipped)
	for slot in PART_SOCKETS.size():
		var socket_name: String = PART_SOCKETS[slot]
		var mount := locomotive.get_node_or_null("Socket_" + socket_name)
		if mount == null:
			continue
		var selected := (preset >> slot) & 1
		for index in 2:
			var mesh := mount.get_node_or_null(socket_name + str(index)) as Node3D
			if mesh != null:
				mesh.visible = index == selected


static func paint(locomotive: Node3D, carriage: Node3D, kind: String, equipped: Dictionary) -> void:
	var tint: Color = LIVERIES.get(kind, LIVERIES["passenger"])
	if kind == "passenger":
		tint = Color("#af4539")
	Cosmetics.paint_vehicle(locomotive, RailCatalog.item(equipped.get("0", "")).get("color", tint))
	Cosmetics.paint_vehicle(carriage, RailCatalog.item(equipped.get("1", "")).get("color", tint.lightened(0.10)))


static func lamp_for(locomotive: Node3D) -> StandardMaterial3D:
	for part: MeshInstance3D in locomotive.find_children("*", "MeshInstance3D", true, false):
		if not part.visible:
			continue
		for surface in part.mesh.get_surface_count():
			var finish := part.mesh.surface_get_material(surface)
			if finish != null and finish.resource_name == "Headlight lens":
				var lamp := finish.duplicate() as StandardMaterial3D
				lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				part.set_surface_override_material(surface, lamp)
				return lamp
	return null


static func steam(parent: Node3D, item: Dictionary) -> Array[MeshInstance3D]:
	var clouds: Array[MeshInstance3D] = []
	var tint: Color = item.get("color", Color("#eef0e4"))
	var mark: int = item.get("mark", -1)
	var mesh: Mesh
	if mark in [1, 3, 6, 7]:
		mesh = PrismMesh.new()
	elif mark == 5:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.53
		ring.outer_radius = 1.0
		ring.rings = 12
		ring.ring_segments = 6
		mesh = ring
	else:
		var cloud := SphereMesh.new()
		cloud.radius = 1.0
		cloud.height = 1.65
		cloud.radial_segments = 10
		cloud.rings = 6
		mesh = cloud
	for index in 5:
		var paint := Cosmetics.finish(tint.lerp(Color.WHITE, 0.35))
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(paint.albedo_color.r, paint.albedo_color.g, paint.albedo_color.b, 0.42)
		var puff := Cosmetics.part(parent, mesh, Vector3.ZERO, paint)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clouds.append(puff)
	return clouds


static func animate_steam(clouds: Array[MeshInstance3D], start: Vector3, drift: Vector3,
		seconds: float, animated: bool) -> void:
	var count := maxf(1.0, float(clouds.size()))
	for index in clouds.size():
		var puff := clouds[index]
		puff.visible = animated
		if not animated:
			continue
		var phase := fposmod(seconds * 1.45 + float(index) / count, 1.0)
		var sway := Vector3(sin(seconds * 2.1 + index) * 0.05 * phase, 0.0, cos(seconds * 1.7 + index) * 0.04 * phase)
		puff.position = start + Vector3.UP * (0.04 + phase * 0.72) + drift * (phase * 1.15) + sway
		puff.rotation.y = phase * 1.4 + float(index) * 0.6
		var billow := (0.052 + phase * 0.082) * (1.0 - smoothstep(0.68, 1.0, phase))
		puff.scale = Vector3(billow * 1.15, billow * 0.88, billow * 1.15)
		var mat := puff.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf((1.0 - smoothstep(0.45, 1.0, phase)) * smoothstep(0.0, 0.14, phase) * 0.46, 0.0, 0.46)


func track(train: RailTrain, paths: Paths, graph: RailwayGraph, initial: bool) -> void:
	if headlight != null:
		var tint := Color("#ffe9aa") if train.waiting == &"" else Color("#b09b61")
		if headlight.albedo_color != tint:
			headlight.albedo_color = tint
	if train.previous_node != "":
		var travelled := PackedStringArray([train.previous_node, train.node])
		if history.is_empty() or history.back() != travelled:
			history.append(travelled)
			if history.size() > 8:
				history.pop_front()
	previous_engine = current_engine
	previous_wagon = current_wagon
	previous_distance = wheel_distance
	current_engine = _sample(train, paths, graph, 0.0)
	current_wagon = _sample(train, paths, graph, RailTrain.WAGON_GAP * Paths.SCALE)
	wheel_distance = train.rolled_distance * Paths.SCALE
	if initial:
		previous_engine = current_engine
		previous_wagon = current_wagon
		previous_distance = wheel_distance


func _sample(train: RailTrain, paths: Paths, graph: RailwayGraph, gap: float) -> Transform3D:
	if train.next != "":
		var progress := paths.length(train.node, train.next) * train.fraction
		if gap <= progress:
			return paths.sample(train.node, train.next, progress - gap)
		gap -= progress
	for index in range(history.size() - 1, -1, -1):
		var edge := history[index]
		var span := paths.length(edge[0], edge[1])
		if gap <= span or index == 0:
			return paths.sample(edge[0], edge[1], span - gap)
		gap -= span
	var exits := graph.links[train.node]
	if not exits.is_empty():
		return paths.sample(train.node, exits[0] if train.next.is_empty() else train.next, -gap)
	return Transform3D(Basis.IDENTITY, paths.nodes[train.node])


func render(alpha: float, motion: bool, seconds: float) -> void:
	engine.transform = previous_engine.interpolate_with(current_engine, alpha)
	wagon.transform = previous_wagon.interpolate_with(current_wagon, alpha)
	if coupler != null:
		var a := engine.position + Vector3.UP * 0.14
		var b := wagon.position + Vector3.UP * 0.14
		var span := a.distance_to(b)
		if span > 0.05:
			coupler.visible = true
			coupler.position = (a + b) * 0.5
			coupler.look_at(b, Vector3.UP)
			coupler.scale = Vector3(1.0, 1.0, maxf(0.18, span * 0.42))
		else:
			coupler.visible = false
	if _engine_shadow != null:
		_engine_shadow.position = Vector3(engine.position.x, 0.025, engine.position.z)
		_engine_shadow.rotation.y = engine.rotation.y
	if _wagon_shadow != null:
		_wagon_shadow.position = Vector3(wagon.position.x, 0.025, wagon.position.z)
		_wagon_shadow.rotation.y = wagon.rotation.y
	if motion:
		var travelled := lerpf(previous_distance, wheel_distance, alpha)
		var angle := travelled / WHEEL_RADIUS
		for wheel in wheels:
			wheel.rotation.x = fposmod(angle, TAU)
		for rod in rods:
			rod.position.y = WHEEL_RADIUS + cos(angle) * CRANK_RADIUS
			rod.position.z = sin(angle) * CRANK_RADIUS
		engine.rotate_object_local(Vector3.BACK, sin(travelled * 6.4) * 0.012)
	if exhaust != null:
		animate_steam(vapor, exhaust.global_position, -engine.basis.z * 0.21, seconds, motion)


func retire() -> void:
	engine.hide()
	wagon.hide()
	if coupler != null:
		coupler.hide()
	if _engine_shadow != null:
		_engine_shadow.hide()
	if _wagon_shadow != null:
		_wagon_shadow.hide()
	for puff: MeshInstance3D in vapor:
		puff.hide()
