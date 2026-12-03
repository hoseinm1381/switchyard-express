extends RefCounted

const ATLAS := preload("res://art/brassbell_moments.png")
const CELL := Vector2(56, 60)
const THROAT := ["D/E", "D/H", "F/H", "H/M"]
const SHOPS := [Vector2(112, 193), Vector2(118, 324), Vector2(347, 70),
	Vector2(362, 463), Vector2(676, 451)]
const CLOCK_AT := Vector2(757, 112)


static func terrain(target: CanvasItem) -> void:
	for at: Vector2 in SHOPS:
		target.draw_style_box(DeskStyle.box(Color("#776f60"), Color("#a89980"), 7, 0, 0),
			Rect2(at - Vector2(47, 24), Vector2(94, 33)))
		for i in range(4):
			var joint := at + Vector2(20 * i - 37, 5)
			target.draw_line(joint, joint + Vector2(14, 0), Color("#bea98a85"), 1.4)


static func occupies(point: Vector2) -> bool:
	if point.distance_to(CLOCK_AT - Vector2(0, 45)) < 45.0:
		return true
	for shop: Vector2 in SHOPS:
		if point.distance_to(shop - Vector2(0, 18)) < 39.0:
			return true
	return false


static func props(target: CanvasItem, model: RailDispatch, scene: StringName, motion: bool) -> void:
	for shop: Vector2 in SHOPS:
		_sprite(target, shop, 1, 1.2)
	var base := CLOCK_AT - CELL * 1.35 * Vector2(0.5, 0.93)
	_sprite(target, CLOCK_AT, 0, 1.35)
	var face := base + Vector2(28, 29) * 1.35
	var angle := -PI * 0.5 + TAU * (fposmod(model.time, 60.0) / 60.0 if motion else 0.3)
	target.draw_line(face, face + Vector2.from_angle(angle) * 7.6, Color("#51483c"), 1.8, true)
	target.draw_line(face, face + Vector2(-3.8, 1.4), Color("#51483c"), 1.8, true)
	target.draw_circle(face, 1.4, Color("#51483c"), true, -1, true)
	match scene:
		&"brassbell_arrival":
			_pigeons(target, model.time, motion)
		&"slate_inspection":
			_sprite(target, model.graph.points["D"] + Vector2(-47, 7), 2, 1.37)
		&"brassbell_archive":
			var desk := model.graph.points["U"] + Vector2(-64, 42)
			_sprite(target, desk, 4 if model.archive_revealed else 3, 1.52)
			if model.archive_revealed:
				var station := model.graph.points["M"] - Vector2(41, 14)
				target.draw_circle(station - Vector2(0, 14), 19, Color("#dfb46a44"), true, -1, true)
				target.draw_line(station, station - Vector2(0, 19), Color("#573f32"), 3.2, true)
				target.draw_rect(Rect2(station - Vector2(3, 22), Vector2(7, 8)), Color("#f8c37a"))


static func occupied_approaches(model: RailDispatch) -> int:
	var occupied := 0
	for block: String in THROAT:
		occupied += int(model.tracks_in_use.has(block))
	return occupied


static func express(model: RailDispatch) -> RailTrain:
	for train: RailTrain in model.running:
		if train.kind == "express" and train.deadline > 0.0:
			return train
	for train: RailTrain in model.pending:
		if train.kind == "express" and train.deadline > 0.0:
			return train
	return null


static func _pigeons(target: CanvasItem, time: float, motion: bool) -> void:
	for i in range(4):
		var phase := fposmod(time * 0.14 + 0.12 * i, 1.0) if motion else 0.5
		var at := Vector2(534 + phase * 112, 52 + sin(phase * PI) * -9 + (i % 2) * 14)
		var wing := 4.0 + sin(time * 19.0 + float(i)) * 2.5 if motion else 4.0
		target.draw_polyline(PackedVector2Array([at - Vector2(7, wing), at,
			at + Vector2(7, -wing)]), Color("#5e5663"), 2.3, true)


static func _sprite(target: CanvasItem, at: Vector2, frame: int, scale_by: float) -> void:
	var extent := CELL * scale_by
	target.draw_texture_rect_region(ATLAS, Rect2(at - extent * Vector2(0.5, 0.93), extent),
		Rect2(Vector2(frame * CELL.x, 0), CELL))
