extends RefCounted

const Icons := preload("res://shell/rail_icons.gd")
const CREAM := Color("#fff1c8")
const GLOW := Color("#ffd17e")
const INK := Color("#49353c")
const COLORS := [Color("#da7460"), Color("#70b6be"), Color("#daa45d")]


static func draw(board: Control, model: RailDispatch, motion: bool, ambient: float) -> void:
	var feature: Dictionary = model.data.get("shift_feature", {})
	if feature.is_empty():
		return
	var scene: StringName = feature["scene"]
	var time := ambient if motion else 0.0
	for index in feature["calls"].size():
		var call: String = feature["calls"][index]
		var station: String = feature.get("sites", [])[index] if feature.has("sites") else call.get_slice("/", 1)
		var point: Vector2 = model.graph.points[station]
		var at := (point + Vector2(-48.0 + index * 44.0, -26.0)).clamp(Vector2(30, 55), Vector2(769, 464))
		var active := model.feature_visits.has(call)
		if scene == &"ghost":
			_ghost(board, at, active, model.time - model.feature_visits.get(call, model.time), motion)
		elif scene == &"silver_pier":
			_regatta(board, at, active, time)
		else:
			_keepsake(board, at, feature["icon"], active, index, scene, time, model.feature_detour_complete)
	var detour: Dictionary = feature.get("detour", {})
	if not detour.is_empty() and not model.feature_detour_complete:
		var ends := String(detour["track"]).split("/")
		var a: Vector2 = model.graph.points[ends[0]]
		var b: Vector2 = model.graph.points[ends[1]]
		var at := a.lerp(b, 0.52) + (b - a).normalized().orthogonal() * 12.0
		var point := PackedVector2Array([at + Vector2(0, -7), at + Vector2(7, 0), at + Vector2(0, 7), at + Vector2(-7, 0)])
		board.draw_colored_polygon(point, Color("#925477"))
		point.append(point[0])
		board.draw_polyline(point, Color("#f1bfce"), 1.3, true)


static func _ghost(board: CanvasItem, at: Vector2, active: bool, age: float, motion: bool) -> void:
	board.draw_line(at + Vector2(0, 4), at + Vector2(0, 26), INK, 5.0, true)
	board.draw_circle(at, 11.0, INK, true, -1.0, true)
	var flash := not motion or age >= 2.10 or age < 0.28 or (age >= 0.55 and age < 0.83)
	board.draw_circle(at, 6.6, Color("#ffd5fd") if active and flash else Color("#81718f"), true, -1.0, true)
	if active and flash:
		board.draw_arc(at, 13.0, 0.0, TAU, 22, Color("#f7baf7"), 1.8, true)


static func _regatta(board: CanvasItem, at: Vector2, active: bool, time: float) -> void:
	board.draw_style_box(DeskStyle.box(Color("#77a8a4"), INK, 9, 0, 0), Rect2(at - Vector2(28, 12), Vector2(56, 25)))
	if not active:
		return
	for i in 3:
		var angle := time * 1.3 + i * TAU / 3.0
		var boat := at + Vector2(cos(angle) * 19.0, sin(angle) * 6.0)
		board.draw_colored_polygon(PackedVector2Array([boat + Vector2(-5, 0), boat + Vector2(6, 0),
			boat + Vector2(3, 3), boat + Vector2(-3, 3)]), COLORS[i])
		board.draw_colored_polygon(PackedVector2Array([boat + Vector2(0, -7), boat,
			boat + Vector2(4, -1)]), CREAM)


static func _keepsake(board: CanvasItem, at: Vector2, icon: String, active: bool,
		index: int, scene: StringName, time: float, extra: bool) -> void:
	var tint: Color = COLORS[index % COLORS.size()]
	var dock := Rect2(at - Vector2(18, 12), Vector2(36, 31))
	board.draw_style_box(DeskStyle.box(tint.darkened(0.35), INK, 4, 0, 0), dock)
	var face := dock.grow(-3.0)
	if active:
		board.draw_style_box(DeskStyle.box(CREAM, tint, 3, 0, 0), face)
		board.draw_texture_rect(Icons.ART[icon], Rect2(at - Vector2(12, 9), Vector2(24, 24)), false)
		if extra:
			board.draw_circle(at + Vector2(15, -11), 4.5, GLOW, true, -1.0, true)
	else:
		for slat in 3:
			var start := face.position + Vector2(3, 5 + slat * 6)
			board.draw_line(start, start + Vector2(face.size.x - 6, 0), tint, 1.25, true)
	if active and scene in [&"school", &"pigeon", &"bakery"]:
		var shift := Vector2(sin(time * 2.0 + index) * 5.0, -17.0 - 4.0 * sin(time * 2.8))
		board.draw_circle(at + shift, 2.8, GLOW, true, -1.0, true)
