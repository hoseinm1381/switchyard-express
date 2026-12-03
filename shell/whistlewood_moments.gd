extends RefCounted

const DUCKS := preload("res://art/duck_parade.png")
const CAST := preload("res://art/whistlewood_moments.png")
const Market := preload("res://shell/night_market.gd")
const CAST_CELL := Vector2(40, 34)
const FINISH_SECONDS := {&"bakery": 2.2, &"sleepy": 1.9, &"bellflower": 2.7}
const CUE_SECONDS := {&"whistle": 1.25, &"bakery": 2.2, &"sleepy": 1.9, &"bellflower": 2.7, &"postbag": 2.0}
const BUNTING := [Color("#edb469"), Color("#de877e"), Color("#a3c2a3"), Color("#aba4cf"), Color("#93c2d1")]

var cue: StringName
var at := Vector2.ZERO
var age := 0.0
var photo_found := false
var awake := false


func play(name: StringName, point: Vector2) -> void:
	cue = name
	at = point
	age = 0.0
	photo_found = photo_found or name == &"postbag"
	awake = awake or name == &"sleepy"


func advance(delta: float) -> bool:
	age += delta
	if age < CUE_SECONDS.get(cue, 0.0):
		return true
	cue = &""
	return false


func draw(board: DispatchBoard, model: RailDispatch, motion: bool) -> void:
	var target: CanvasItem = board
	var scene: StringName = model.data.get("setpiece", &"")
	match scene:
		&"sleepy":
			var delivered := model.feature_visits.has("01/M")
			var frame := 2 if awake or delivered else (int(board.ambient_age * 1.6) % 2 if motion else 0)
			if motion and ((awake and age >= 0.27) or (delivered and model.time - model.feature_visits["01/M"] >= 0.27)):
				frame = 3
			_cast(target, model.graph.points["M"] + Vector2(-62, -11), frame, 1.12)
		&"ducks":
			_ducks(board)
		&"bellflower":
			_crowd(target, model.graph.points["U"], board.ambient_age, motion)
		&"postbag":
			if photo_found:
				var rise := 10 * smoothstep(0.0, 0.56, age) if motion and cue == &"postbag" else 10.0
				_cast(target, model.graph.points["M"] + Vector2(-47, -rise - 8), 4, 1.22)
	if cue == &"whistle":
		_whistle(target, motion)
	elif cue == &"bakery":
		_flour(target, motion)
	elif cue == &"bellflower":
		_balloons(target, motion)


static func _cast(target: CanvasItem, center: Vector2, frame: int, scale: float) -> void:
	var extent := CAST_CELL * scale
	target.draw_texture_rect_region(CAST, Rect2(center - extent * Vector2(0.5, 1), extent),
		Rect2(Vector2(frame * CAST_CELL.x, 0), CAST_CELL))


static func _ducks(board: DispatchBoard) -> void:
	var track := board.duck_activity.track
	if track.is_empty():
		return
	var model := board.model
	var ends := track.split("/")
	var from: Vector2 = model.graph.points[ends[0]]
	var to: Vector2 = model.graph.points[ends[1]]
	var along := (from - to).normalized()
	var across := (-along).orthogonal()
	var passage := model.duck_parade(track)
	var closed := model.closure(track) == &"ducks"
	var strength := board.bank_wander(closed)
	var preparing := board.flock_preparing()
	for duck in RailDispatch.DUCK_COUNT:
		var pose := board.duck_activity.pose(duck, passage, closed, strength, board.ambient_age,
			board.preparation_age, preparing, board.motion)
		var point := from.lerp(to, 0.5) + across * pose.x + along * pose.y
		var clock := model.time if closed and not preparing else board.ambient_age
		var frame := (int(clock * 9.0) + duck) % 4 if pose.w > 0.12 else 0
		var facing := across * cos(pose.z) + along * sin(pose.z)
		var extent := Vector2(25, 27)
		var origin := point - Vector2(12, 21)
		if facing.x < -0.05:
			origin.x += extent.x
			extent.x = -extent.x
		board.draw_texture_rect_region(DUCKS, Rect2(origin, extent),
			Rect2(Vector2(frame * 14, duck * 16), Vector2(14, 16)))


static func _crowd(target: CanvasItem, station: Vector2, time: float, motion: bool) -> void:
	for i in 6:
		var center := station + Vector2(-83 + i * 18, 54 + i % 2 * 7)
		Market.draw_visitor(target, center, Vector2(7.5, 3.2), time if motion else 0.0, i, motion)


func _whistle(target: CanvasItem, motion: bool) -> void:
	var center := at + Vector2(6, -61)
	for ring in range(3):
		var phase := clampf(age * 1.15 - ring * 0.15, 0.0, 1.0) if motion else 0.30
		if phase > 0.0:
			var offset := 9.0 + (21.0 + ring * 6) * phase
			target.draw_arc(center, offset, -PI * 0.90, -PI * 0.08, 22,
				Color(DeskStyle.GOLD, (1.0 - phase) * 0.92), 2.8, true)


func _flour(target: CanvasItem, motion: bool) -> void:
	for puff in range(14):
		var drift := clampf(age * 0.51 - (puff % 5) * 0.065, 0.0, 1.0) if motion else 0.44
		var direction := Vector2.from_angle(-PI * (0.22 + puff / 25.0))
		var center := at + Vector2(-8, -48) + direction * (12.0 + 84.0 * drift)
		var radius := 8.0 + drift * 13.0 + (puff % 4) * 2
		var alpha := (1.0 - drift) * 0.86
		target.draw_circle(center, radius, Color(Color("#f3d8a6"), alpha), true, -1, true)
		target.draw_circle(center - Vector2(2, 4), radius * 0.72, Color(Color("#fff5de"), alpha), true, -1, true)


func _balloons(target: CanvasItem, motion: bool) -> void:
	for i in range(13):
		var rise := minf(age, 2.7) if motion else 0.88
		var percent := minf(1.0, rise / 2.6)
		var point := at + Vector2(-134 + i * 12 + sin(rise * 3.2 + i) * (6 if motion else 0),
			-13 - (i % 4) * 14 - percent * (76 + (i % 5) * 16))
		point.y = maxf(point.y, 12.0)
		var color: Color = BUNTING[i % BUNTING.size()]
		target.draw_polyline(PackedVector2Array([point + Vector2(0, 5), point + Vector2(2, 13), point + Vector2(-2, 21)]),
			DeskStyle.PALE, 1.0, true)
		target.draw_circle(point, 7.1 + i % 3, color, true, -1, true)
		target.draw_circle(point - Vector2(2, 2), 2.1, color.lightened(0.42), true, -1, true)
