class_name DepotTrim
extends RefCounted


static func decorate(target: CanvasItem, origin: Vector2, variant: int, tint: Color, unit: float) -> void:
	var brown := Color("#5b3a30")
	var leaves := Color("#90aa62")
	match variant:
		0:
			_planter(target, origin + Vector2(-21, 2) * unit, tint, unit)
			_planter(target, origin + Vector2(20, 2) * unit, tint, unit)
		1:
			for i in range(4):
				var at := origin + Vector2(-26 + i * 17, -32 + (i % 2) * 3) * unit
				target.draw_line(at - Vector2.UP * -5 * unit, at, brown, 1.4 * unit)
				target.draw_circle(at, 3.7 * unit, tint.lightened(0.25), true, -1, true)
		2:
			for i in range(6):
				var at := origin + Vector2(-37 + i * 14, -37 + i % 2 * 4) * unit
				target.draw_colored_polygon(PackedVector2Array([at - Vector2(4, 0) * unit, at + Vector2(5, 0) * unit,
					at + Vector2(0, 8) * unit]), tint if i % 2 else DeskStyle.GOLD)
		3:
			var at := origin + Vector2(0, -32) * unit
			target.draw_circle(at, 8 * unit, brown, true, -1, true)
			target.draw_circle(at, 6 * unit, DeskStyle.PALE, true, -1, true)
			target.draw_polyline(PackedVector2Array([at + Vector2(0, -4) * unit, at, at + Vector2(3, 1) * unit]), brown, 1.4 * unit)
		4:
			for i in range(5):
				var at := origin + Vector2(-44 + i * 7, 0) * unit
				target.draw_circle(at, 4 * unit, leaves, true, -1, true)
				target.draw_circle(at - Vector2(0, 4) * unit, 3.5 * unit, tint)
		5:
			for i in range(9):
				var at := origin + Vector2(-31 + i * 7, -39 - (i % 3) * 2) * unit
				target.draw_circle(at, (3.4 + i % 3) * unit, Color("#d7edef"), true, -1, true)
		6:
			var at := origin + Vector2(18, -35) * unit
			target.draw_circle(at, 8.5 * unit, tint, true, -1, true)
			target.draw_circle(at, 4.5 * unit, brown, true, -1, true)
			for i in range(8):
				var point := Vector2.from_angle(TAU * i / 8.0)
				target.draw_line(at + point * 5.8 * unit, at + point * 11.5 * unit, DeskStyle.GOLD, 2.5 * unit)
		7:
			for i in range(3):
				var at := origin + Vector2(-28 + i * 12, 4) * unit
				target.draw_arc(at - Vector2(0, 7) * unit, 4 * unit, PI, TAU, 10, brown, unit)
				target.draw_circle(at, 5 * unit, tint, true, -1, true)
		8:
			for i in range(3):
				var at := origin + Vector2(18 + i * 9, 1) * unit
				target.draw_style_box(DeskStyle.box(tint.lightened(0.16), brown, 3, 0, 0),
					Rect2(at - Vector2(4, 7) * unit, Vector2(9, 13) * unit))
				target.draw_line(at - Vector2(3, 0) * unit, at + Vector2(4, 0) * unit, brown, unit)
		9:
			var at := origin + Vector2(0, -20) * unit
			target.draw_arc(at, 22 * unit, PI, TAU, 22, tint.lightened(0.2), 4 * unit, true)
			for side in [-1, 1]:
				target.draw_line(at + Vector2(side * 22, 0) * unit, at + Vector2(side * 22, 23) * unit, tint, 4 * unit)


static func _planter(target: CanvasItem, at: Vector2, color: Color, unit: float) -> void:
	target.draw_rect(Rect2(at - Vector2(8, 2) * unit, Vector2(16, 6) * unit), Color("#9a6348"))
	for index in range(3):
		target.draw_circle(at + Vector2(-6 + index * 6, -3) * unit, 3.2 * unit, color.lightened(index * 0.12), true, -1, true)
