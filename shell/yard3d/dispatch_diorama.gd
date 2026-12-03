class_name DispatchDiorama
extends DispatchBoard

const MissionStyle := preload("res://shell/mission_style.gd")
const World := preload("res://shell/yard3d/diorama_world.gd")
const Paths := preload("res://shell/yard3d/rail_paths.gd")
const Brassbell := preload("res://shell/brassbell_moments.gd")
const Consist := preload("res://shell/yard3d/rail_consist.gd")
const FINALE_HOLD := 3.8
const TABLETOP_LIGHT := ["#725443", "#405664", "#55677c", "#765039", "#49506e", "#68515f"]
const TABLETOP_SHADE := ["#2d2429", "#1d2b37", "#252c43", "#342426", "#202235", "#2b2232"]

signal station_inspected(node: String)

var yard: World
var view: SubViewport
var interpolation := 1.0
var text_scale := 1.0
var resolution_scale := 1.0
var zoom := 1.0
var target_zoom := 1.0
var pan := Vector2.ZERO
var target_pan := Vector2.ZERO
var _jolt_trauma := 0.0
var _jolt_clock := 0.0
var _control_pulses: Dictionary[String, Dictionary] = {}
var _hover_target: Dictionary = {}
var _dragging := false
var _drag_started := false
var _drag_origin := Vector2.ZERO
var _drag_pan_origin := Vector2.ZERO
var _active_touches: Dictionary[int, Vector2] = {}
var _pinch_distance := 0.0
var _style_cache: Dictionary[String, StyleBoxFlat] = {}
const MAX_STYLE_CACHE := 64
const DRAG_THRESHOLD := 10.0
var last_touch_at := Vector2.INF
var last_touch_time := -1000
var used_labels: Array[Rect2] = []
var finale_shot := false
var outcome_shot := false
var route_preview: Dictionary = {}
var station_meshes: Dictionary[String, Array] = {}
var station_roof: Dictionary[String, Vector3] = {}
var station_marks: Dictionary[String, int] = {}
var station_overlays: Array[StandardMaterial3D] = []


func configure(dispatch: RailDispatch, appearance: Dictionary, contrast: bool, animate: bool) -> void:
	super.configure(dispatch, appearance, contrast, animate)
	clip_contents = true
	view = SubViewport.new()
	view.name = "RailwayViewport"
	view.world_3d = World3D.new()
	view.transparent_bg = true
	if not OS.has_feature("web"):
		view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.size = Vector2i(32, 32)
	add_child(view)
	yard = World.new()
	yard.name = "RailwayDiorama"
	view.add_child(yard)
	yard.build(model, appearance, contrast, duck_activity)
	_prepare_station_highlights()
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	resized.connect(_fit)
	get_window().size_changed.connect(_fit, CONNECT_DEFERRED)
	_fit()
	set_process(true)


func reset_view() -> void:
	target_zoom = 1.0
	zoom = 1.0
	target_pan = Vector2.ZERO
	pan = Vector2.ZERO
	_fit()


func pulse_control(node: String, is_signal: bool, denied := false) -> void:
	var key := ("S:" if is_signal else "P:") + node
	_control_pulses[key] = {"age": 0.0, "denied": denied}
	queue_redraw()


func add_micro_jolt(amount: float) -> void:
	if not motion:
		return
	_jolt_trauma = clampf(_jolt_trauma + amount, 0.0, 0.65)
	_fit()


func sync_tick() -> void:
	yard.sync_tick()


func play_closing_moment() -> float:
	var duration := super.play_closing_moment()
	if duration > 0.0 and yard_scene == &"heartline_finale":
		heartline.finish_length = FINALE_HOLD
		return FINALE_HOLD
	return duration


func _fit() -> void:
	if not is_inside_tree() or yard == null or size.x < 2.0 or size.y < 2.0:
		return
	var pixel_size := get_viewport_transform().get_scale().abs() * size
	var render_size := Vector2i((pixel_size * resolution_scale).ceil()).max(Vector2i(32, 32))
	if view.size != render_size:
		view.size = render_size
	var jolt_vec := Vector2.ZERO
	if motion and _jolt_trauma > 0.001:
		var mag := _jolt_trauma * _jolt_trauma * 0.24
		jolt_vec = Vector2(sin(_jolt_clock * 31.0) * mag, cos(_jolt_clock * 23.0) * mag * 0.7)
	yard.fit(pixel_size, zoom, pan, jolt_vec)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE if get_tree().paused and not motion else SubViewport.UPDATE_ALWAYS
	if finale_shot and motion:
		var amount := smoothstep(0.0, 1.50, heartline.finish_age)
		var focus := (yard.stations[yard.finale_station].position + yard.last_arrival.engine.position) * 0.5
		yard.camera.position = yard.camera.position.lerp(focus + Vector3(4.2, 8.5, 13.6), amount)
		yard.camera.look_at(Vector3(0.0, 0.15, 0.0).lerp(focus + Vector3.UP * 0.43, amount))
		yard.camera.size *= lerpf(1.0, 0.37, amount)


func outcome_frame(push: float, framing: float, cue: StringName, age: float, point: Vector2, special: bool) -> Vector2:
	outcome_shot = true
	if not point.is_finite():
		return super.outcome_frame(push, framing, cue, age, point, special)
	var focus := Paths.map_point(point) + Vector3.UP * 0.25
	if not special:
		_fit()
		var camera := yard.camera
		var shot_size := camera.size / framing
		var right_offset := shot_size * (size.x / maxf(size.y, 1.0)) * 0.18
		var composition := focus + camera.basis.x * right_offset
		var side := -1.0 if cue in [&"wrong_station", &"runaway", &"win_3"] else 1.0
		var angle := Vector3(side * 4.4, 12.0, 17.6)
		camera.position = camera.position.lerp(composition + angle, push)
		camera.look_at(Vector3(0, 0.15, 0).lerp(composition, push))
		camera.size = lerpf(camera.size, shot_size, push)
	if age >= 0.0:
		if cue in [&"collision", &"duck_collision", &"runaway", &"dead_end"]:
			_react_at_impact(cue, age)
		elif not special and model.won and yard.last_arrival != null:
			yard.last_arrival.render(1.0, true, model.time + age)
	return screen_position(focus)


func _react_at_impact(cue: StringName, age: float) -> void:
	for train: RailTrain in yard.consists:
		if train.service != model.failed_service:
			continue
		var consist: Consist = yard.consists[train]
		var shock := sin(age * 21.0) * exp(-age * 5.7)
		var side := 1.0 if cue == &"runaway" else 0.45
		consist.engine.rotate_object_local(Vector3.RIGHT, shock * 0.22)
		consist.engine.rotate_object_local(Vector3.BACK, shock * 0.12 * side)
		consist.wagon.rotate_object_local(Vector3.RIGHT, -shock * 0.085)
		break


func _process(delta: float) -> void:
	if yard == null:
		return
	super._process(delta)
	set_process(true)
	var needs_fit := false
	if not is_equal_approx(zoom, target_zoom):
		zoom = lerpf(zoom, target_zoom, minf(delta * 15.0, 1.0)) if motion else target_zoom
		needs_fit = true
	var clamped_pan := _clamp_pan(target_pan)
	target_pan = clamped_pan
	if not pan.is_equal_approx(target_pan):
		pan = pan.lerp(target_pan, minf(delta * 18.0, 1.0)) if motion else target_pan
		needs_fit = true
	if _jolt_trauma > 0.0:
		_jolt_clock += delta
		_jolt_trauma = maxf(0.0, _jolt_trauma - delta * 2.4)
		needs_fit = true
	if not _control_pulses.is_empty():
		for key: String in _control_pulses.keys():
			_control_pulses[key]["age"] = float(_control_pulses[key]["age"]) + delta
			if float(_control_pulses[key]["age"]) >= 0.34:
				_control_pulses.erase(key)
	if needs_fit:
		_fit()
	yard.sync_tick()
	yard.render(interpolation, motion, delta)
	if yard.creek_ducks != null:
		var closed := model.closure(duck_activity.track) == &"ducks"
		yard.present_ducks(motion, ambient_age, preparation_age, flock_preparing(), bank_wander(closed))
	yard.story.present(heartline, motion, ambient_age)
	if yard.shift_scenery != null:
		yard.shift_scenery.present(ambient_age, motion)
	if yard_scene == &"heartline_finale" and yard.last_arrival != null and heartline.finish_age >= 0.0:
		finale_shot = true
		_fit()
		yard.last_arrival.render(1.0, motion, model.time + heartline.finish_age)
	route_preview = model.preview(selected) if selected != null and not finale_shot else {}
	_sync_station_highlights(route_preview.get("station", ""))
	if view != null:
		var idle := get_tree().paused and not needs_fit and _control_pulses.is_empty() and not finale_shot
		view.render_target_update_mode = SubViewport.UPDATE_ONCE if idle else SubViewport.UPDATE_ALWAYS


func _clamp_pan(candidate: Vector2) -> Vector2:
	var max_pan := maxf(0.0, (zoom - 1.0) * 6.5)
	return Vector2(clampf(candidate.x, -max_pan, max_pan), clampf(candidate.y, -max_pan * 0.7, max_pan * 0.7))


func _prepare_station_highlights() -> void:
	station_overlays = [
		null,
		_station_material(Color(0.22, 0.94, 0.42, 0.53)),
		_station_material(Color(0.30, 1.00, 0.48, 0.67)),
		_station_material(Color(1.00, 0.24, 0.29, 0.58)),
	]
	for node: String in yard.stations:
		var depot := yard.stations[node]
		var world_to_depot := depot.global_transform.affine_inverse()
		var meshes: Array[MeshInstance3D] = []
		var bounds := AABB()
		for child in depot.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			if mesh.mesh == null:
				continue
			var mesh_bounds := (world_to_depot * mesh.global_transform) * mesh.get_aabb()
			bounds = mesh_bounds if meshes.is_empty() else bounds.merge(mesh_bounds)
			meshes.append(mesh)
		station_meshes[node] = meshes
		var roof := bounds.get_center()
		roof.y = bounds.end.y
		station_roof[node] = roof


static func _station_material(tint: Color) -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = tint
	return glow


func _sync_station_highlights(routed_stop: String) -> void:
	for node: String in station_meshes:
		var mark := DestinationMark.NONE if finale_shot else station_mark(node, routed_stop)
		if station_marks.get(node, DestinationMark.NONE) == mark:
			continue
		station_marks[node] = mark
		for mesh: MeshInstance3D in station_meshes[node]:
			mesh.material_overlay = station_overlays[mark]


func screen_position(world_point: Vector3) -> Vector2:
	return yard.camera.unproject_position(world_point) * size / Vector2(view.size)


func control_position(node: String, signal_post: bool) -> Vector2:
	var point: Vector3 = yard.signal_anchors[node] if signal_post else yard.paths.nodes[node]
	return screen_position(point)


func _gui_input(event: InputEvent) -> void:
	if yard == null or model.finished:
		return
	var motion_event := event as InputEventMouseMotion
	if motion_event != null:
		if _dragging:
			var delta_px := motion_event.position - _drag_origin
			if not _drag_started and delta_px.length() >= DRAG_THRESHOLD:
				_drag_started = true
			if _drag_started and zoom > 1.01:
				var world_per_px := yard.camera.size / maxf(size.y, 1.0)
				target_pan = _clamp_pan(_drag_pan_origin + Vector2(-delta_px.x, delta_px.y) * world_per_px)
				accept_event()
			return
		var hovered := pick(motion_event.position, false)
		if hovered != _hover_target:
			_hover_target = hovered
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hovered.is_empty() else Control.CURSOR_ARROW
			queue_redraw()
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		_active_touches[drag.index] = drag.position
		if _active_touches.size() == 2:
			var pts := _active_touches.values()
			var dist: float = pts[0].distance_to(pts[1])
			if _pinch_distance > 1.0:
				target_zoom = clampf(target_zoom * (dist / _pinch_distance), 1.0, 1.55)
			_pinch_distance = dist
			_drag_started = true
			accept_event()
		elif _active_touches.size() == 1 and zoom > 1.01:
			var delta_px := drag.position - _drag_origin
			if delta_px.length() >= DRAG_THRESHOLD:
				_drag_started = true
				var world_per_px := yard.camera.size / maxf(size.y, 1.0)
				target_pan = _clamp_pan(_drag_pan_origin + Vector2(-delta_px.x, delta_px.y) * world_per_px)
				accept_event()
		return
	var point: Vector2
	var touch := event as InputEventScreenTouch
	var mouse := event as InputEventMouseButton
	if touch != null:
		if touch.pressed:
			_active_touches[touch.index] = touch.position
			_drag_origin = touch.position
			_drag_pan_origin = target_pan
			_drag_started = _active_touches.size() > 1
			if _active_touches.size() == 2:
				var pts := _active_touches.values()
				_pinch_distance = pts[0].distance_to(pts[1])
				return
			last_touch_at = touch.position
			last_touch_time = Time.get_ticks_msec()
			point = touch.position
		else:
			_active_touches.erase(touch.index)
			if _active_touches.size() < 2:
				_pinch_distance = 0.0
			_drag_started = false
			return
	elif mouse != null:
		if mouse.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if mouse.pressed:
				target_zoom = clampf(target_zoom + (0.095 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else -0.095), 1.0, 1.55)
				accept_event()
			return
		if mouse.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = mouse.pressed
			_drag_started = mouse.pressed
			_drag_origin = mouse.position
			_drag_pan_origin = target_pan
			accept_event()
			return
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			if Time.get_ticks_msec() - last_touch_time < 250 and mouse.position.distance_to(last_touch_at) < 12.0:
				accept_event()
				return
			_dragging = zoom > 1.01
			_drag_started = false
			_drag_origin = mouse.position
			_drag_pan_origin = target_pan
			if _dragging:
				# Defer click until release when zoomed so panning never accidentally toggles switches.
				accept_event()
				return
			point = mouse.position
		else:
			var was_pan := _drag_started
			var was_zoom_click := _dragging and not was_pan
			_dragging = false
			_drag_started = false
			if not was_zoom_click:
				return
			point = mouse.position
	else:
		return
	if _drag_started:
		return
	var target := pick(point, touch != null)
	match target.get("kind", ""):
		"point": point_pressed.emit(target["id"])
		"signal": signal_pressed.emit(target["id"])
		"train": train_selected.emit(target["train"])
		"station": station_inspected.emit(target["id"])
		_: return
	accept_event()


func pick(point: Vector2, touch: bool) -> Dictionary:
	if size.x <= 0.0 or size.y <= 0.0:
		return {}
	var in_view := point * Vector2(view.size) / size
	var ray := yard.camera.project_ray_origin(in_view)
	var direction := yard.camera.project_ray_normal(in_view)
	var radius := 22.0 if touch else 16.0
	var best := radius
	var hit: Dictionary = {}
	for node: String in model.signals:
		var distance := point.distance_to(control_position(node, true))
		if distance < best:
			best = distance
			hit = {"kind": "signal", "id": node}
	for node: String in model.switches:
		var distance := point.distance_to(control_position(node, false))
		if distance < best:
			best = distance
			hit = {"kind": "point", "id": node}
	if not hit.is_empty():
		return hit
	var closest := INF
	var train_hit: RailTrain
	for train: RailTrain in yard.consists:
		var consist = yard.consists[train]
		for part: Node3D in [consist.engine, consist.wagon]:
			if _covered(part.position):
				continue
			var center := part.position + Vector3.UP * 0.39
			var along := direction.dot(center - ray)
			var gap := (ray + direction * along).distance_to(center)
			if gap < 0.53 and along < closest:
				closest = along
				train_hit = train
	if train_hit != null:
		return {"kind": "train", "train": train_hit}
	best = radius
	for node: String in model.graph.stations:
		var distance := point.distance_to(screen_position(yard.paths.nodes[node]))
		if distance < best:
			best = distance
			hit = {"kind": "station", "id": node}
	return hit


func _draw() -> void:
	if yard == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var board_rect := Rect2(Vector2.ZERO, size)
	_draw_tabletop(board_rect)
	draw_texture_rect(view.get_texture(), board_rect, false)
	_draw_frame(board_rect)
	used_labels.clear()
	_weather()
	if outcome_shot:
		if finale_shot:
			_region_status()
		return
	if finale_shot:
		_region_status()
		return
	if not route_preview.is_empty() and selected != null:
		_route(route_preview)
	_controls()
	_stations()
	_hazards()
	_feature_detour_marker()
	if yard.village != null:
		var staging := screen_position(yard.paths.nodes["F"])
		var occupied := model.single_section_occupant() != null
		_label(Strap.ui("ui.parade_staging_busy" if occupied else "ui.parade_staging_free"),
			staging + Vector2(0, 17), DeskStyle.BRASS, 12, true)
	_services()
	_arrivals()


func _feature_detour_marker() -> void:
	var detour: Dictionary = model.data.get("shift_feature", {}).get("detour", {})
	if detour.is_empty() or model.feature_detour_complete:
		return
	var ends := String(detour["track"]).split("/")
	var mark := yard.paths.sample(ends[0], ends[1], yard.paths.length(ends[0], ends[1]) * 0.52)
	var at := screen_position(mark.origin + mark.basis.x * 0.54 + Vector3.UP * 0.10)
	if selected != null and selected.service == detour["service"]:
		_label(Strap.ui("ui.feature_optional"), at + Vector2(0, -23), Color("#e8b3c9"), 12, true)
	else:
		var diamond := PackedVector2Array([at + Vector2(0, -8), at + Vector2(7, 0), at + Vector2(0, 8), at + Vector2(-7, 0)])
		draw_colored_polygon(diamond, Color("#683d58"))
		diamond.append(diamond[0])
		draw_polyline(diamond, Color("#f1bfce"), 1.5, true)


func _draw_tabletop(bounds: Rect2) -> void:
	var night: bool = model.data.get("night", false)
	var surface := Color(TABLETOP_LIGHT[region]).darkened(0.28) if night else Color(TABLETOP_LIGHT[region])
	var edge := Color(TABLETOP_SHADE[region])
	if yard.village != null:
		surface = Color("#685041")
		edge = Color("#2a2030")
	if high_contrast:
		surface = DeskStyle.INK
		edge = Color("#111d21")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(bounds.size.x, 0), bounds.end, Vector2(0, bounds.size.y)]),
		PackedColorArray([surface, surface.lerp(edge, 0.45), edge, surface.lerp(edge, 0.73)]))
	if not high_contrast:
		var marks := Color(Color(DeskStyle.ACCENTS[region]), 0.11)
		for x in range(28, ceili(bounds.size.x), 32):
			draw_line(Vector2(x, 0), Vector2(x, bounds.size.y), marks)
		for y in range(28, ceili(bounds.size.y), 32):
			draw_line(Vector2(0, y), Vector2(bounds.size.x, y), marks)


func _draw_frame(bounds: Rect2) -> void:
	var rim := Color(DeskStyle.ACCENTS[region]).lerp(DeskStyle.BRASS, 0.4)
	draw_rect(bounds.grow(-1.5), Color(TABLETOP_SHADE[region]), false, 3.0)
	draw_rect(bounds.grow(-4.0), rim.darkened(0.20), false, 1.0)
	for x in [8.0, bounds.size.x - 8.0]:
		for y in [8.0, bounds.size.y - 8.0]:
			var corner := Vector2(x, y)
			draw_circle(corner, 3.0, Color("#392f25"), true, -1.0, true)
			draw_circle(corner, 1.8, Color("#e5b76e"), true, -1.0, true)


func _route(preview: Dictionary) -> void:
	if selected.destination().is_empty():
		return
	var path: PackedStringArray = preview["path"]
	var blocked_at: String = preview["blocked_at"]
	var tint := DeskStyle.GOLD
	match preview["status"]:
		&"clear": tint = Color("#dcf3b2")
		&"wrong_station", &"conflict": tint = DeskStyle.DANGER
	for index in range(path.size() - 1):
		var from := path[index]
		var to := path[index + 1]
		var length := yard.paths.length(from, to)
		var start := selected.fraction * length if index == 0 and selected.next != "" else 0.0
		var points := PackedVector2Array()
		for segment in range(9):
			var travel := lerpf(start, length, segment / 8.0)
			var at := yard.paths.sample(from, to, travel).origin + Vector3.UP * 0.06
			points.append(screen_position(at))
		draw_polyline(points, DeskStyle.INK, 6.0, true)
		draw_polyline(points, tint, 2.7, true)
		_arrow(points[5], (points[6] - points[4]).normalized(), tint)
		if not blocked_at.is_empty() and RailwayGraph.block(from, to) == blocked_at:
			var stop := points[3]
			_ring(stop, 7.0, tint)
			draw_line(stop - Vector2(3.5, 0), stop + Vector2(3.5, 0), tint, 2.0, true)


func _controls() -> void:
	for node: String in model.switches:
		var point := control_position(node, false)
		var next := screen_position(yard.paths.nodes[model.active_exit(node)])
		var direction := (next - point).normalized()
		var turn := node in model.turntables
		var locked := model.is_locked(node)
		var hovered: bool = _hover_target.get("kind") == "point" and _hover_target.get("id") == node
		var pulse: Dictionary = _control_pulses.get("P:" + node, {})
		var pulse_age := float(pulse.get("age", 1.0))
		var denied := bool(pulse.get("denied", false))
		if denied and motion and pulse_age < 0.34:
			point.x += sin(pulse_age * 62.0) * (1.0 - pulse_age / 0.34) * 5.0
		var tint := DeskStyle.DANGER if (locked or (denied and pulse_age < 0.25)) else (DeskStyle.PALE if hovered else DeskStyle.GOLD)
		var extra := 2.4 * (1.0 - pulse_age / 0.34) if (not denied and motion and pulse_age < 0.34) else (1.5 if hovered else 0.0)
		_ring(point, (11.0 if turn else 12.0) + extra, tint)
		if locked:
			draw_rect(Rect2(point - Vector2(4, 0), Vector2(8, 6)), tint)
			draw_arc(point, 3.0, PI, TAU, 10, tint, 1.5, true)
		else:
			draw_line(point - direction * 5, point + direction * 4, tint, 2.4, true)
			_arrow(point + direction * 5, direction, tint)
		if turn:
			draw_line(point + direction * 17, point + direction * 33, tint, 2.0, true)
		_key(point_keys.get(node, ""), point + Vector2(0, -21))
		used_labels.append(Rect2(point - Vector2(14, 14), Vector2(28, 28)))
	for node: String in model.signals:
		var point := control_position(node, true)
		var open := model.signals[node]
		var fault := model.signal_faulted(node)
		var hovered: bool = _hover_target.get("kind") == "signal" and _hover_target.get("id") == node
		var pulse: Dictionary = _control_pulses.get("S:" + node, {})
		var pulse_age := float(pulse.get("age", 1.0))
		var extra := 2.2 * (1.0 - pulse_age / 0.34) if (motion and pulse_age < 0.34) else (1.5 if hovered else 0.0)
		var tint := DeskStyle.GOLD if fault else (Color("#c7edab") if open else DeskStyle.DANGER)
		if hovered:
			tint = tint.lightened(0.22)
		_ring(point, 10.0 + extra, tint)
		if open:
			_arrow(point + Vector2(3, 0), Vector2.RIGHT, tint)
		else:
			draw_line(point - Vector2(5, 0), point + Vector2(5, 0), tint, 2.6, true)
		_key(signal_keys.get(node, ""), point + Vector2(0, -19))
		used_labels.append(Rect2(point - Vector2(12, 12), Vector2(24, 24)))
		if yard_scene == &"fogbrook_fault" and node in model.data.get("fault", []):
			var remaining := maxf(0.0, float(model.data["fault_until"]) - model.time)
			var notice := Strap.ui("ui.manual_signal_for").format({"time": _seconds(remaining)}) if fault else Strap.ui("ui.interlock_restored")
			_label(notice, point + Vector2(0, 24), tint, 12, true)


func _stations() -> void:
	for node: String in model.graph.stations:
		var at := screen_position(yard.paths.nodes[node])
		var unknown := yard_scene == &"brassbell_archive" and node == "M" and not model.archive_revealed
		var label := Strap.ui("ui.archive_unlisted") if unknown else Strap.station(model.data, node)
		var tint := Color("#f3d7a2")
		_ring(at, 5.5, tint)
		_label(label, at + Vector2(0, 18), tint, 13, true, false, true)
		var mark: DestinationMark = station_marks.get(node, DestinationMark.NONE)
		if mark != DestinationMark.NONE:
			var roof := screen_position(yard.stations[node].to_global(station_roof[node]))
			var badge := roof - Vector2(0, 15)
			draw_line(badge, roof, destination_color(mark), 2.0, true)
			_draw_destination_mark(badge, mark)
			used_labels.append(Rect2(badge - Vector2.ONE * 12, Vector2.ONE * 24))


func _hazards() -> void:
	for block: String in model.hazards:
		var ends := block.split("/")
		var center := yard.paths.sample(ends[0], ends[1], yard.paths.length(ends[0], ends[1]) * 0.5).origin
		var closed := model.closure(block)
		var at := screen_position(center) + Vector2(0, -38 if closed == &"ducks" else -15)
		if closed != &"":
			var middle := screen_position(center + Vector3.UP * 0.08)
			var alignment := (screen_position(yard.paths.nodes[ends[1]]) - screen_position(yard.paths.nodes[ends[0]])).normalized()
			var end := alignment.orthogonal() * 8.0
			if yard.village == null or closed != &"ducks":
				draw_line(middle - end, middle + end, DeskStyle.INK, 6.0, true)
				draw_line(middle - end, middle + end, DeskStyle.DANGER, 2.8, true)
			var remaining := 0.0
			for hazard: Dictionary in model.hazards[block]:
				if hazard["type"] == String(closed):
					remaining = maxf(remaining, model.reopening_in(hazard))
			var active_label := Strap.ui("ui.repair")
			if remaining > 0.0:
				active_label = Strap.ui("hazard." + String(closed)) + "  " + _seconds(remaining)
			elif yard_scene == &"snowplow":
				active_label = Strap.ui("ui.snowdrift")
			_label("!  " + active_label, at, DeskStyle.DANGER, 12, true, true)
			continue
		for hazard: Dictionary in model.hazards[block]:
			if hazard["type"] == "repair":
				continue
			var starts_in := model.closure_starts_in(hazard)
			var power: bool = yard_scene == &"brassbell_clock" and hazard["type"] == "power"
			if starts_in < 0.0 or starts_in >= (24.0 if power else 12.0):
				continue
			var clock := _seconds(starts_in)
			var notice := "! " + clock
			if power:
				notice = Strap.ui("ui.power_in").format({"time": clock})
			elif hazard["type"] == "snow":
				notice = Strap.ui("ui.snow_in").format({"time": clock})
			elif hazard["type"] == "flood":
				notice = Strap.ui("ui.flood_in").format({"time": clock})
			_label(notice, at, DeskStyle.GOLD, 12, false)
			break
	for node: String in model.switch_locks:
		var remaining := model.ice_remaining(node)
		if remaining > 0.0:
			var label := Strap.ui("ui.points_ice_countdown").format({"time": _seconds(remaining)})
			_label(label, control_position(node, false) + Vector2(0, 24), DeskStyle.MIST, 12, true)
	_region_status()


func _seconds(remaining: float) -> String:
	return Strap.ui("ui.short_seconds") % Strap.number(ceili(remaining))


func _region_status() -> void:
	var status := ""
	if stormwatch != null:
		status = stormwatch.status(model, yard_scene)
	if heartline != null:
		status = heartline.status(model, yard_scene)
	match yard_scene:
		&"twin_tunnels", &"viaduct":
			var title := Strap.ui("ui.tunnel_section" if yard_scene == &"twin_tunnels" else "ui.viaduct_section")
			var holder := model.single_section_occupant()
			var info := Strap.ui("ui.single_section_clear") if holder == null else Strap.ui("ui.single_section_busy").format({
				"service": Strap.number(int(holder.service), 2)})
			status = title + " · " + info
		&"brassbell_priority":
			var express := Brassbell.express(model)
			if express != null:
				var seconds := maxf(0.0, express.deadline - model.time + (28.0 if model.relaxed else 0.0))
				status = Strap.ui("ui.express_priority").format({
					"service": Strap.number(int(express.service), 2), "time": _seconds(seconds)})
		&"brassbell_clock":
			var seconds := ceili(maxf(0.0, float(model.data["mastery_clock"]) - model.time))
			var clock := "%s:%s" % [Strap.number(seconds / 60, 2), Strap.number(seconds % 60, 2)]
			status = Strap.ui("ui.mastery_clock_left").format({"time": clock}) if seconds > 0 else Strap.ui("ui.mastery_clock_expired")
		&"brassbell_archive":
			status = Strap.ui("ui.archive_route_open" if model.archive_revealed else "ui.archive_route_pending")
		&"frostpeak_tower":
			status = Strap.ui("ui.tower_panels_lit").format({
				"lit": Strap.number(frostpeak.tower_panels(model)), "total": Strap.number(3)})
	if not status.is_empty():
		_label(status, Vector2(size.x * 0.5, 19), DeskStyle.GOLD, 13, true)


func _services() -> void:
	var rtl := Strap.is_rtl()
	for train: RailTrain in model.running:
		if not yard.consists.has(train):
			continue
		var position := yard.consists[train].engine.position
		if _covered(position):
			continue
		var at := screen_position(position + Vector3.UP * 0.80)
		var paused := not train.waiting.is_empty() and train.waiting != &"clear"
		var conflicted := train.waiting == &"conflict"
		var dest := train.destination()
		var dest_name := Strap.station(model.data, dest) if model.graph.stations.has(dest) else dest
		if yard_scene == &"brassbell_archive" and dest == "M" and not model.archive_revealed:
			dest_name = Strap.ui("ui.archive_unlisted")
		var num := Strap.number(int(train.service), 2)
		var prefix := "Ⅱ " if paused else ""
		var label := (dest_name + " ‹ " + num + (" Ⅱ" if paused else "")) if rtl else (prefix + num + " › " + dest_name)
		var tint: Color = Consist.LIVERIES.get(train.kind, DeskStyle.PALE)
		if conflicted:
			var warn_color := DeskStyle.DANGER if model.congestion_warning else DeskStyle.GOLD
			var base_ring := screen_position(position + Vector3.UP * 0.13)
			draw_arc(base_ring, 13.0, 0.0, TAU, 16, warn_color, 2.2, true)
		if train == selected:
			var base := screen_position(position + Vector3.UP * 0.13)
			draw_arc(base, 14.0, 0.36, PI - 0.36, 16, DeskStyle.INK, 5.0, true)
			draw_arc(base, 14.0, 0.36, PI - 0.36, 16, DeskStyle.GOLD, 2.5, true)
		var label_tint := DeskStyle.DANGER if (conflicted and model.congestion_warning) else (DeskStyle.GOLD if selected == train else tint.lerp(DeskStyle.PALE, 0.69))
		_label(label, at + Vector2(0, -12), label_tint, 11, selected == train or conflicted, selected == train or conflicted)


func _covered(position: Vector3) -> bool:
	return _stock_covered(Vector2(position.x, position.z) / Paths.SCALE + Paths.ORIGIN)


func _weather() -> void:
	if not motion:
		return
	var rain: bool = model.data.get("rain", false)
	if not rain and region != 2:
		return
	for index in (36 if rain else 29):
		var speed := 125.0 if rain else 23.0
		var x := fposmod(index * 127.7 - model.time * speed * 0.15, size.x)
		var y := fposmod(index * 83.31 + model.time * speed, size.y)
		var at := Vector2(x, y)
		if rain:
			draw_line(at, at + Vector2(-2, 9), Color("#afd6e553"), 1.0, true)
		else:
			draw_circle(at, 1.2 + index % 3 * 0.20, Color("#dbe9f4b3"), true, -1, true)


func _arrivals() -> void:
	for index in range(flares.size() - 1, -1, -1):
		var flare := flares[index]
		var age := model.time - flare.z
		if age >= 1.6:
			flares.remove_at(index)
		elif motion:
			var at := screen_position(Paths.map_point(Vector2(flare.x, flare.y)))
			for glint in 8:
				var pos := at + Vector2.from_angle(glint * TAU / 8) * (7.0 + age * 17.0)
				draw_circle(pos, 2.3 - age, Color(DeskStyle.GOLD, 1.0 - age / 1.6), true, -1, true)


func _ring(at: Vector2, radius: float, tint: Color) -> void:
	draw_circle(at + Vector2(0, 2.5), radius + 1.0, Color("#14211ec0"), true, -1, true)
	draw_circle(at, radius + 1.2, MissionStyle.DARK, true, -1, true)
	draw_circle(at, radius - 0.7, tint, false, 1.9, true)


func _arrow(at: Vector2, direction: Vector2, tint: Color) -> void:
	var side := direction.orthogonal() * 3.4
	var arm := at - direction * 5.0
	draw_polyline(PackedVector2Array([arm + side, at, arm - side]), tint, 2.2, true)


func _key(value: String, at: Vector2) -> void:
	if not value.is_empty():
		_label(value, at, DeskStyle.PALE, 11, false)


func _label(value: String, at: Vector2, tint: Color, points: int, required: bool, prominent := false, paper := false) -> void:
	var font := get_theme_default_font()
	var font_size := roundi(points * text_scale)
	var measured := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var height := maxf(measured.y, font.get_height(font_size)) + 6.0
	var bounds := Rect2(at - Vector2((measured.x + 12.0) * 0.5, height * 0.5),
		Vector2(minf(measured.x + 12.0, size.x - 8.0), height))
	var inset := Vector2(4, 4)
	var limit := size - bounds.size - inset
	var start := bounds.position.clamp(inset, limit)
	var row := Vector2(0.0, height + 2.0)
	var offsets := PackedVector2Array([Vector2.ZERO, row, -row, row * 2.0, -row * 2.0])
	if required:
		var column := Vector2(bounds.size.x + 8.0, 0.0)
		offsets.append_array(PackedVector2Array([-column, column, -column - row, column - row, -row * 3.0]))
	var placed := false
	for offset: Vector2 in offsets:
		bounds.position = (start + offset).clamp(inset, limit)
		var collision := false
		for used: Rect2 in used_labels:
			if used.intersects(bounds):
				collision = true
				break
		if not collision:
			placed = true
			break
	if not placed:
		if not required:
			return
		bounds.position = start
	if absf(bounds.position.x - start.x) > 10.0:
		var edge := at.clamp(bounds.position, bounds.end)
		draw_line(at, edge, Color(tint, 0.77), 1.0, true)
	used_labels.append(bounds.grow(1.0))
	var border := tint.darkened(0.15) if prominent else Color("#697b66")
	var background := MissionStyle.DARK
	var lettering := tint
	if paper:
		background = MissionStyle.LIGHT
		border = MissionStyle.PAPER_LINE
		lettering = MissionStyle.INK
	var cache_key := "%s|%s" % [background.to_html(true), border.to_html(true)]
	var box: StyleBoxFlat = _style_cache.get(cache_key)
	if box == null:
		if _style_cache.size() >= MAX_STYLE_CACHE:
			_style_cache.clear()
		box = MissionStyle.surface(background, border, 7, 1, 0, 1)
		_style_cache[cache_key] = box
	draw_style_box(box, bounds)
	draw_string(font, bounds.position + Vector2(6, font.get_ascent(font_size) + 3), value,
		HORIZONTAL_ALIGNMENT_LEFT, bounds.size.x - 9.0, font_size, lettering)
