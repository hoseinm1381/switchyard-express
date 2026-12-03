class_name CosmeticPreview
extends Control

var item: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(314, 185)


func _draw() -> void:
	var floor_y := size.y * 0.73
	var middle := size.x * 0.5
	var hue: Color = item.get("color", DeskStyle.BRASS)
	var group: int = item.get("group", -1)
	var marker: int = item.get("mark", 0)
	draw_style_box(DeskStyle.box(Color("#35594d"), Color("#71846a"), 11), Rect2(Vector2.ZERO, size))
	for stripe in range(18):
		var x := 12 + stripe * maxf(14, (size.x - 24) / 18)
		draw_line(Vector2(x, floor_y - 13), Vector2(x - 6, floor_y + 13), Color("#534b3d"), 5, true)
	draw_line(Vector2(12, floor_y - 7), Vector2(size.x - 12, floor_y - 7), DeskStyle.MIST, 3, true)
	draw_line(Vector2(12, floor_y + 7), Vector2(size.x - 12, floor_y + 7), DeskStyle.MIST, 3, true)
	var engine := Vector2(middle + 46, floor_y + 3)
	if group == 3:
		_station(Vector2(middle, floor_y - 11), hue, marker)
	elif group == 2:
		_signal(Vector2(middle - 12, floor_y - 16), hue, marker)
	elif group == 5:
		_hat(Vector2(middle, floor_y - 74), hue, marker)
	else:
		RollingStock.draw_part(self, engine - Vector2(93, 0), "mail", 0, true, 2.65,
			RollingStock.livery(item) if group == 1 else Color.WHITE)
		RollingStock.draw_part(self, engine, "mail", 0, false, 2.65,
			RollingStock.livery(item) if group == 0 else Color.WHITE)
		if group == 4:
			for i in range(8):
				var offset := Vector2(46 - i * 12, -56 - i * 5 + sin(i * 1.7 + marker) * 9)
				if marker % 2 == 0:
					draw_circle(engine + offset, 4 + i % 3, Color(hue, 0.83), true, -1.0, true)
				else:
					draw_line(engine + offset - Vector2(4, 0), engine + offset + Vector2(4, 0), hue, 2)
					draw_line(engine + offset - Vector2(0, 4), engine + offset + Vector2(0, 4), hue, 2)


func _station(at: Vector2, color: Color, marker: int) -> void:
	draw_rect(Rect2(at - Vector2(65, 57), Vector2(130, 54)), DeskStyle.PAGE)
	draw_colored_polygon(PackedVector2Array([at - Vector2(77, 53), at - Vector2(48, 91),
		at + Vector2(49, -91), at + Vector2(78, -53)]), color)
	draw_line(at + Vector2(-48, -91), at + Vector2(49, -91), color.lightened(0.4), 4, true)
	for slot in range(3 + marker % 4):
		draw_rect(Rect2(at - Vector2(50 - slot * (17 + marker % 4), 45), Vector2(12, 17)), DeskStyle.PANEL)
	DepotTrim.decorate(self, at - Vector2(0, 5), marker, color, 1.65)


func _signal(at: Vector2, color: Color, marker: int) -> void:
	draw_rect(Rect2(at - Vector2(6, 88), Vector2(12, 88)), color.darkened(0.3))
	draw_style_box(DeskStyle.box(color, DeskStyle.INK, 6 + marker % 6), Rect2(at - Vector2(22, 86), Vector2(44, 43)))
	draw_circle(at + Vector2(0, -63), 13, DeskStyle.PANEL, true, -1, true)
	draw_polyline(PackedVector2Array([at + Vector2(-5, -69), at + Vector2(3, -63), at + Vector2(-5, -57)]),
		DeskStyle.PALE, 3, true)
	draw_line(at + Vector2(3, -74), at + Vector2(marker * 3, -79), color.lightened(0.6), 3, true)


func _hat(at: Vector2, color: Color, marker: int) -> void:
	draw_circle(at + Vector2(-24, 0), 22, Color("#bd7752"), true, -1, true)
	draw_circle(at + Vector2(24, 0), 22, Color("#bd7752"), true, -1, true)
	draw_circle(at + Vector2(0, 13), 37, Color("#e5af79"), true, -1, true)
	for x in [-13, 13]:
		draw_circle(at + Vector2(x, 12), 3, DeskStyle.INK)
	draw_circle(at + Vector2(0, 26), 4, DeskStyle.INK)
	draw_style_box(DeskStyle.box(color, DeskStyle.INK, 4 + marker * 2), \
		Rect2(at - Vector2(32, 43 + marker), Vector2(64, 41 + marker)))
	draw_line(at + Vector2(-38, -4), at + Vector2(38, -4), color.darkened(0.35), 7, true)
	draw_circle(at + Vector2(0, -22), 5 + marker % 3, DeskStyle.GOLD, true, -1, true)
