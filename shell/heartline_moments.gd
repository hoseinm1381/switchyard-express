extends RefCounted

const ATLAS := preload("res://art/heartline_moments.png")
const CELL := Vector2(60, 60)
const STOPS := ["U", "M", "L"]
const CLOSING_SECONDS := {&"heartline_reunion": 3.0, &"heartline_finale": 2.8}
const FIREWORK := [Color("#edbf78"), Color("#eca288"), Color("#c2d6a1"), Color("#a9d2ce")]

var powered: Dictionary[String, bool] = {}
var stamps: Dictionary[String, bool] = {}
var midnight_calls: Array[String] = []
var supplies_arrived := false
var wren_arrived := false
var survey_arrived := false
var inspection_arrived := false
var finish_age := -1.0
var finish_length := 0.0


func arrived(scene: StringName, train: RailTrain, station: String, final_call: bool) -> void:
	match scene:
		&"heartline_survey":
			survey_arrived = survey_arrived or (final_call and train.cargo == "caretaker_survey")
		&"heartline_power":
			if train.service == "01" and train.can_repair():
				powered[station] = true
		&"heartline_post":
			if is_coded(train):
				stamps[station] = true
		&"heartline_reunion":
			if final_call and station == "U":
				supplies_arrived = supplies_arrived or train.cargo == "far_hearth_aid"
				wren_arrived = wren_arrived or train.cargo == "aunt_wren_passenger"
		&"heartline_inspection":
			inspection_arrived = inspection_arrived or (final_call and train.cargo == "slate_inspection_case")
		&"heartline_midnight":
			if train.service == "01" and train.kind == "midnight":
				midnight_calls.append(station)


static func is_coded(train: RailTrain) -> bool:
	return train.kind in ["mail", "express"] and train.calls == PackedStringArray(["U", "M"])


func begin_closing(scene: StringName) -> float:
	finish_length = CLOSING_SECONDS.get(scene, 0.0)
	if finish_length > 0.0:
		finish_age = 0.0
	return finish_length


func advance(delta: float) -> bool:
	if finish_age < 0.0:
		return false
	finish_age = minf(finish_length, finish_age + delta)
	return finish_age < finish_length


func terrain(target: CanvasItem, model: RailDispatch, scene: StringName) -> void:
	var dawn := Color("#b5b48139")
	if model.data.get("night", false):
		dawn = Color("#9a9ab02b")
	for i in range(5):
		var x := 58.0 + i * 153.0
		var y := 68.0 + float(i % 2) * 51.0
		target.draw_colored_polygon(PackedVector2Array([Vector2(x - 31, y + 49), Vector2(x + 29, y + 10),
			Vector2(x + 75, y + 37), Vector2(x + 111, y + 57)]), dawn)
	if scene == &"heartline_storm" and model.closure("E/H") == &"flood":
		var a := model.graph.points["E"]
		var b := model.graph.points["H"]
		target.draw_line(a.lerp(b, 0.20), a.lerp(b, 0.90), Color("#579291"), 44.0, true)


func props(target: CanvasItem, model: RailDispatch, scene: StringName, motion: bool) -> void:
	match scene:
		&"heartline_survey":
			for node: String in ["U", "M"]:
				var at := model.graph.points[node] + Vector2(-59, 68)
				_sprite(target, at, 0, 1.15)
				if survey_arrived and node == "M":
					_sprite(target, at + Vector2(-54, -3), 4, 1.10)
		&"heartline_power":
			for node: String in STOPS:
				_lamp(target, model.graph.points[node] + Vector2(49, -4), powered.has(node))
		&"heartline_post":
			for node: String in STOPS:
				var counter := model.graph.points[node] + Vector2(-47, 67)
				_sprite(target, counter, 4 if stamps.has(node) else 3, 1.10)
		&"heartline_reunion":
			var phase := fposmod(model.time, 2.5)
			var blink := not motion or phase < 0.23 or (phase > 0.38 and phase < 0.62)
			_lamp(target, model.graph.points["U"] + Vector2(43, -5), blink or wren_arrived)
			if finish_age >= 0.0:
				_reunite(target, model, motion)
			elif supplies_arrived:
				var at := model.graph.points["U"] + Vector2(-56, 67)
				_sprite(target, at, 6, 1.12)
				if wren_arrived:
					_sprite(target, at + Vector2(-39, 3), 5, 1.12)
		&"heartline_inspection":
			if inspection_arrived:
				_sprite(target, model.graph.points["U"] + Vector2(-55, 68), 7, 1.26)
		&"heartline_midnight":
			for node: String in STOPS:
				_lamp(target, model.graph.points[node] + Vector2(49, -8), node in midnight_calls)
		&"heartline_finale":
			_festival(target, model, motion)


func status(model: RailDispatch, scene: StringName) -> String:
	match scene:
		&"heartline_survey":
			if survey_arrived:
				return Strap.ui("ui.heartline_survey_arrived")
			return Strap.ui("ui.heartline_survey_progress").format({"done": Strap.number(model.repairs), "total": Strap.number(2)})
		&"heartline_power":
			return Strap.ui("ui.heartline_lights").format({"done": Strap.number(powered.size()), "total": Strap.number(3)})
		&"heartline_post":
			return Strap.ui("ui.heartline_post_complete" if stamps.has("M") else "ui.heartline_post_clue")
		&"heartline_reunion":
			if wren_arrived:
				return Strap.ui("ui.heartline_reunited")
			return Strap.ui("ui.heartline_aid_arrived" if supplies_arrived else "ui.heartline_waiting")
		&"heartline_inspection":
			return Strap.ui("ui.heartline_inspection_arrived" if inspection_arrived else "ui.heartline_inspection_pending")
		&"heartline_storm":
			var hazards := int(model.closure("E/H") == &"flood") + int(model.closure("G/U") == &"bridge")
			var drainage := Strap.ui("ui.window_open" if model.restored.has("E/I") else "ui.window_closed")
			return Strap.ui("ui.heartline_drainage").format({"drain": drainage, "count": Strap.number(hazards)})
		&"heartline_midnight":
			if midnight_calls.is_empty():
				return Strap.ui("ui.heartline_midnight_start")
			return Strap.ui("ui.heartline_midnight_progress").format({"station": Strap.station(model.data, midnight_calls.back()),
				"done": Strap.number(midnight_calls.size()), "total": Strap.number(3)})
		&"heartline_finale":
			if finish_age >= 0.0:
				return Strap.ui("ui.heartline_festival_arrived")
	return ""


func _lamp(target: CanvasItem, at: Vector2, lit: bool) -> void:
	if lit:
		target.draw_circle(at - Vector2(0, 38), 21.0, Color("#f1ca7647"), true, -1, true)
	_sprite(target, at, 2 if lit else 1, 1.16)


func _reunite(target: CanvasItem, model: RailDispatch, motion: bool) -> void:
	var at := model.graph.points["U"] + Vector2(-139, 150)
	var progress := smoothstep(0.0, 1.9, finish_age) if motion else 1.0
	var step := absf(sin(finish_age * 12.0)) * 4.0 * (1.0 - progress) if motion else 0.0
	target.draw_style_box(DeskStyle.box(Color("#294242"), Color("#bc9f70"), 15, 0, 0),
		Rect2(at - Vector2(128, 111), Vector2(256, 126)))
	target.draw_circle(at + Vector2(0, -51), 49, Color("#f7cc7b20"), true, -1, true)
	var spacing := lerpf(78, 29, progress)
	_sprite(target, at + Vector2(-spacing, -step), 5, 1.67)
	_sprite(target, at + Vector2(spacing, -step), 6, 1.67)


func _festival(target: CanvasItem, model: RailDispatch, motion: bool) -> void:
	var phase := 0
	for entry: Dictionary in model.data.get("phases", []):
		if model.time >= float(entry["at"]):
			phase += 1
	for i in range(mini(phase + 1, STOPS.size())):
		var point := model.graph.points[STOPS[i]]
		_lamp(target, point + Vector2(48, -3), true)
		if i <= phase:
			_bunting(target, point + Vector2(-101, -56))
	if finish_age >= 0.0:
		var station := model.graph.points["L"]
		for i in range(4):
			var at := station + Vector2(-185 + i * 53, -128 - (i % 2) * 43)
			var progress := clampf((finish_age - i * 0.31) / 1.45, 0.0, 1.0) if motion else 0.56
			if progress > 0.0 and progress < 1.0:
				_sparks(target, at, progress, FIREWORK[i])


func _bunting(target: CanvasItem, at: Vector2) -> void:
	target.draw_line(at, at + Vector2(98, 0), Color("#495851"), 1.5, true)
	for i in range(7):
		var pin := at + Vector2(7 + i * 14, 0)
		target.draw_colored_polygon(PackedVector2Array([pin, pin + Vector2(9, 0), pin + Vector2(4, 10)]),
			FIREWORK[i % FIREWORK.size()])


func _sparks(target: CanvasItem, at: Vector2, progress: float, tint: Color) -> void:
	for i in range(12):
		var ray := Vector2.from_angle(float(i) * TAU / 12.0)
		var position := at + ray * (10.0 + 28.0 * progress)
		target.draw_line(position, position - ray * 5.0, Color(tint, (1.0 - progress) * 0.96), 2.8, true)


static func _sprite(target: CanvasItem, at: Vector2, frame: int, stretch: float) -> void:
	var extent := CELL * stretch
	target.draw_texture_rect_region(ATLAS, Rect2(at - extent * Vector2(0.5, 0.95), extent),
		Rect2(Vector2(frame * CELL.x, 0), CELL))
