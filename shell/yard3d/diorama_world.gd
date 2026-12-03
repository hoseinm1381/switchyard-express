extends Node3D

const Paths := preload("res://shell/yard3d/rail_paths.gd")
const Consist := preload("res://shell/yard3d/rail_consist.gd")
const Cosmetics := preload("res://shell/yard3d/cosmetic_models.gd")
const TABLE_WOOD := preload("res://shell/yard3d/table_wood.gdshader")
const DuckActivity := preload("res://shell/duck_activity.gd")
const DuckVillage := preload("res://shell/yard3d/duck_village.gd")
const ShiftScenery := preload("res://shell/yard3d/shift_feature_scenery.gd")
const YardStory := preload("res://shell/yard3d/yard_story.gd")
const REGIONAL_PROPS := [
	preload("res://art/railway_3d/regional_cottage.glb"),
	preload("res://art/railway_3d/regional_wetland.glb"),
	preload("res://art/railway_3d/regional_snowbank.glb"),
	preload("res://art/railway_3d/regional_market.glb"),
	preload("res://art/railway_3d/regional_storm.glb"),
	preload("res://art/railway_3d/regional_ruin.glb"),
]
const REGIONAL_ACCENTS := [
	preload("res://art/railway_3d/regional_garden.glb"),
	preload("res://art/railway_3d/regional_halt.glb"),
	preload("res://art/railway_3d/regional_ridge.glb"),
	preload("res://art/railway_3d/regional_works.glb"),
	preload("res://art/railway_3d/regional_pump.glb"),
	preload("res://art/railway_3d/regional_lantern_gate.glb"),
]
const DEPOTS := [
	preload("res://art/railway_3d/depot_whistlewood.glb"), preload("res://art/railway_3d/depot_fogbrook.glb"),
	preload("res://art/railway_3d/depot_frostpeak.glb"), preload("res://art/railway_3d/depot_brassbell.glb"),
	preload("res://art/railway_3d/depot_stormwatch.glb"), preload("res://art/railway_3d/depot_heartline.glb"),
]
const WORKSHOP := preload("res://art/railway_3d/workshop.glb")
const CLOCK_TOWER := preload("res://art/railway_3d/clock_tower.glb")
const DUCK := preload("res://art/railway_3d/regional_duck.glb")
const GRASS := ["#7f9c58", "#506c56", "#c7dbdb", "#888b72", "#5c786f", "#738457"]
const GROUND_ACCENT := ["#b4af65", "#74887b", "#799cb8", "#7a7b76", "#769194", "#a99969"]
const LEAVES := ["#637c39", "#315349", "#456963", "#52654a", "#415d4b", "#4f693f"]
const TINT := ["#ffd28c", "#bfdfd0", "#ecf3ff", "#ffe0a5", "#cedce8", "#ffd4b2"]
const TILE_MIN := Vector2(-10.4, -5.9)
const TILE_MAX := Vector2(10.4, 5.9)
const RELIEF := [0.32, 0.45, 0.64, 0.12, 0.25, 0.54]

var model: RailDispatch
var paths: Paths
var camera: Camera3D
var switches: Dictionary[String, Node3D] = {}
var signals: Dictionary[String, MeshInstance3D] = {}
var semaphore_arms: Dictionary[String, Node3D] = {}
var signal_anchors: Dictionary[String, Vector3] = {}
var hazard_markers: Dictionary[String, MeshInstance3D] = {}
var flooded_blocks: Dictionary[String, MeshInstance3D] = {}
var lift_bridges: Dictionary[String, Node3D] = {}
var consists: Dictionary[RailTrain, Consist] = {}
var last_arrival: Consist
var finale_station := ""
var spare_consists: Dictionary[String, Array] = {}
var stations: Dictionary[String, Node3D] = {}
var delivery_display: Node3D
var delivered_at := -1.0
var regional_props: Array[MultiMeshInstance3D] = []
var story: YardStory
var shift_scenery: ShiftScenery
var equipped: Dictionary
var contrast: bool
var region: int
var observed_tick := -1
var last_exits: Dictionary[String, String] = {}
var green: StandardMaterial3D
var red: StandardMaterial3D
var amber: StandardMaterial3D
var metal: StandardMaterial3D
var planks: StandardMaterial3D
var ballast: StandardMaterial3D
var marker_mesh := BoxMesh.new()
var terrain_noise := FastNoiseLite.new()
var has_river := false
var village: DuckVillage
var parked_consist: Consist
var creek_ducks: MultiMeshInstance3D
var duck_time := -1.0
var duck_activity: DuckActivity
var duck_center: Transform3D
var duck_ambient_age := -1.0
var duck_feet: MultiMeshInstance3D
var duck_motion := false


func build(dispatch: RailDispatch, appearance: Dictionary, high_contrast: bool, flock: DuckActivity) -> void:
	model = dispatch
	equipped = appearance
	contrast = high_contrast
	region = int(model.data["region"])
	paths = Paths.new(model.graph, model.turntables, PackedStringArray(["E/G", "E/H", "G/U"]),
		model.data.get("authored_turnouts", false))
	has_river = region in [0, 1, 4] or model.data.get("rain", false)
	terrain_noise.seed = int(model.data["id"]) * 71 + 9239
	terrain_noise.frequency = 0.26
	planks = finish(Color("#784d34"))
	ballast = finish(Color("#63554a"))
	metal = finish(Color("#fff2ce" if contrast else "#d6d2bc"), 0.15)
	metal.roughness = 0.52
	red = finish(Color("#ff6549"), 0.0, true)
	green = finish(Color("#a6ec94"), 0.0, true)
	amber = finish(Color("#ffcc79"), 0.0, true)
	if model.data.get("authored_turnouts", false):
		village = DuckVillage.new()
	_create_camera()
	_ground()
	_network()
	if has_river and region in [0, 1]:
		_creek_spans()
	duck_activity = flock
	if duck_activity != null and not duck_activity.track.is_empty():
		var ends := duck_activity.track.split("/")
		duck_center = paths.sample(ends[0], ends[1], paths.length(ends[0], ends[1]) * 0.5)
		_build_ducks()
	story = YardStory.new()
	add_child(story)
	_scenery()
	_build_delivery_display()
	if village != null and not model.pending.is_empty():
		var first: RailTrain = model.pending.front()
		parked_consist = Consist.new(self, first, equipped)
		parked_consist.track(first, paths, model.graph, true)
		parked_consist.render(1.0, false, 0.0)
	story.build(model, stations)
	if not model.endless:
		model.train_arrived.connect(_keep_final_arrival)
	sync_tick()


static func finish(color: Color, metallic := 0.0, luminous := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	material.metallic = metallic
	if luminous:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _create_camera() -> void:
	var night: bool = model.data.get("night", false)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("#1c303c" if night else "#213a35")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("#afcde6" if night else "#dce7ea")
	sky.environment.ambient_light_energy = 0.51
	if region == 1 and not contrast:
		sky.environment.fog_enabled = true
		sky.environment.fog_mode = Environment.FOG_MODE_DEPTH
		sky.environment.fog_light_color = Color("#b2d3cf")
		sky.environment.fog_density = 0.22
		sky.environment.fog_depth_begin = 23.0
		sky.environment.fog_depth_end = 34.0
		sky.environment.fog_sky_affect = 0.0
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#b0c5f0") if night else Color(TINT[region])
	sun.light_energy = 0.63 if night else 0.80
	sun.rotation_degrees = Vector3(-48, 32, 0)
	sun.shadow_enabled = not OS.has_feature("web")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 75.0
	add_child(camera)
	camera.position = Vector3(4.8, 20.0, 15.5)
	camera.look_at(Vector3(0, 0.15, 0))
	camera.make_current()


func fit(view_size: Vector2, zoom: float, pan := Vector2.ZERO, jolt := Vector2.ZERO) -> void:
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return
	var compact := smoothstep(1.7, 2.55, view_size.x / view_size.y)
	var base_pos := Vector3(lerpf(4.8, 3.3, compact), lerpf(20.0, 14.2, compact), 15.5)
	if village != null:
		base_pos = Vector3(2.9, lerpf(20.0, 13.7, compact), 16.4)
	camera.position = base_pos
	camera.look_at(Vector3(0, 0.15, 0))
	var right := camera.basis.x
	var up := camera.basis.y
	var extents := Vector2.ZERO
	for corner in [Vector3(TILE_MIN.x, -0.62, TILE_MIN.y), Vector3(TILE_MIN.x, 0.0, TILE_MAX.y),
			Vector3(TILE_MAX.x, 0.0, TILE_MIN.y), Vector3(TILE_MAX.x, -0.62, TILE_MAX.y)]:
		extents.x = maxf(extents.x, absf(right.dot(corner)))
		extents.y = maxf(extents.y, absf(up.dot(corner)))
	camera.size = 2.10 * maxf(extents.y, extents.x * view_size.y / view_size.x) / zoom
	var shift := right * (pan.x + jolt.x) + up * (pan.y + jolt.y)
	camera.position += shift
	camera.look_at(Vector3(0, 0.15, 0) + shift)


func _ground() -> void:
	var grain := ShaderMaterial.new()
	grain.shader = TABLE_WOOD
	var lacquer := finish(Color("#a66f46"))
	var bevel := finish(Color("#593b2d"))
	var upper := finish(Color(GRASS[region]).darkened(0.12))
	_plinth(10.59, 6.09, -0.645, -0.55, bevel)
	_plinth(10.53, 6.02, -0.55, -0.232, grain)
	_plinth(10.51, 6.00, -0.232, -0.204, lacquer)
	_plinth(10.49, 5.99, -0.204, -0.055, grain)
	_box(self, Vector3(0, -0.025, 0), Vector3(20.8, 0.05, 11.8), upper)
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color("#748747") if village != null else Color(GRASS[region])
	var accent := Color("#b2a752") if village != null else Color(GROUND_ACCENT[region])
	for x in range(20):
		for z in range(12):
			var a := Vector3(-10.4 + x * 1.04, 0.002, -5.9 + z * (11.8 / 12.0))
			var b := a + Vector3(1.04, 0, 0)
			var c := a + Vector3(1.04, 0, 11.8 / 12.0)
			var d := a + Vector3(0, 0, 11.8 / 12.0)
			for vertex in [a, b, d, b, c, d]:
				var noise := terrain_noise.get_noise_2d(vertex.x, vertex.z)
				var grain_shift := terrain_noise.get_noise_2d(vertex.z * 5.2, vertex.x * 5.2) * 0.11
				var blend := smoothstep(-0.55, 0.58, noise + grain_shift) * 0.82
				if region == 2:
					blend *= 0.64
				if region == 3:
					var street := maxf(smoothstep(2.6, 4.2, vertex.x), smoothstep(2.8, 4.0, absf(vertex.z)))
					blend = maxf(blend, street * 0.88)
				var tone := base.lerp(accent, blend)
				ground.set_color(tone.lerp(tone.srgb_to_linear(), 0.67))
				ground.add_vertex(vertex + Vector3.UP * _relief(vertex.x, vertex.z))
	ground.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.mesh = ground.commit()
	var paint := finish(Color.WHITE)
	paint.vertex_color_use_as_albedo = true
	terrain.material_override = paint
	add_child(terrain)
	if has_river:
		_river()


func _plinth(width: float, depth: float, bottom: float, top: float, material: Material) -> void:
	var cut := 0.22
	var perimeter := PackedVector2Array([
		Vector2(-width + cut, -depth), Vector2(width - cut, -depth),
		Vector2(width, -depth + cut), Vector2(width, depth - cut),
		Vector2(width - cut, depth), Vector2(-width + cut, depth),
		Vector2(-width, depth - cut), Vector2(-width, -depth + cut),
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in perimeter.size():
		var a := perimeter[index]
		var b := perimeter[(index + 1) % perimeter.size()]
		var lower_a := Vector3(a.x, bottom, a.y)
		var lower_b := Vector3(b.x, bottom, b.y)
		var upper_a := Vector3(a.x, top, a.y)
		var upper_b := Vector3(b.x, top, b.y)
		for vertex in [lower_a, lower_b, upper_a, lower_b, upper_b, upper_a,
				upper_a, upper_b, Vector3(0, top, 0)]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var moulding := MeshInstance3D.new()
	moulding.mesh = surface.commit()
	moulding.material_override = material
	add_child(moulding)


func _relief(x: float, z: float) -> float:
	var at := Vector3(x, Paths.RAIL_TOP, z)
	var clear := INF
	for block: String in paths.blocks:
		var ends := block.split("/")
		var foot := Geometry3D.get_closest_point_to_segment(at, paths.nodes[ends[0]], paths.nodes[ends[1]])
		clear = minf(clear, foot.distance_to(at))
	if has_river:
		clear = minf(clear, absf(x - _river_center(z)))
	var border := minf(TILE_MAX.x - absf(x), TILE_MAX.y - absf(z))
	var hills := smoothstep(1.35, 2.7, clear) * smoothstep(0.0, 1.7, border)
	var height := float(RELIEF[region])
	if region == 2:
		height += 0.65 * smoothstep(1.1, 4.9, -z)
	return hills * height * (terrain_noise.get_noise_2d(x, z) * 0.42 + 0.58)


func _river_center(z: float) -> float:
	if village != null:
		return -6.93 + sin((z + 2.0) * 0.41) * 0.55
	var middle := (0.8 if region in [1, 4, 5] else -5.75)
	return middle + cos(inverse_lerp(-5.89, 5.89, z) * TAU * 1.43) * 0.46


func _river() -> void:
	var bank := finish(Color("#557765"))
	var water := finish(Color("#487e82" if region in [4, 5] else "#458c92"), 0.14)
	var ripple := finish(Color("#80a9a5"), 0.04)
	var half_width := 0.43 if village != null else (0.50 if region in [0, 1] else 0.66)
	var outer := SurfaceTool.new()
	var inner := SurfaceTool.new()
	outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	inner.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := Vector3(_river_center(-5.89), 0, -5.89)
	for step in range(1, 22):
		var progress := step / 21.0
		var z := lerpf(-5.89, 5.89, progress)
		var at := Vector3(_river_center(z), 0, z)
		_water_face(outer, previous, at, half_width + 0.19, 0.010)
		_water_face(inner, previous, at, half_width, 0.018)
		if step % 3 == 0:
			_box(self, at + Vector3(0.12 - (step % 2) * 0.24, 0.024, -0.17), Vector3(0.30, 0.012, 0.025), ripple)
		previous = at
	for surface in [[outer, bank], [inner, water]]:
		surface[0].generate_normals()
		var mesh := MeshInstance3D.new()
		mesh.mesh = surface[0].commit()
		mesh.material_override = surface[1]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)


func _water_face(surface: SurfaceTool, start: Vector3, end: Vector3, half_width: float, level: float) -> void:
	var a := start + Vector3(-half_width, level, 0)
	var b := start + Vector3(half_width, level, 0)
	var c := end + Vector3(half_width, level, 0)
	var d := end + Vector3(-half_width, level, 0)
	for vertex in [a, b, d, b, c, d]:
		surface.add_vertex(vertex)


func _creek_spans() -> void:
	var spans: Array[Transform3D] = []
	for block: String in paths.blocks:
		if block in lift_bridges or model.graph.crossings[block].size() > 1:
			continue
		var ends := block.split("/")
		var length := paths.length(ends[0], ends[1])
		var steps := ceili(length / 0.12)
		var last := paths.nodes[ends[0]]
		for step in range(1, steps + 1):
			var distance := length * float(step) / steps
			var track := paths.sample(ends[0], ends[1], distance)
			var at := track.origin
			var bank_delta := at.x - _river_center(at.z)
			var last_delta := last.x - _river_center(last.z)
			last = at
			if bank_delta * last_delta > 0.0 or distance < (0.74 if village != null else 1.15) or length - distance < (0.74 if village != null else 1.15):
				continue
			var lateral := track.basis.x
			var width := clampf(1.36 / maxf(absf(track.basis.z.x), 0.48), 1.36, 2.10)
			var deck := Transform3D(track.basis, Vector3(at.x, 0.045, at.z))
			spans.append(deck.scaled_local(Vector3(1.10, 0.09, width)))
			for side in [-1.0, 1.0]:
				var parapet := deck
				parapet.origin += lateral * side * 0.505 + Vector3.UP * 0.11
				spans.append(parapet.scaled_local(Vector3(0.13, 0.22, width)))
				for edge in [-1.0, 1.0]:
					var cap := parapet
					cap.origin += track.basis.z * edge * (width * 0.5 - 0.10) + Vector3.UP * 0.035
					spans.append(cap.scaled_local(Vector3(0.19, 0.25, 0.20)))
			break
	_batch_box(spans, finish(Color("#a18b71" if region == 0 else "#785e4c")))


func _network() -> void:
	var beds: Array[Transform3D] = []
	var sleepers: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var stops: Array[Transform3D] = []
	var incoming: Dictionary[String, bool] = {}
	for block: String in paths.blocks:
		var ends := block.split("/")
		for to in ends:
			var other := ends[1] if to == ends[0] else ends[0]
			if to in model.graph.links[other]:
				incoming[to] = true
		var span := paths.length(ends[0], ends[1])
		var start := 0.025 * RailDispatch.TURN_LIP if ends[0] in model.turntables else 0.0
		var end := span - (0.025 * RailDispatch.TURN_LIP if ends[1] in model.turntables else 0.0)
		var line := paths.sample(ends[0], ends[1], (start + end) * 0.5)
		if block == "G/U" and model.data.get("setpiece") == &"opening_bridge" and model.graph.crossings[block].size() == 1:
			_collect_track(paths.sample(ends[0], ends[1], span * 0.18), span * 0.36, beds, sleepers, rails)
			_collect_track(paths.sample(ends[0], ends[1], span * 0.86), span * 0.28, beds, sleepers, rails)
			_lift_bridge(block, paths.sample(ends[0], ends[1], span * 0.36), span * 0.36)
		else:
			_collect_block(ends, start, end, beds, sleepers, rails)
		var hazard := _box(self, line.origin + Vector3.UP * 0.03, Vector3(0.045, 0.035, end - start), red)
		hazard.basis = line.basis
		hazard.visible = false
		hazard_markers[block] = hazard
		for rule: Dictionary in model.hazards.get(block, []):
			if rule.get("type") == "flood" and not flooded_blocks.has(block):
				var patch := _flood_patch(block)
				patch.visible = false
				flooded_blocks[block] = patch
	for node: String in paths.nodes:
		var exits := model.graph.links[node]
		if not incoming.has(node) and not exits.is_empty():
			_collect_track(paths.sample(node, exits[0], -0.70), 1.42, beds, sleepers, rails)
		if model.graph.stations.has(node) and exits.is_empty():
			var adjacent := _approach(node)
			var end := paths.sample(adjacent, node, paths.length(adjacent, node) + 0.25)
			var stop := end
			stop.origin.y += 0.15
			stops.append(stop.scaled_local(Vector3(0.64, 0.26, 0.10)))
			_collect_track(end, 0.50, beds, sleepers, rails)
	for world_point: Vector3 in paths.crossings:
		_box(self, world_point - Vector3.UP * 0.11, Vector3(0.76, 0.04, 0.76), ballast).rotation.y = PI / 4
	_batch_box(beds, ballast)
	_batch_box(sleepers, planks)
	_batch_box(rails, metal)
	_batch_box(stops, planks)
	_controls()
	_special_structures()


func _collect_block(ends: PackedStringArray, start: float, end: float, beds: Array[Transform3D],
		sleepers: Array[Transform3D], rails: Array[Transform3D]) -> void:
	var section_count := 1
	if paths.curved.has(RailwayGraph.block(ends[0], ends[1])):
		section_count = ceili((end - start) / 0.40)
	var previous := paths.sample(ends[0], ends[1], start).origin
	for index in range(1, section_count + 1):
		var next := paths.sample(ends[0], ends[1], lerpf(start, end, float(index) / section_count)).origin
		var center := Transform3D(Basis.looking_at(next - previous, Vector3.UP, true), (previous + next) * 0.5)
		_collect_track(center, previous.distance_to(next), beds, sleepers, rails)
		previous = next


func _lift_bridge(block: String, hinge: Transform3D, span: float) -> void:
	var root := Node3D.new()
	add_child(root)
	root.transform = hinge
	lift_bridges[block] = Node3D.new()
	var leaf := lift_bridges[block]
	root.add_child(leaf)
	_box(leaf, Vector3(0, -0.078, span * 0.5), Vector3(0.88, 0.10, span), planks)
	for side in [-1, 1]:
		_box(leaf, Vector3(side * Paths.GAUGE * 0.5, -0.014, span * 0.5), Vector3(0.043, 0.032, span + 0.026), metal)
		_box(leaf, Vector3(side * 0.45, 0.08, span * 0.5), Vector3(0.046, 0.25, span), planks)
	_box(root, Vector3(0, -0.10, -0.08), Vector3(1.04, 0.17, 0.23), ballast)
	_box(root, Vector3(0, -0.10, span + 0.08), Vector3(1.04, 0.17, 0.23), ballast)


func _special_structures() -> void:
	var cue: StringName = model.data.get("setpiece", &"")
	if cue == &"twin_tunnels":
		const BLOCK := "E/G"
		var span := paths.length("E", "G")
		var shale := finish(Color("#5c7383"))
		var ice := finish(Color("#c6d7d9"))
		for amount: float in [0.22, 0.72]:
			var shelter := Node3D.new()
			add_child(shelter)
			shelter.transform = paths.sample("E", "G", span * amount)
			shelter.name = "Tunnel_" + BLOCK.replace("/", "_")
			_tunnel(shelter, shale, ice)
	if cue in [&"viaduct", &"heartline_storm", &"storm_crossing"]:
		var block := "E/H" if cue == &"viaduct" else "G/U"
		if not paths.blocks.has(block) or model.graph.crossings[block].size() > 1:
			return
		var ends := block.split("/")
		var span := paths.length(ends[0], ends[1])
		var center := paths.sample(ends[0], ends[1], span * 0.5)
		var deck := Node3D.new()
		add_child(deck)
		deck.transform = center
		var guard := finish(Color("#77877f") if cue == &"viaduct" else Color("#917659"))
		for side in [-1, 1]:
			for upright in range(5):
				_box(deck, Vector3(side * 0.41, 0.08, span * (upright - 2) * 0.115),
					Vector3(0.095, 0.34, 0.094), guard)
			_box(deck, Vector3(side * 0.41, 0.24, 0), Vector3(0.093, 0.058, span * 0.48), guard)


func _tunnel(parent: Node3D, rock: Material, snow: Material) -> void:
	var arch := SurfaceTool.new()
	arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in 9:
		var first := PI * segment / 9.0
		var second := PI * (segment + 1) / 9.0
		var low := Vector2.from_angle(first)
		var high := Vector2.from_angle(second)
		var a := Vector3(low.x * 0.54, 0.46 + low.y * 0.54, -0.65)
		var b := Vector3(high.x * 0.54, 0.46 + high.y * 0.54, -0.65)
		var c := Vector3(high.x * 0.78, 0.46 + high.y * 0.78, -0.65)
		var d := Vector3(low.x * 0.78, 0.46 + low.y * 0.78, -0.65)
		var depth := Vector3(0, 0, 1.3)
		for vertex in [a, b, c, a, c, d, a + depth, c + depth, b + depth, a + depth, d + depth, c + depth,
			d, c, c + depth, d, c + depth, d + depth, a, b + depth, b, a, a + depth, b + depth]:
			arch.add_vertex(vertex)
	arch.generate_normals()
	var shell := MeshInstance3D.new()
	shell.mesh = arch.commit()
	shell.material_override = rock
	parent.add_child(shell)
	for side in [-1, 1]:
		_box(parent, Vector3(side * 0.65, 0.19, 0), Vector3(0.24, 0.55, 1.3), rock)
		_box(parent, Vector3(side * 0.73, -0.08, 0), Vector3(0.38, 0.12, 1.48), snow)
	_box(parent, Vector3(0, 1.21, 0), Vector3(0.54, 0.10, 1.24), snow)


func _collect_track(line: Transform3D, span: float, beds: Array[Transform3D],
		sleepers: Array[Transform3D], rails: Array[Transform3D]) -> void:
	var along := line.basis.z
	var across := line.basis.x
	var at := line.origin
	beds.append(Transform3D(line.basis, at - Vector3.UP * 0.11).scaled_local(Vector3(0.80, 0.065, span + 0.14)))
	for side: float in [-1.0, 1.0]:
		var side_at := at + across * (Paths.GAUGE * 0.5 * side) - Vector3.UP * 0.016
		rails.append(Transform3D(line.basis, side_at).scaled_local(Vector3(0.043, 0.032, span + 0.05)))
	var count := maxi(1, floori(span / 0.24))
	for slot in count:
		var tie := at + along * (span * ((slot + 0.5) / count - 0.5)) - Vector3.UP * 0.066
		sleepers.append(Transform3D(line.basis, tie).scaled_local(Vector3(0.65, 0.053, 0.106)))


func _controls() -> void:
	var bronze := finish(Color("#ab7450"), 0.22)
	var enamel := finish(Color("#a74433"))
	var cream := finish(Color("#f2d59d"))
	var signal_skin := RailCatalog.item(equipped.get("2", ""))
	for node: String in model.switches:
		var at := paths.nodes[node]
		var pivot := Node3D.new()
		pivot.position = at
		add_child(pivot)
		switches[node] = pivot
		if node in model.turntables:
			_cylinder(self, at - Vector3.UP * 0.09, 1.07, 0.17, bronze, 32)
			_cylinder(self, at - Vector3.UP * 0.087, 0.99, 0.069, planks, 32)
			_box(pivot, Vector3(0, -0.062, 0), Vector3(0.71, 0.065, 1.99), planks)
			for tie in 9:
				_box(pivot, Vector3(0, -0.040, (tie - 4) * 0.21), Vector3(0.68, 0.03, 0.10), bronze)
			for side in [-1, 1]:
				_box(pivot, Vector3(side * 0.21, -0.016, 0), Vector3(0.05, 0.032, 2.02), metal)
				_box(pivot, Vector3(side * 0.35, 0.065, 0), Vector3(0.04, 0.15, 1.9), bronze)
		else:
			_box(pivot, Vector3(0, 0.006, 0.31), Vector3(0.115, 0.035, 0.73), amber)
			_cylinder(self, at - Vector3.UP * 0.022, 0.22, 0.11, bronze, 12)
	for node: String in model.signals:
		var direction := (paths.nodes[model.active_exit(node)] - paths.nodes[node]).normalized()
		var at := paths.nodes[node] + Vector3.UP.cross(direction) * 0.56
		var post := Node3D.new()
		post.name = "Signal_" + node
		post.position = Vector3(at.x, 0.0, at.z)
		add_child(post)
		var lamp := Cosmetics.signal_post(post, signal_skin, amber)
		signals[node] = lamp
		signal_anchors[node] = lamp.global_position
		var arm := Node3D.new()
		arm.position = lamp.position - Vector3.UP * 0.15
		arm.rotation.z = 0.75 if model.signals[node] else 0.0
		post.add_child(arm)
		_box(arm, Vector3(0.25, 0, 0), Vector3(0.50, 0.13, 0.064), enamel)
		_box(arm, Vector3(0.38, 0, 0.04), Vector3(0.075, 0.13, 0.022), cream)
		semaphore_arms[node] = arm


func _approach(node: String) -> String:
	for other: String in model.graph.links:
		if node in model.graph.links[other]:
			return other
	var exits := model.graph.links[node]
	return exits[0] if not exits.is_empty() else node


func _scenery() -> void:
	var occupied: Array[Vector3] = []
	if creek_ducks != null:
		for side in [-1, 1]:
			for distance in [0.85, 1.80]:
				var bank: Vector3 = duck_center.origin + duck_center.basis.x * (side * float(distance))
				for lane in [-0.69, 0.69]:
					occupied.append(bank + duck_center.basis.z * float(lane))
	var decor := RailCatalog.item(equipped.get("3", ""))
	var hat := RailCatalog.item(equipped.get("5", ""))
	var conductor_placed := false
	var regional_timber := finish(Color("#5e4838" if region != 2 else "#4a5561"))
	for node: String in model.graph.stations:
		var at := paths.nodes[node]
		var approach := paths.nodes[_approach(node)]
		var direction := (at - approach).normalized()
		var lateral := direction.cross(Vector3.UP)
		if lateral.z > 0.0:
			lateral = -lateral
		var central: bool = node == "L" and model.data.get("setpiece") == &"heartline_finale"
		var depot: Node3D
		if village != null:
			depot = village.station(self, node, at)
		else:
			depot = DEPOTS[0 if central else region].instantiate() as Node3D
			Cosmetics.enable_vertex_palette(depot)
			add_child(depot)
			depot.position = at + lateral * 1.02
			depot.position.y = 0.0
			depot.rotation.y = atan2(-lateral.x, -lateral.z)
			depot.scale = Vector3.ONE * 0.68
		stations[node] = depot
		occupied.append(depot.position)
		if OS.has_feature("web"):
			var blob := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 1.15
			disc.bottom_radius = 1.15
			disc.height = 0.02
			disc.radial_segments = 16
			disc.rings = 0
			blob.mesh = disc
			var shad := StandardMaterial3D.new()
			shad.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			shad.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			shad.albedo_color = Color(0.05, 0.08, 0.09, 0.28)
			blob.material_override = shad
			blob.position = Vector3(depot.position.x, depot.position.y + 0.015, depot.position.z)
			blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(blob)
		if village == null and not central:
			var lantern_at := depot.position + direction * 0.89 - lateral * 0.12
			_station_lantern(lantern_at, regional_timber)
			occupied.append(lantern_at)
		if not decor.is_empty():
			var ornament := Cosmetics.station_decoration(self, decor)
			ornament.position = depot.position + direction * -1.28 + lateral * 0.18
			ornament.rotation.y = depot.rotation.y
			occupied.append(ornament.position)
		if not hat.is_empty() and not conductor_placed:
			var conductor := Cosmetics.conductor(self, hat)
			conductor.position = depot.position + direction * 1.27 + lateral * 0.15
			conductor.rotation.y = 0.12
			occupied.append(conductor.position)
			conductor_placed = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 6387 + int(model.data["id"]) * 97
	if village != null:
		village.place(self, occupied)
	story.people.place(story, model, stations, paths, occupied)
	if not model.endless and model.data.has("shift_feature"):
		shift_scenery = ShiftScenery.new()
		shift_scenery.name = "LocalShiftScenery"
		add_child(shift_scenery)
		shift_scenery.build(model, stations, paths, occupied)
	_place_regional_props(occupied, rng)
	var foliage := CylinderMesh.new()
	foliage.top_radius = 0.05
	foliage.bottom_radius = 0.49
	foliage.height = 0.95
	foliage.radial_segments = 7
	foliage.rings = 0
	var greens: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var round_crowns: Array[Transform3D] = []
	var small_crowns: Array[Transform3D] = []
	var blossom: Array[Transform3D] = []
	var snow_caps: Array[Transform3D] = []
	var arrival_point: Vector3 = paths.nodes.get("L", Vector3.INF) if model.data.get("setpiece") == &"heartline_finale" else Vector3.INF
	for attempt in (115 if village != null else 170):
		var position := Vector3(rng.randf_range(-9.7, 9.7), 0.0, rng.randf_range(-5.45, 5.45))
		if position.distance_squared_to(arrival_point) < 4.9:
			continue
		if village != null and Vector2(position.x - DuckVillage.POND.x, position.z - DuckVillage.POND.z).length() < 2.3:
			continue
		if not _clear(position, occupied):
			continue
		if has_river and absf(position.x - _river_center(position.z)) < 0.92:
			continue
		occupied.append(position)
		position.y = _relief(position.x, position.z)
		var tree_scale := rng.randf_range(0.55, 1.18)
		if region == 3:
			tree_scale *= 0.75
		elif region == 1:
			tree_scale *= lerpf(0.76, 1.28, smoothstep(-0.6, 4.7, -position.z))
		var trunk := Transform3D(Basis.IDENTITY, position + Vector3.UP * 0.32 * tree_scale)
		trunks.append(trunk.scaled_local(Vector3(0.125, 0.63, 0.125) * tree_scale))
		if region in [0, 3, 4, 5] and rng.randf() > 0.24:
			var shape := Vector3(0.58, 0.66, 0.56) * tree_scale
			var turn := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var crown := Transform3D(turn, position + Vector3.UP * 0.94 * tree_scale).scaled_local(shape)
			var branch := Transform3D(turn, position + turn * Vector3(0.43, 0.88, 0.15) * tree_scale)
			branch = branch.scaled_local(shape * 0.65)
			if region == 0 and attempt % 4 == 0:
				blossom.append(crown)
				blossom.append(branch)
			else:
				round_crowns.append(crown)
				small_crowns.append(branch)
			continue
		for layer in 2:
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var factor := (1.0 - 0.17 * layer) * tree_scale
			var branch_at := position + Vector3.UP * (0.78 + layer * 0.3) * tree_scale
			greens.append(Transform3D(basis, branch_at).scaled_local(Vector3.ONE * factor))
			if region == 2:
				var cap := Transform3D(basis, branch_at + Vector3.UP * 0.27 * factor)
				snow_caps.append(cap.scaled_local(Vector3(0.66, 0.52, 0.66) * factor))
	_batch_box(trunks, planks)
	_batch(foliage, greens, finish(Color(LEAVES[region])))
	_batch(foliage, snow_caps, finish(Color("#dfeef4")))
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.0
	crown_mesh.height = 2.0
	crown_mesh.radial_segments = 7
	crown_mesh.rings = 4
	_batch(crown_mesh, round_crowns, finish(Color(LEAVES[region]).lightened(0.07)))
	_batch(crown_mesh, small_crowns, finish(Color(LEAVES[region]).lightened(0.16)))
	_batch(crown_mesh, blossom, finish(Color("#df9191")))
	if region == 1:
		_reed_beds(occupied)


func _station_lantern(at: Vector3, timber: Material) -> void:
	_cylinder(self, at + Vector3.UP * 0.055, 0.105, 0.11, timber, 8)
	_cylinder(self, at + Vector3.UP * 0.28, 0.026, 0.54, timber, 8)
	_box(self, at + Vector3.UP * 0.563, Vector3(0.10, 0.14, 0.10), amber)
	_cylinder(self, at + Vector3.UP * 0.657, 0.084, 0.071, timber, 4)


func _reed_beds(occupied: Array[Vector3]) -> void:
	var stalks: Array[Transform3D] = []
	var tops: Array[Transform3D] = []
	for step in 21:
		var z := -5.1 + step * 0.50
		var side := -1.0 if step % 3 == 0 else 1.0
		var foot := Vector3(_river_center(z) + side * 0.73, 0.0, z)
		if not _clear(foot, occupied, 0.56):
			continue
		for stem in 5:
			var angle := float(stem) * 2.39996 + step
			var at := foot + Vector3(cos(angle), 0.0, sin(angle)) * 0.12
			var height := 0.27 + (stem % 3) * 0.063
			var basis := Basis(Vector3(0, 0, 1), sin(angle) * 0.11)
			stalks.append(Transform3D(basis, at + Vector3.UP * height * 0.5).scaled_local(Vector3(0.025, height, 0.025)))
			tops.append(Transform3D(basis, at + Vector3.UP * height).scaled_local(Vector3(0.063, 0.105, 0.058)))
	_batch_box(stalks, finish(Color("#6e8856")))
	_batch_box(tops, finish(Color("#958260")))


func _city(occupied: Array[Vector3]) -> void:
	var sandstone := finish(Color("#bdb18c"))
	var granite := finish(Color("#646e68"))
	var brick := finish(Color("#9a654e"))
	var locations: Array[Vector3] = [
		Vector3(-3.9, 0, -4.5), Vector3(0.6, 0, -4.6), Vector3(3.0, 0, -4.7), Vector3(5.6, 0, -4.5),
		Vector3(7.8, 0, -4.5), Vector3(-5.5, 0, 1.68), Vector3(-2.4, 0, 4.20), Vector3(2.0, 0, 4.82),
		Vector3(4.1, 0, 4.70), Vector3(6.6, 0, 4.58), Vector3(-8.8, 0, -4.45), Vector3(-8.5, 0, 4.58),
	]
	var granite_parts: Array[Transform3D] = []
	var paving: Array[Transform3D] = []
	var lamp_glass: Array[Transform3D] = []
	var lamp_caps: Array[Transform3D] = []
	var lamp := CylinderMesh.new()
	lamp.radial_segments = 8
	lamp.rings = 0
	lamp.top_radius = 1.0
	lamp.bottom_radius = 1.0
	lamp.height = 1.0
	var buildings := 0
	for at: Vector3 in locations:
		if not _clear(at, occupied):
			continue
		at.y = _relief(at.x, at.z)
		var tower := buildings == 0
		occupied.append(at)
		granite_parts.append(Transform3D(Basis.from_scale(Vector3(1.88, 0.06, 1.42)), at + Vector3.UP * 0.015))
		paving.append(Transform3D(Basis.from_scale(Vector3(0.93, 0.07, 0.91)), at + Vector3.UP * 0.565))
		var building := (CLOCK_TOWER if tower else WORKSHOP).instantiate() as Node3D
		Cosmetics.enable_vertex_palette(building)
		building.position = at + Vector3.UP * 0.047
		building.rotation.y = PI * 0.5 if buildings % 3 == 2 else 0.0
		building.scale = Vector3.ONE * (0.95 if tower else 0.85)
		add_child(building)
		for step in 4:
			var step_at := at + Vector3(-0.67 + step * 0.38, 0.023, 0.90)
			paving.append(Transform3D(Basis.from_scale(Vector3(0.31, 0.043, 0.26)), step_at))
		for column in 2:
			var corner := at + Vector3(-0.86 + column * 1.72, 0, 0.82)
			granite_parts.append(Transform3D(Basis.from_scale(Vector3(0.088, 0.44, 0.088)), corner + Vector3.UP * 0.22))
			lamp_glass.append(Transform3D(Basis.from_scale(Vector3(0.097, 0.12, 0.097)), corner + Vector3.UP * 0.48))
			lamp_caps.append(Transform3D(Basis.from_scale(Vector3(0.12, 0.036, 0.12)), corner + Vector3.UP * 0.556))
		buildings += 1
		if buildings >= 6:
			break
	_batch_box(granite_parts, granite)
	_batch_box(paving, sandstone)
	_batch(lamp, lamp_glass, amber)
	_batch(lamp, lamp_caps, brick)


func _place_regional_props(occupied: Array[Vector3], rng: RandomNumberGenerator) -> void:
	var festival: bool = model.data.get("festival", false) or model.data.get("setpiece") == &"heartline_reunion"
	if region < 5 or festival:
		_place_prop_batch(REGIONAL_ACCENTS[region], occupied, rng, 3 if village == null else 2, region in [2, 3])
	_place_prop_batch(REGIONAL_PROPS[region], occupied, rng, 4 if region == 5 else 3)
	if region == 3:
		_city(occupied)
	elif village == null:
		_place_regional_landmarks(occupied, rng)


func _place_regional_landmarks(occupied: Array[Vector3], rng: RandomNumberGenerator) -> void:
	# Distinctive architectural & railway infrastructure vignettes across all 6 regions and Endless yards.
	var timber := finish(Color("#734f36"))
	var stone := finish(Color("#7c8480"))
	var slate := finish(Color("#475b66"))
	var brick := finish(Color("#9c5847"))
	var roof_warm := finish(Color("#b2523d"))
	var posts: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var lanterns: Array[Transform3D] = []
	var roofs: Array[Transform3D] = []
	var placed := 0
	for attempt in 90:
		var at := Vector3(rng.randf_range(-9.0, 9.0), 0.0, rng.randf_range(-4.8, 4.8))
		if not _clear(at, occupied, 1.42):
			continue
		if has_river and absf(at.x - _river_center(at.z)) < 1.35:
			continue
		occupied.append(at)
		at.y = _relief(at.x, at.z)
		var yaw := Basis(Vector3.UP, rng.randf_range(-0.45, 0.45))
		match region:
			0:
				# Whistlewood: stone garden walls, wooden fence runs, warm yard lanterns.
				stones.append(Transform3D(yaw.scaled(Vector3(1.15, 0.22, 0.26)), at + Vector3.UP * 0.11))
				posts.append(Transform3D(yaw.scaled(Vector3(0.08, 0.52, 0.08)), at + Vector3(0.55, 0.26, 0.0)))
				lanterns.append(Transform3D(Basis.from_scale(Vector3(0.11, 0.14, 0.11)), at + Vector3(0.55, 0.56, 0.0)))
			1:
				# Fogbrook: timber canal piers & tall fog-beacon lantern towers.
				posts.append(Transform3D(yaw.scaled(Vector3(0.85, 0.14, 0.48)), at + Vector3.UP * 0.07))
				posts.append(Transform3D(yaw.scaled(Vector3(0.14, 0.85, 0.14)), at + Vector3.UP * 0.42))
				lanterns.append(Transform3D(Basis.from_scale(Vector3(0.16, 0.20, 0.16)), at + Vector3.UP * 0.92))
			2:
				# Frostpeak: alpine stone windbreaks, timber snowshed frames, ridge relay masts.
				stones.append(Transform3D(yaw.scaled(Vector3(1.10, 0.42, 0.44)), at + Vector3.UP * 0.21))
				roofs.append(Transform3D(yaw.scaled(Vector3(1.18, 0.12, 0.56)), at + Vector3.UP * 0.46))
				posts.append(Transform3D(yaw.scaled(Vector3(0.09, 0.92, 0.09)), at + Vector3(0.36, 0.46, 0.0)))
				lanterns.append(Transform3D(Basis.from_scale(Vector3(0.12, 0.12, 0.12)), at + Vector3(0.36, 0.96, 0.0)))
			4:
				# Stormwatch: reinforced floodwall levees, sandbagged pump housings, storm beacon lamps.
				stones.append(Transform3D(yaw.scaled(Vector3(1.25, 0.36, 0.34)), at + Vector3.UP * 0.18))
				posts.append(Transform3D(yaw.scaled(Vector3(0.12, 0.72, 0.12)), at + Vector3(0.0, 0.36, 0.24)))
				lanterns.append(Transform3D(Basis.from_scale(Vector3(0.14, 0.16, 0.14)), at + Vector3(0.0, 0.78, 0.24)))
			5:
				# Heartline: arched heritage stone piers, warm concourse lanterns, festival banner posts.
				stones.append(Transform3D(yaw.scaled(Vector3(0.34, 0.62, 0.34)), at + Vector3(-0.42, 0.31, 0.0)))
				stones.append(Transform3D(yaw.scaled(Vector3(0.34, 0.62, 0.34)), at + Vector3(0.42, 0.31, 0.0)))
				roofs.append(Transform3D(yaw.scaled(Vector3(1.20, 0.14, 0.38)), at + Vector3.UP * 0.68))
				lanterns.append(Transform3D(Basis.from_scale(Vector3(0.14, 0.18, 0.14)), at + Vector3.UP * 0.54))
		placed += 1
		if placed >= 4:
			break
	_batch_box(posts, timber)
	_batch_box(stones, slate if region == 4 else stone)
	_batch_box(roofs, brick if region == 5 else roof_warm)
	_batch_box(lanterns, amber)


func _place_prop_batch(scene: PackedScene, occupied: Array[Vector3], rng: RandomNumberGenerator,
		count: int, rear_only := false) -> void:
	var placements: Array[Transform3D] = []
	for attempt in 160:
		var z_limit := 0.0 if rear_only and attempt < 95 else 4.9
		var at := Vector3(rng.randf_range(-9.25, 9.25), 0.0, rng.randf_range(-4.9, z_limit))
		if not _clear(at, occupied, 1.54):
			continue
		if has_river and absf(at.x - _river_center(at.z)) < 1.35:
			continue
		occupied.append(at)
		at.y = _relief(at.x, at.z)
		var yaw := rng.randf_range(-0.48, 0.48)
		var prop_size := rng.randf_range(0.80, 1.12)
		placements.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * prop_size), at))
		if placements.size() >= count:
			break
	var batch := _batch(_prop_mesh(scene), placements, null)
	if batch != null:
		batch.name = "RegionalScenery%d" % regional_props.size()
		regional_props.append(batch)


func _prop_mesh(scene: PackedScene) -> Mesh:
	var prototype := scene.instantiate() as Node3D
	Cosmetics.enable_vertex_palette(prototype)
	var parts := prototype.find_children("*", "MeshInstance3D", true, false)
	var mesh := (parts[0] as MeshInstance3D).mesh
	prototype.free()
	return mesh


func _build_ducks() -> void:
	var flock: Array[Transform3D] = []
	flock.resize(RailDispatch.DUCK_COUNT)
	creek_ducks = _batch(_prop_mesh(DUCK), flock, null)
	creek_ducks.name = "CrossingDucks"
	flock.resize(RailDispatch.DUCK_COUNT * 2)
	var foot := SphereMesh.new()
	foot.radial_segments = 8
	foot.rings = 4
	duck_feet = _batch(foot, flock, finish(Color("#eba23b")))
	duck_feet.name = "WaddlingFeet"
	present_ducks(false, 0.0, 0.0, true, Vector2.ZERO)


func present_ducks(motion: bool, ambient: float, preparation: float, preparing: bool, bank: Vector2) -> void:
	if creek_ducks == null:
		return
	var now := model.time
	if is_equal_approx(now, duck_time) and is_equal_approx(ambient, duck_ambient_age) and motion == duck_motion:
		return
	duck_time = now
	duck_motion = motion
	duck_ambient_age = ambient
	var crossing := model.closure(duck_activity.track) == &"ducks"
	if village != null:
		village.set_gate(crossing)
	var passage := model.duck_parade(duck_activity.track)
	var clock := now if crossing and not preparing else ambient
	for duck in RailDispatch.DUCK_COUNT:
		var pose := DuckActivity.pose(duck, passage, crossing, bank, ambient, preparation, preparing, motion)
		var distance := pose.x * Paths.SCALE
		var at := duck_center.origin + duck_center.basis.x * distance + duck_center.basis.z * (pose.y * Paths.SCALE)
		at.y = lerpf(0.017, Paths.RAIL_TOP - 0.012, 1.0 - smoothstep(0.42, 0.57, absf(distance)))
		var forward := duck_center.basis.x * cos(pose.z) + duck_center.basis.z * sin(pose.z)
		var heading := Basis.looking_at(forward, Vector3.UP, true)
		var size := 1.17 if duck == 0 else 0.81
		var phase := clock * TAU * 2.3 + duck * 1.4
		var gait := pose.w
		var waddle := heading.rotated(Vector3.UP, sin(phase) * 0.13 * gait)
		waddle = waddle.rotated(waddle.z, sin(phase) * 0.12 * gait)
		if motion and (preparing or not crossing):
			var peck := pow(maxf(0.0, cos(ambient * 1.7 + duck * 2.1)), 12.0)
			waddle = waddle.rotated(waddle.x, peck * 0.25 * (1.0 - gait))
		var body := at + Vector3.UP * (0.040 + absf(sin(phase)) * 0.034 * gait) * size
		creek_ducks.multimesh.set_instance_transform(duck,
			Transform3D(waddle.scaled(Vector3.ONE * size), body))
		for leg in 2:
			var stride := cos(phase + leg * PI) * gait
			var lift := maxf(0.0, sin(phase + leg * PI)) * gait
			var foot_at := at + heading * Vector3((leg - 0.5) * 0.15, 0.020 + lift * 0.045, stride * 0.082) * size
			var foot_basis := heading.scaled_local(Vector3(0.089, 0.036, 0.125) * size)
			duck_feet.multimesh.set_instance_transform(duck * 2 + leg, Transform3D(foot_basis, foot_at))


func _flood_patch(block: String) -> MeshInstance3D:
	var ends := block.split("/")
	var span := paths.length(ends[0], ends[1])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous_left := Vector3.ZERO
	var previous_right := Vector3.ZERO
	for segment in range(13):
		var ratio := float(segment) / 12.0
		var track := paths.sample(ends[0], ends[1], span * lerpf(0.13, 0.87, ratio))
		var center := Vector3(track.origin.x, 0.025, track.origin.z)
		var band := track.basis.x * sin(PI * ratio) * (0.70 + 0.14 * sin(ratio * 9.0))
		var left := center - band
		var right := center + band
		if segment > 0:
			for vertex in [previous_left, previous_right, left, previous_right, right, left]:
				surface.add_vertex(vertex)
		previous_left = left
		previous_right = right
	surface.generate_normals()
	var patch := MeshInstance3D.new()
	patch.name = "Floodwater"
	patch.mesh = surface.commit()
	patch.material_override = finish(Color("#54858f"), 0.11)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)
	return patch


func _clear(point: Vector3, occupied: Array[Vector3], clearance := 1.1) -> bool:
	var rail_point := Vector3(point.x, Paths.RAIL_TOP, point.z)
	for curve: Curve3D in paths.blocks.values():
		if curve.get_closest_point(rail_point).distance_to(rail_point) < clearance:
			return false
	for at: Vector3 in occupied:
		if at.distance_to(point) < maxf(1.0, clearance - 0.1):
			return false
	for at: Vector3 in paths.nodes.values():
		if at.distance_to(point) < 1.52:
			return false
	return true


func sync_tick() -> void:
	if observed_tick == model.ticks:
		return
	observed_tick = model.ticks
	if parked_consist != null and (not model.running.is_empty() or model.finished):
		parked_consist.retire()
		parked_consist.engine.queue_free()
		parked_consist.wagon.queue_free()
		for puff: MeshInstance3D in parked_consist.vapor:
			puff.queue_free()
		parked_consist = null
	for train: RailTrain in consists.keys():
		if train not in model.running:
			var retired := consists[train]
			retired.retire()
			var pool: Array = spare_consists.get_or_add(train.kind, [])
			pool.append(retired)
			consists.erase(train)
	for train: RailTrain in model.running:
		var initial := not consists.has(train)
		if initial:
			var pool: Array = spare_consists.get_or_add(train.kind, [])
			if pool.is_empty():
				consists[train] = Consist.new(self, train, equipped)
			else:
				var reused := pool.pop_back() as Consist
				reused.activate(train, equipped)
				consists[train] = reused
		consists[train].track(train, paths, model.graph, initial)
	for block: String in hazard_markers:
		var closure := model.closure(block)
		hazard_markers[block].visible = closure != &"" and not (village != null and closure == &"ducks")
		if flooded_blocks.has(block):
			flooded_blocks[block].visible = closure == &"flood"


func _keep_final_arrival(train: RailTrain, station: String, final_call: bool) -> void:
	if not final_call or model.deliveries != model.total:
		return
	finale_station = station
	last_arrival = consists.get(train)
	consists.erase(train)
	if last_arrival == null:
		last_arrival = Consist.new(self, train, equipped)
	last_arrival.track(train, paths, model.graph, true)
	last_arrival.render(1.0, false, model.time)
	if model.data.get("setpiece") == &"heartline_finale":
		story.open_forecourt(stations[station], station)


func _build_delivery_display() -> void:
	var delivery: Dictionary = model.data.get("delivery", {})
	if delivery.is_empty():
		return
	var depot := stations[delivery["stop"]]
	var display := Node3D.new()
	display.name = "LocalDelivery"
	depot.add_child(display)
	display.position = Vector3(0.87, 0.14, 0.87)
	display.rotation.y = -0.16
	delivery_display = display
	display.hide()
	var wood := finish(Color("#a76d42"))
	var brass := finish(Color("#c59546"), 0.17)
	var paper := finish(Color("#fae2aa"))
	var enamel := finish(Color("#8b483d"))
	var cloth := finish(Color("#40706b"))
	match String(delivery["prop"]):
		"festival":
			for x in [-0.35, 0.35]:
				_box(display, Vector3(x, 0.24, 0), Vector3(0.045, 0.48, 0.047), wood)
			_box(display, Vector3(0, 0.42, 0), Vector3(0.73, 0.025, 0.031), brass)
			for i in 4:
				var flag := _box(display, Vector3((i - 1.5) * 0.16, 0.345, 0), Vector3(0.11, 0.16, 0.028),
					[paper, enamel, cloth, brass][i])
				flag.rotation.z = (i - 1.5) * 0.1
		"visitors":
			for i in 3:
				var x := (i - 1) * 0.205
				var z := 0.080 * (i % 2)
				_cylinder(display, Vector3(x, 0.105, z), 0.067, 0.205, [enamel, cloth, brass][i], 8)
				Cosmetics.sphere(display, Vector3(x, 0.25, z), Vector3(0.058, 0.066, 0.058), paper)
		"lanterns":
			for x in [-0.19, 0.19]:
				_box(display, Vector3(x, 0.04, 0), Vector3(0.19, 0.08, 0.19), wood)
				_box(display, Vector3(x, 0.18, 0), Vector3(0.128, 0.20, 0.128), amber)
				_box(display, Vector3(x, 0.29, 0), Vector3(0.184, 0.048, 0.184), brass)
		"tools":
			_box(display, Vector3(0, 0.09, 0), Vector3(0.62, 0.18, 0.31), cloth)
			for x in [-0.18, 0.13]:
				var tool := _box(display, Vector3(x, 0.235, 0), Vector3(0.067, 0.26, 0.060), brass)
				tool.rotation.z = -0.34
		"produce":
			for x in [-0.18, 0.18]:
				_box(display, Vector3(x, 0.07, 0), Vector3(0.35, 0.14, 0.33), wood)
				for z in [-0.08, 0.08]:
					Cosmetics.sphere(display, Vector3(x + 0.02, 0.15, z), Vector3(0.068, 0.065, 0.066), enamel)
		"parcels":
			_box(display, Vector3(0, 0.025, 0), Vector3(0.47, 0.05, 0.30), wood)
			_box(display, Vector3(-0.11, 0.14, 0.01), Vector3(0.24, 0.18, 0.24), paper)
			_box(display, Vector3(0.12, 0.115, -0.02), Vector3(0.19, 0.13, 0.22), paper)
			_box(display, Vector3(-0.11, 0.236, 0.01), Vector3(0.053, 0.018, 0.24), enamel)
		_: # Supplies
			_box(display, Vector3(0, 0.09, 0), Vector3(0.52, 0.18, 0.33), wood)
			_box(display, Vector3(0.08, 0.285, 0), Vector3(0.27, 0.22, 0.26), cloth)
			_box(display, Vector3(0.08, 0.404, 0), Vector3(0.27, 0.018, 0.059), brass)
	model.train_arrived.connect(_show_local_delivery)


func _show_local_delivery(train: RailTrain, station: String, _final_call: bool) -> void:
	if Operations.community_delivery(model.data, train, station):
		delivered_at = model.time
		delivery_display.show()


func render(alpha: float, motion: bool, delta: float) -> void:
	if parked_consist != null:
		parked_consist.render(1.0, motion, float(Time.get_ticks_msec()) * 0.001)
	if delivered_at >= 0.0:
		var appear := lerpf(0.82, 1.0, smoothstep(0.0, 0.3, model.time - delivered_at)) if motion else 1.0
		delivery_display.scale = Vector3.ONE * appear
	for train: RailTrain in consists:
		consists[train].render(alpha, motion, model.time)
	for block: String in lift_bridges:
		var openness := 0.0
		if model.closure(block) == &"bridge":
			var event: Dictionary = model.hazards[block][0]
			var remaining := model.reopening_in(event)
			openness = smoothstep(0.0, 1.0, minf(remaining, float(event["duration"]) - remaining)) if motion else 1.0
		var tilt := -0.96 * openness
		if not is_equal_approx(lift_bridges[block].rotation.x, tilt):
			lift_bridges[block].rotation.x = tilt
	for node: String in signals:
		var lamp := amber if model.signal_faulted(node) else (green if model.signals[node] else red)
		if signals[node].material_override != lamp:
			signals[node].material_override = lamp
		var arm := semaphore_arms[node]
		var target := 0.75 if model.signals[node] else 0.0
		arm.rotation.z = move_toward(arm.rotation.z, target, delta * 9.0) if motion else target
	for node: String in switches:
		var to := model.active_exit(node)
		var active := paths.nodes[to] - paths.nodes[node]
		var angle := atan2(active.x, active.z)
		var progress := model.turntable_progress(node)
		if progress < 1.0 and model.turntable_previous.has(node) and motion:
			var previous := paths.nodes[model.turntable_previous[node]] - paths.nodes[node]
			angle = lerp_angle(atan2(previous.x, previous.z), angle, smoothstep(0.0, 1.0, progress))
		elif node not in model.turntables and motion and last_exits.has(node):
			angle = lerp_angle(switches[node].rotation.y, angle, minf(delta * 17.0, 1.0))
		if not is_equal_approx(switches[node].rotation.y, angle):
			switches[node].rotation.y = angle
		last_exits[node] = to


func _batch_box(placements: Array[Transform3D], material: Material) -> void:
	_batch(marker_mesh, placements, material)


func _batch(mesh: Mesh, placements: Array[Transform3D], material: Material) -> MultiMeshInstance3D:
	if placements.is_empty():
		return null
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = placements.size()
	for index in placements.size():
		instances.set_instance_transform(index, placements[index])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = instances
	batch.material_override = material
	add_child(batch)
	return batch


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = marker_mesh
	part.position = at
	part.scale = dimensions
	part.material_override = material
	parent.add_child(part)
	return part


func _cylinder(parent: Node3D, at: Vector3, radius: float, height: float, material: Material, sides: int) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = sides
	cylinder.rings = 0
	var part := MeshInstance3D.new()
	part.mesh = cylinder
	part.position = at
	part.material_override = material
	parent.add_child(part)
	return part
