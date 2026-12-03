extends RefCounted

const ART := preload("res://art/fogbrook_moments.png")
const CELL := Vector2(40, 34)
const BRIDGE := "G/U"
const SALUTE_POSE_ENDS := [0.24, 0.41, 0.67, 0.88]
const RIVER := [Vector2(645, 13), Vector2(615, 112), Vector2(585, 218),
	Vector2(595, 368), Vector2(628, 487)]
const LAKE := [Vector2(796, 110), Vector2(752, 143), Vector2(714, 149), Vector2(688, 166),
	Vector2(665, 181), Vector2(698, 197), Vector2(749, 202), Vector2(797, 216)]

var veil: GradientTexture2D


func _init() -> void:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color("#d3e3dcdb"), Color("#c1d6d0b2"), Color("#bcd1cc00")])
	fade.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	veil = GradientTexture2D.new()
	veil.gradient = fade
	veil.fill = GradientTexture2D.FILL_RADIAL
	veil.fill_from = Vector2(0.5, 0.5)
	veil.fill_to = Vector2(1.0, 0.5)


func terrain(target: CanvasItem, model: RailDispatch, motion: bool) -> void:
	var night: bool = model.data.get("night", false)
	if model.data.get("setpiece") == &"opening_bridge":
		var river := PackedVector2Array(RIVER)
		target.draw_polyline(river, Color("#9aaf9a"), 83, true)
		target.draw_polyline(river, Color("#427977"), 75, true)
		target.draw_polyline(river, Color("#568d8c"), 54, true)
		for i in range(9):
			var y := 35.0 + i * 51
			var x := 585 + 0.00084 * pow(y - 260, 2.0)
			var ripple := 3.0 * sin(model.time * 1.3 + i) if motion else 0.0
			target.draw_line(Vector2(x - 17, y + ripple), Vector2(x + 15, y + ripple),
				Color("#bbd7cb52"), 2, true)
		return
	var lake := PackedVector2Array(LAKE)
	target.draw_colored_polygon(lake, Color("#305656") if night else Color("#477777"))
	target.draw_polyline(lake, Color("#6e908266") if night else Color("#a5baadbb"), 4.0, true)
	for i in range(4):
		var at := Vector2(719 + i * 17, 166 + (i % 3) * 9)
		target.draw_line(at, at + Vector2(18, 0), Color("#9fc3ba77"), 1.7, true)


func mist(target: CanvasItem, time: float, motion: bool, contrast: bool) -> void:
	for i in range(7):
		var wiggle := sin(time * 0.25 + i * 0.5) * 24.0 if motion else 0.0
		var at := Vector2(clampf(112 + i * 96 + wiggle, 124, 676), 87 + (i % 3) * 145)
		var size := Vector2(200 + (i % 2) * 48, 112)
		var alpha := 0.32 if contrast else (0.48 if i % 2 == 0 else 0.66)
		target.draw_texture_rect(veil, Rect2(at - size * 0.5, size), false, Color(1, 1, 1, alpha))


func props(target: CanvasItem, model: RailDispatch, motion: bool) -> void:
	var scene: StringName = model.data.get("setpiece", &"")
	match scene:
		&"opening_bridge":
			_boat(target, model, motion)
		&"ivy":
			var restored := model.restored.has("H/U")
			var at := model.graph.points["U"] + Vector2(-63, -8)
			target.draw_circle(at - Vector2(0, 12), 16, Color("#eab75033") if restored else Color("#476b4e4e"))
			_sprite(target, at, 5 if restored else 4, 1.4)
		&"orchard":
			var at := model.graph.points["U"] + Vector2(-47, 5)
			if model.fragile_delivery_safe:
				_sprite(target, at + Vector2(0, -18), 6, 1.35)
	if model.data.get("night", false):
		for node: String in model.graph.stations:
			var lamp := model.graph.points[node] + Vector2(39, 8)
			target.draw_circle(lamp - Vector2(0, 16), 14, Color("#f8bf5435"), true, -1, true)
			target.draw_line(lamp, lamp - Vector2(0, 16), Color("#2e433d"), 3.1, true)
			target.draw_rect(Rect2(lamp - Vector2(3, 19), Vector2(6, 7)), Color("#f6c988"))


func _boat(target: CanvasItem, model: RailDispatch, motion: bool) -> void:
	if model.closure(BRIDGE) != &"bridge" or model.tracks_in_use.has(BRIDGE):
		return
	var bridge: Dictionary = model.hazards[BRIDGE][0]
	var duration: float = bridge["duration"]
	var progress := clampf(1.0 - model.reopening_in(bridge) / duration, 0.0, 1.0)
	var y := lerpf(214.0, 21.0, progress) if motion else 150.0
	var x := 585 + 0.00084 * pow(y - 260, 2.0)
	var frame := _salute_frame((progress - 0.40) * duration) if motion else 2
	_sprite(target, Vector2(x, y), frame, 1.6)


static func _salute_frame(age: float) -> int:
	for pose in range(SALUTE_POSE_ENDS.size()):
		if age < SALUTE_POSE_ENDS[pose]:
			return pose
	return 0


func _sprite(target: CanvasItem, bottom: Vector2, frame: int, stretch: float) -> void:
	var size := CELL * stretch
	target.draw_texture_rect_region(ART, Rect2(bottom - size * Vector2(0.5, 0.91), size),
		Rect2(Vector2(CELL.x * frame, 0.0), CELL))
