extends Control

var group := 0
var enamel := DeskStyle.BRASS


func configure(category: int, tint: Color, extent: Vector2) -> void:
	group = category
	enamel = tint
	custom_minimum_size = extent
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var unit := minf(size.x, size.y) / 44.0
	draw_set_transform(size * 0.5 - Vector2(22, 22) * unit, 0, Vector2.ONE * unit)
	var dark := Color("#122423")
	var light := enamel.lerp(DeskStyle.PALE, 0.42)
	var brass := DeskStyle.BRASS
	draw_circle(Vector2(22, 22), 20, Color("#142724"), true, -1.0, true)
	draw_arc(Vector2(22, 22), 19, 0, TAU, 36, enamel.darkened(0.16), 1.1, true)
	match group:
		0, 1:
			draw_line(Vector2(6, 32), Vector2(38, 32), brass, 1.3, true)
			draw_rect(Rect2(9, 26, 27, 3), light)
			if group == 0:
				draw_rect(Rect2(10, 17, 15, 10), enamel)
				draw_rect(Rect2(25, 13, 10, 14), enamel)
				draw_rect(Rect2(12, 12, 4, 7), brass)
				draw_rect(Rect2(27, 16, 5, 5), dark)
				draw_circle(Vector2(9.5, 20), 2.9, light, true, -1, true)
				draw_line(Vector2(24, 13), Vector2(36, 13), light, 2, true)
			else:
				draw_rect(Rect2(10, 15, 25, 12), enamel)
				draw_line(Vector2(9, 15), Vector2(36, 15), light, 2, true)
				for x in [12, 20, 28]:
					draw_rect(Rect2(x, 18, 5, 4), dark)
			for wheel in [Vector2(15, 29), Vector2(30, 29)]:
				draw_circle(wheel, 3.7, dark, true, -1, true)
				draw_circle(wheel, 1.8, brass, true, -1, true)
		2:
			draw_rect(Rect2(20, 11, 4, 21), brass)
			draw_rect(Rect2(15, 31, 14, 3), light)
			draw_line(Vector2(21, 15), Vector2(33, 11), enamel, 7, true)
			draw_line(Vector2(26, 13), Vector2(30, 12), light, 2.4, true)
			draw_circle(Vector2(18, 18), 3.6, light, true, -1, true)
		3:
			draw_rect(Rect2(11, 22, 21, 10), enamel)
			draw_colored_polygon(PackedVector2Array([Vector2(7, 23), Vector2(22, 11), Vector2(37, 23)]), light)
			draw_rect(Rect2(20, 24, 5, 8), dark)
			draw_rect(Rect2(13, 25, 4, 4), brass)
			draw_rect(Rect2(27, 25, 4, 4), brass)
			draw_line(Vector2(8, 33), Vector2(36, 33), brass, 1.4)
		4:
			draw_arc(Vector2(17, 26), 5.4, 0, TAU, 20, brass, 2.6, true)
			draw_line(Vector2(20, 22), Vector2(29, 17), light, 5, true)
			for i in range(3):
				draw_line(Vector2(30, 15), Vector2(32 + i * 2, 8.5 + i * 4), enamel, 1.6, true)
		5:
			draw_colored_polygon(PackedVector2Array([Vector2(13, 26), Vector2(14, 14), Vector2(30, 14),
				Vector2(33, 26)]), enamel)
			draw_line(Vector2(13, 23), Vector2(32, 23), brass, 3, true)
			draw_line(Vector2(10, 28), Vector2(36, 28), light, 3, true)
			draw_circle(Vector2(23, 21), 2.5, light, true, -1, true)

