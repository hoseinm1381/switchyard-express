extends Control

var tint := DeskStyle.BRASS


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 9
	resized.connect(queue_redraw)


func _draw() -> void:
	var center := size * 0.5
	var faded := Color(tint, 0.53)
	for y: float in [center.y - 2.0, center.y + 2.0]:
		draw_line(Vector2(0.0, y), Vector2(center.x - 9.0, y), faded, 1.0, true)
		draw_line(Vector2(center.x + 9.0, y), Vector2(size.x, y), faded, 1.0, true)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-5, 0), center + Vector2(0, -4),
		center + Vector2(5, 0), center + Vector2(0, 4)]), tint)
