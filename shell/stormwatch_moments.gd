extends RefCounted

const ATLAS := preload("res://art/stormwatch_moments.png")
const CELL := Vector2(54, 56)
const SPAN := "E/H"
const RIVER := [Vector2(354, 16), Vector2(405, 124), Vector2(356, 244), Vector2(415, 356), Vector2(437, 484)]
const CLOSING_SECONDS := {&"storm_fire": 2.7, &"storm_school": 3.0}

var medicine_calls := 0
var hydrant_calls := 0
var workshop_safe := false
var runaway_saved := false
var school_expected := 0
var school_home := 0
var archive_safe := false
var finish_age := -1.0
var finish_seconds := 0.0


func _init(data: Dictionary) -> void:
	if data.get("setpiece") == &"storm_school":
		for spec: Dictionary in data["trains"]:
			if spec["kind"] == "passenger" and spec["calls"] == PackedStringArray(["U", "M"]):
				school_expected += 1


func arrived(scene: StringName, train: RailTrain, station: String, final_call: bool) -> void:
	match scene:
		&"storm_clinic":
			if final_call and station == "M" and train.kind == "rescue":
				medicine_calls += 1
		&"storm_fire":
			if train.kind == "rescue" and station == "U" and not final_call:
				hydrant_calls += 1
			elif train.kind == "rescue" and station == "M" and final_call:
				workshop_safe = true
		&"storm_runaway":
			if train.kind == "runaway" and final_call and train.intervention:
				runaway_saved = true
		&"storm_school":
			if final_call and station == "M" and train.kind == "passenger" and train.calls == PackedStringArray(["U", "M"]):
				school_home += 1
		&"storm_crossing":
			if final_call and station == "U" and train.cargo == "storm_survey":
				archive_safe = true


func begin_closing(scene: StringName) -> float:
	finish_seconds = CLOSING_SECONDS.get(scene, 0.0)
	if finish_seconds > 0.0:
		finish_age = 0.0
	return finish_seconds


func advance(delta: float) -> bool:
	if finish_age < 0.0:
		return false
	finish_age = minf(finish_seconds, finish_age + delta)
	return finish_age < finish_seconds


func terrain(target: CanvasItem, model: RailDispatch, scene: StringName, motion: bool) -> void:
	var level := 0.0
	if scene == &"storm_crossing":
		level = smoothstep(13.0, 39.0, model.time)
	elif scene == &"storm_flood":
		level = smoothstep(3.0, 11.0, model.time) * (1.0 - smoothstep(27.0, 38.0, model.time))
	var river := PackedVector2Array(RIVER)
	target.draw_polyline(river, Color("#6b7c70"), 75.0 + level * 37.0, true)
	target.draw_polyline(river, Color("#3b676e"), 65.0 + level * 37.0, true)
	target.draw_polyline(river, Color("#57888a"), 34.0 + level * 41.0, true)
	for i in range(11):
		var y := 24.0 + i * 44
		var x := _river_x(y)
		var drift := sin(model.time * 2.6 + float(i)) * 8.0 if motion else 0.0
		target.draw_line(Vector2(x - 20 + drift, y), Vector2(x + 16 + drift, y - 4.0),
			Color("#b4d7cd72"), 1.9, true)
	if scene == &"storm_flood":
		for block: String in ["D/G", "E/I"]:
			if model.closure(block) == &"flood":
				var ends := block.split("/")
				var a := model.graph.points[ends[0]]
				var b := model.graph.points[ends[1]]
				target.draw_line(a.lerp(b, 0.28), a.lerp(b, 0.81), Color("#64a1a1"), 31.0, true)


func props(target: CanvasItem, model: RailDispatch, scene: StringName, motion: bool) -> void:
	match scene:
		&"storm_flood", &"storm_crossing":
			_sprite(target, Vector2(419, 275), 0, 1.10)
			if archive_safe:
				_sprite(target, model.graph.points["U"] + Vector2(-56, 62), 7, 1.41)
		&"storm_clinic":
			var clinic := model.graph.points["M"] + Vector2(-55, 74)
			if medicine_calls > 0:
				target.draw_circle(clinic - Vector2(0, 22), 18.0, Color("#dee8ae33"), true, -1, true)
			_sprite(target, clinic, 1, 1.32)
		&"storm_fire":
			_workshop(target, model, motion)
		&"storm_blackout":
			for node: String in ["D", "M"]:
				var at := model.graph.points[node] + Vector2(45, -10)
				target.draw_circle(at - Vector2(0, 34), 19, Color("#efbc694b"), true, -1, true)
				_sprite(target, at, 4, 1.19)
		&"storm_school":
			var home := model.graph.points["M"] + Vector2(-61, 79)
			_families(target, home, motion, finish_age >= 0.0)
		&"storm_convoy":
			for block: String in ["G/U", "E/H"]:
				var ends := block.split("/")
				var at := model.graph.points[ends[0]].lerp(model.graph.points[ends[1]], 0.52) + Vector2(-19, 32)
				target.draw_rect(Rect2(at - Vector2(4, 10), Vector2(8, 15)), Color("#293f40"))
				target.draw_circle(at - Vector2(0, 8), 3.3, Color("#a8dbb1") if model.restored.has(block)
					else Color("#f1ad75"), true, -1, true)


func structure(target: CanvasItem, a: Vector2, b: Vector2, closed: bool) -> void:
	var west := a.lerp(b, 0.20)
	var east := a.lerp(b, 0.81)
	target.draw_line(west + Vector2(0, 8), east + Vector2(0, 8), Color("#364d51"), 27, true)
	target.draw_line(west + Vector2(0, 16), east + Vector2(0, 16), Color("#a2a99a"), 3, true)
	for i in range(6):
		var pier := west.lerp(east, float(i) / 5.0)
		target.draw_line(pier + Vector2(0, 10), pier + Vector2(0, 27), Color("#3a5559"), 8, true)
		if i == 0 or i == 5:
			target.draw_circle(pier + Vector2(0, 28), 5.0,
				Color("#e39d7f") if closed else Color("#bcd4a6"), true, -1, true)


func brake_zone(target: CanvasItem, model: RailDispatch) -> void:
	var start := model.graph.points["D"]
	var finish := model.graph.points["L"]
	var begin := start.lerp(finish, RailDispatch.RUNAWAY_BRAKE_MARK)
	var stop := start.lerp(finish, 0.97)
	var normal := (finish - start).normalized().orthogonal()
	var train := next_priority(model, "runaway")
	var ready := train != null and model.runaway_in_brake_zone(train) and model.next_stop <= model.time
	var color := Color("#7ce2a6") if ready else Color("#e7bf80")
	for side in [-1.0, 1.0]:
		target.draw_line(begin + normal * side * 13.0, stop + normal * side * 13.0, color, 2.5, true)
	target.draw_line(begin - normal * 16.0, begin + normal * 16.0, color, 3.6, true)


func status(model: RailDispatch, scene: StringName) -> String:
	match scene:
		&"storm_flood":
			var blocked := int(model.closure("D/G") == &"flood") + int(model.closure("E/I") == &"flood")
			return Strap.ui("ui.rain_flooded").format({"count": Strap.number(blocked)})
		&"storm_clinic":
			var rescue := next_priority(model, "rescue")
			if rescue != null:
				var clock := seconds(maxf(0.0, rescue.deadline - model.time + (28.0 if model.relaxed else 0.0)))
				return Strap.ui("ui.clinic_priority").format({"service": Strap.number(int(rescue.service), 2), "time": clock})
		&"storm_fire":
			if workshop_safe:
				return Strap.ui("ui.workshop_safe")
			return Strap.ui("ui.workshop_water_filled" if hydrant_calls > 0 else "ui.workshop_needs_water")
		&"storm_blackout":
			return Strap.ui("ui.lanterns_backup" if model.closure("H/M") == &"power" else "ui.lanterns_manual")
		&"storm_runaway":
			if runaway_saved:
				return Strap.ui("ui.runaway_secured")
			var freight := next_priority(model, "runaway")
			if freight != null:
				if freight.intervention:
					return Strap.ui("ui.runaway_braking")
				if model.runaway_in_brake_zone(freight) and model.next_stop <= model.time:
					return Strap.ui("ui.brake_now")
			return Strap.ui("ui.runaway_marked_siding")
		&"storm_convoy":
			return Strap.ui("ui.storm_repairs").format({"done": Strap.number(model.repairs), "total": Strap.number(2)})
		&"storm_school":
			return Strap.ui("ui.school_home").format({"done": Strap.number(school_home), "total": Strap.number(school_expected)})
		&"storm_crossing":
			if model.closure(SPAN) == &"bridge":
				return Strap.ui("ui.storm_bridge_closed").format({"time": seconds(model.reopening_in(model.hazards[SPAN][0]))})
			var close_at: float = model.hazards[SPAN][0]["start"]
			if model.time < close_at:
				return Strap.ui("ui.storm_bridge_closes").format({"time": seconds(close_at - model.time)})
			return Strap.ui("ui.storm_bridge_clear")
	return ""


static func seconds(value: float) -> String:
	return Strap.ui("ui.short_seconds") % Strap.number(ceili(value))


func _workshop(target: CanvasItem, model: RailDispatch, motion: bool) -> void:
	var hydrant := model.graph.points["U"] + Vector2(-46, 55)
	var workshop := model.graph.points["M"] + Vector2(-73, 77)
	_sprite(target, hydrant, 2, 1.32)
	_sprite(target, workshop, 3, 1.57)
	if not workshop_safe:
		for i in range(5):
			var drift := fposmod(model.time * 0.45 + 0.20 * i, 1.0) if motion else 0.8 - i * 0.16
			var center := workshop + Vector2(15.0 + drift * 15.0, -58.0 - drift * 23.0)
			target.draw_circle(center, 4.0 + drift * 8.0, Color(0.69, 0.53, 0.49, (1.0 - drift) * 0.63), true, -1, true)
	else:
		target.draw_rect(Rect2(workshop + Vector2(-27, -28), Vector2(11, 7)), Color("#68d3b1"))
		target.draw_rect(Rect2(workshop + Vector2(15, -28), Vector2(11, 7)), Color("#68d3b1"))
	if hydrant_calls > 0 and not workshop_safe:
		for i in range(4):
			target.draw_circle(hydrant + Vector2(12 + 3 * i, -17 - 5.0 * sin(0.7 * i)), 1.4,
				Color("#bbdff0"), true, -1, true)
	if finish_age >= 0.0:
		_families(target, workshop + Vector2(12, 47), motion, true)


func _families(target: CanvasItem, at: Vector2, motion: bool, celebrating: bool) -> void:
	for i in range(3 if celebrating else 2):
		var jump := absf(sin(finish_age * 6.0 + i * 1.2)) * 7.0 if celebrating and motion else 0.0
		_sprite(target, at + Vector2((i - 1) * 46, (i % 2) * 8 - jump), 6 if celebrating else 5, 0.86)


static func _river_x(y: float) -> float:
	for i in range(1, RIVER.size()):
		var a: Vector2 = RIVER[i - 1]
		var b: Vector2 = RIVER[i]
		if y <= b.y:
			return lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
	return 437.0


static func next_priority(model: RailDispatch, kind: String) -> RailTrain:
	for train: RailTrain in model.running:
		if train.kind == kind:
			return train
	for train: RailTrain in model.pending:
		if train.kind == kind:
			return train
	return null


static func _sprite(target: CanvasItem, at: Vector2, frame: int, stretch: float) -> void:
	var size := CELL * stretch
	target.draw_texture_rect_region(ATLAS, Rect2(at - size * Vector2(0.5, 0.93), size),
		Rect2(Vector2(CELL.x * frame, 0), CELL))
