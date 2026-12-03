class_name GaragePreview3D
extends Control

const Consist := preload("res://shell/yard3d/rail_consist.gd")
const Cosmetics := preload("res://shell/yard3d/cosmetic_models.gd")
const Depot := preload("res://art/railway_3d/depot_whistlewood.glb")
const Workshop := preload("res://art/railway_3d/garage_workshop.glb")
const Paths := preload("res://shell/yard3d/rail_paths.gd")

var item: Dictionary = {}
var equipped: Dictionary = {}
var motion := true
var resolution_scale := 1.0
var view: SubViewport
var stage: Node3D
var camera: Camera3D
var subject: Node3D
var base_size := 1.95
var zoom := 1.0
var steam: Array[MeshInstance3D] = []
var exhaust: Node3D
var age := 0.0
var _wheels: Array[Node3D] = []
var _motes: Array[MeshInstance3D] = []
var _target_yaw := 0.0
var _applied_zoom := 1.0


func _ready() -> void:
	custom_minimum_size = Vector2(270, 138 if DeskStyle.compact else 185)
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_DRAG
	mouse_filter = MOUSE_FILTER_STOP
	accessibility_name = Strap.ui("ui.workshop")
	view = SubViewport.new()
	view.world_3d = World3D.new()
	view.size = Vector2i(32, 32)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not OS.has_feature("web"):
		view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	var scene := Node3D.new()
	view.add_child(scene)
	var backdrop := WorldEnvironment.new()
	backdrop.environment = Environment.new()
	backdrop.environment.background_mode = Environment.BG_COLOR
	backdrop.environment.background_color = Color("#4c3b30")
	backdrop.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	backdrop.environment.ambient_light_color = Color("#f0dfc4")
	backdrop.environment.ambient_light_energy = 0.43
	scene.add_child(backdrop)
	var key := DirectionalLight3D.new()
	key.light_color = Color("#ffdcaa")
	key.light_energy = 0.76
	key.shadow_enabled = not OS.has_feature("web")
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 10.0
	key.rotation_degrees = Vector3(-53, 29, 0)
	scene.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#a2c8dc")
	fill.light_energy = 0.34
	fill.rotation_degrees = Vector3(-26, 143, 0)
	scene.add_child(fill)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.08
	camera.far = 20.0
	scene.add_child(camera)
	camera.position = Vector3(3.04, 1.20, 4.12)
	camera.look_at(Vector3(0.0, 0.61, 0.13))
	camera.make_current()
	var workshop := Workshop.instantiate() as Node3D
	scene.add_child(workshop)
	var sign := Label3D.new()
	sign.text = Strap.ui("ui.workshop").to_upper()
	sign.font = DeskStyle.body_font(Strap.locale == "fa")
	sign.font_size = 48
	sign.pixel_size = 0.0036
	sign.outline_size = 0
	sign.modulate = Color("#fbd996")
	sign.position = Vector3(-0.54, 1.56, -1.585)
	workshop.add_child(sign)
	if motion:
		_add_workshop_motes(scene)
	stage = Node3D.new()
	scene.add_child(stage)
	_build_display()
	resized.connect(_resize)
	get_window().size_changed.connect(_resize, CONNECT_DEFERRED)
	_resize()


func show_item(cosmetic: Dictionary, configuration: Dictionary) -> void:
	if subject != null and item.get("id") == cosmetic.get("id") and equipped == configuration:
		return
	item = cosmetic
	equipped = configuration.duplicate(true)
	for child: Node in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	steam.clear()
	_wheels.clear()
	exhaust = null
	_build_display()
	_resize()


func _build_display() -> void:
	var wood := Cosmetics.finish(Color("#47352c"))
	var deck := Cosmetics.finish(Color("#554738"))
	var brass := Cosmetics.finish(Color("#b37d4b"))
	var gravel := Cosmetics.finish(Color("#6c6959"))
	Cosmetics.cylinder(stage, Vector3(0, -0.178, 0), 1.39, 0.176, wood, 52)
	Cosmetics.cylinder(stage, Vector3(0, -0.083, 0), 1.37, 0.029, brass, 52)
	Cosmetics.cylinder(stage, Vector3(0, -0.045, 0), 1.35, 0.062, deck, 52)
	Cosmetics.cylinder(stage, Vector3(0, -0.006, 0), 1.29, 0.027, gravel, 52)
	var appearance := equipped.duplicate()
	var group: int = item.get("group", -1)
	if OS.has_feature("web"):
		_add_contact_shadow(group in [-1, 0, 1, 4])
	if group >= 0:
		appearance[str(group)] = item["id"]
	base_size = 1.95
	match group:
		2:
			subject = Node3D.new()
			stage.add_child(subject)
			Cosmetics.signal_post(subject, item, Cosmetics.finish(Color("#c7edab"), true))
			base_size = 1.68
		3:
			subject = Depot.instantiate()
			Cosmetics.enable_vertex_palette(subject)
			subject.scale = Vector3.ONE * 0.66
			subject.position.z = -0.15
			stage.add_child(subject)
			var prop := Cosmetics.station_decoration(stage, item)
			prop.position = Vector3(0.18, 0.015, 0.58)
		5:
			subject = Cosmetics.conductor(stage, item)
			base_size = 1.60
		_:
			_tracks(wood)
			subject = Consist.engine_for("mail", appearance).instantiate()
			subject.position = Vector3(0, Paths.RAIL_TOP, 0.448)
			stage.add_child(subject)
			var service := "festival" if Consist.appearance_preset("mail", appearance) == 2 else "passenger"
			var coach := Consist.wagon_for(service).instantiate() as Node3D
			coach.position = Vector3(0, Paths.RAIL_TOP, -0.45)
			stage.add_child(coach)
			Cosmetics.enable_vertex_palette(subject)
			Cosmetics.enable_vertex_palette(coach)
			Consist.fit_parts(subject, "mail", appearance)
			Consist.lamp_for(subject)
			Consist.paint(subject, coach, "mail", appearance)
			for vehicle: Node3D in [subject, coach]:
				for child: Node in vehicle.find_children("Wheel_*", "Node3D", true, false):
					_wheels.append(child as Node3D)
			exhaust = subject.find_child("Exhaust", true, false) as Node3D
			if exhaust != null:
				var smoke := RailCatalog.item(appearance.get("4", "4_0"))
				if not appearance.has("4"):
					smoke["color"] = Color("#c5c3b3")
				steam = Consist.steam(stage, smoke)
				if not appearance.has("4"):
					for cloud: MeshInstance3D in steam:
						cloud.transparency = 0.39
				_animate_idle()


func _tracks(wood: Material) -> void:
	var iron := Cosmetics.finish(Color("#a79784"))
	for tie in 11:
		Cosmetics.box(stage, Vector3(0, 0.039, (tie - 5) * 0.216), Vector3(0.72, 0.064, 0.108), wood)
	for side in [-1, 1]:
		Cosmetics.box(stage, Vector3(side * Paths.GAUGE * 0.5, Paths.RAIL_TOP - 0.019, 0), Vector3(0.051, 0.038, 2.36), iron)


func _add_contact_shadow(train: bool) -> void:
	var blend := Gradient.new()
	blend.colors = PackedColorArray([Color(0.10, 0.07, 0.06, 0.58), Color(0.10, 0.07, 0.06, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = blend
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var tone := StandardMaterial3D.new()
	tone.albedo_texture = texture
	tone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.94, 2.43) if train else Vector2(1.33, 0.78)
	var contact := Cosmetics.part(stage, plane, Vector3(0, 0.011, 0), tone)
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_workshop_motes(scene: Node3D) -> void:
	var finish := Cosmetics.finish(Color("#e9c395"), true)
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.albedo_color.a = 0.24
	var lens := SphereMesh.new()
	lens.radius = 0.009
	lens.height = 0.018
	lens.radial_segments = 5
	lens.rings = 2
	for index in 6:
		var mote := Cosmetics.part(scene, lens, Vector3.ZERO, finish)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_motes.append(mote)


func adjust_view(turn: float, magnify: float) -> void:
	if stage == null:
		return
	_target_yaw = wrapf(_target_yaw + turn, -PI, PI)
	zoom = clampf(zoom * magnify, 0.82, 1.40)
	if not motion:
		stage.rotation.y = _target_yaw
		_applied_zoom = zoom
		_frame_camera()


func reset_view() -> void:
	adjust_view(-_target_yaw, 1.0 / zoom)


func _resize() -> void:
	if not is_inside_tree() or view == null or size.x < 1.0 or size.y < 1.0:
		return
	var pixels := get_viewport_transform().get_scale().abs()
	var render_size := Vector2i((size * pixels * resolution_scale).ceil()).max(Vector2i(32, 32))
	if view.size != render_size:
		view.size = render_size
	_frame_camera()
	queue_redraw()


func _frame_camera() -> void:
	var aspect := size.x / maxf(size.y, 1.0)
	camera.size = maxf(base_size, 2.38 / maxf(0.75, aspect)) / _applied_zoom


func _process(delta: float) -> void:
	if not motion:
		return
	var ease := 1.0 - exp(-15.0 * delta)
	stage.rotation.y = lerp_angle(stage.rotation.y, _target_yaw, ease)
	_applied_zoom = lerpf(_applied_zoom, zoom, ease)
	_frame_camera()
	age += delta
	_animate_idle()
	for index in _motes.size():
		var drift := age * 0.18 + index * 1.6
		_motes[index].position = Vector3(-1.12 + index * 0.42 + sin(drift) * 0.15,
			0.91 + cos(drift * 0.81) * 0.24, -1.17 + sin(drift * 0.51) * 0.42)


func _animate_idle() -> void:
	for wheel in _wheels:
		wheel.rotation.x = fposmod(age * 0.43, TAU)
	if exhaust != null:
		Consist.animate_steam(steam, subject.position + exhaust.position, Vector3.BACK * 0.17, age, motion)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			adjust_view(0.0, 1.10)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust_view(0.0, 1.0 / 1.10)
		else:
			return
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		adjust_view(-event.relative.x * 0.009, 1.0)
	elif event is InputEventScreenDrag:
		adjust_view(-event.relative.x * 0.009, 1.0)
	elif event is InputEventMagnifyGesture:
		adjust_view(0.0, event.factor)
	else:
		return
	accept_event()


func _draw() -> void:
	if view != null:
		draw_texture_rect(view.get_texture(), Rect2(Vector2.ZERO, size), false)

