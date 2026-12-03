extends RefCounted

const Walk := preload("res://shell/platform_walk.gd")
const SPRITES := preload("res://art/night_market.png")
const CELL := Vector2(42, 30)
const COURTS := [Rect2(496, 130, 162, 69), Rect2(512, 278, 153, 71)]
const WALK_SECONDS := 0.48


static func occupies(point: Vector2) -> bool:
	for court: Rect2 in COURTS:
		if court.grow(10).has_point(point):
			return true
	return false


static func draw(target: CanvasItem, elapsed: float, motion: bool) -> void:
	var time := elapsed if motion else 0.0
	for index in range(COURTS.size()):
		var court: Rect2 = COURTS[index]
		var origin := court.position
		target.draw_style_box(DeskStyle.box(Color("#6d6250"), Color("#988368"), 9, 0, 0), court)
		for stone in range(8):
			var at := origin + Vector2(11 + stone * 18, 39 + stone % 3 * 8)
			target.draw_line(at, at + Vector2(8, 0), Color("#a289655f"), 1)
		for stall in range(2):
			var variant := (index + stall) % 2
			var at := origin + Vector2(13 + stall * (82 - index * 5), 2 + variant * 4)
			target.draw_texture_rect_region(SPRITES, Rect2(at, CELL * 1.14),
				Rect2(Vector2(variant * CELL.x, 0), CELL))
		_lanterns(target, origin + Vector2(11, 11), court.size.x - 23, time)
		for walker in 6:
			var lane := Vector2(59.0 - walker % 3 * 7.0, 7.0 + walker % 3 * 3.0)
			var center := court.get_center() + Vector2(0, 15 + walker % 2 * 4)
			draw_visitor(target, center, lane, time, walker + index * 6, motion)


static func draw_visitor(target: CanvasItem, center: Vector2, span: Vector2,
		time: float, visitor: int, motion: bool) -> void:
	var pace := Walk.pace(time, visitor, span)
	var at := center + Walk.offset(time, visitor, span)
	var steps := _walk_frame(time + visitor * 0.17) if motion and pace.length() > 5.0 else 1
	var column := 2 + visitor % 2 * 4 + steps
	target.draw_circle(at, 4.8, Color(0.22, 0.16, 0.13, 0.42), true, -1, true)
	var facing := -1.0 if pace.x < 0.0 else 1.0
	target.draw_texture_rect_region(SPRITES, Rect2(at - Vector2(8 * facing, 19), Vector2(16 * facing, 20)),
		Rect2(Vector2(column * CELL.x + 13, 8), Vector2(16, 20)))


static func _walk_frame(time: float) -> int:
	var cycle := fposmod(time, WALK_SECONDS)
	var half_cycle := fposmod(cycle, WALK_SECONDS * 0.5)
	return int(cycle >= WALK_SECONDS * 0.5) * 2 + int(half_cycle >= 0.14)


static func _lanterns(target: CanvasItem, at: Vector2, span: float, time: float) -> void:
	var wire := Color("#47342f")
	target.draw_polyline(PackedVector2Array([at, at + Vector2(span * 0.5, 6), at + Vector2(span, 0)]), wire, 1.4, true)
	for index in range(5):
		var fraction := 0.1 + index * 0.2
		var lamp := at + Vector2(fraction * span, (1.0 - absf(fraction * 2.0 - 1.0)) * 6 + 6)
		var light := 0.16 + sin(time * 2.1 + index) * 0.04
		target.draw_circle(lamp, 9, Color(1.0, 0.65, 0.32, light), true, -1, true)
		target.draw_line(lamp - Vector2(0, 6), lamp, wire, 1.4, true)
		target.draw_rect(Rect2(lamp - Vector2(3, 3), Vector2(6, 7)), Color("#e5a052"))
		target.draw_rect(Rect2(lamp - Vector2(1, 2), Vector2(2, 4)), Color("#fff0ba"))
