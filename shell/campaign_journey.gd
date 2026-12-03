class_name CampaignJourney
extends Control

signal chapter_selected(index: int)

const VALLEY := preload("res://art/campaign_valley.webp")
const SKYLINE := [0.12, 0.265, 0.421, 0.585, 0.742, 0.905]
const ALTITUDE := [0.57, 0.545, 0.425, 0.54, 0.525, 0.445]

var current := -1
var frontier := 0
var markers: Array[Button] = []


func _ready() -> void:
	custom_minimum_size.y = 134.0 if DeskStyle.compact else 382.0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	clip_contents = true
	for region in SKYLINE.size():
		var title := Strap.ui("region.%d.place" % (region + 1))
		var marker := DeskStyle.button(title, chapter_selected.emit.bind(region), region == current)
		marker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		marker.tooltip_text = title
		marker.accessibility_name = title
		marker.custom_minimum_size = Vector2.ZERO
		marker.add_theme_font_size_override("font_size", 12 if DeskStyle.compact else 16)
		if region != current:
			var paint := Color(DeskStyle.ACCENTS[region])
			var shade := Color("#312631").lerp(paint, 0.29 if region <= frontier else 0.14)
			marker.add_theme_stylebox_override("normal", DeskStyle.fitting(shade, paint.darkened(0.10), 4, 7, 4))
			marker.add_theme_stylebox_override("hover", DeskStyle.fitting(shade.lightened(0.14), DeskStyle.GOLD, 4, 7, 4))
			marker.add_theme_stylebox_override("pressed", DeskStyle.plate(Color("#70553a"), DeskStyle.GOLD, 7, 4))
		add_child(marker)
		markers.append(marker)
	resized.connect(_place_markers)
	_place_markers()


func _place_markers() -> void:
	for region in markers.size():
		var marker := markers[region]
		var width := minf(150.0, size.x * (0.14 if DeskStyle.compact else 0.145))
		marker.size = Vector2(width, 29 if DeskStyle.compact else 38)
		var at := _pin(region)
		marker.position = Vector2(clampf(at.x - marker.size.x * 0.5, 4.0, maxf(4.0, size.x - marker.size.x - 4.0)),
			at.y + (10.0 if DeskStyle.compact else 15.0))
	queue_redraw()


func _pin(region: int) -> Vector2:
	return Vector2(float(SKYLINE[region]) * size.x, float(ALTITUDE[region]) * size.y)


func _draw() -> void:
	draw_texture_rect(VALLEY, Rect2(Vector2.ZERO, size), false)
	_draw_route()
	draw_rect(Rect2(Vector2.ZERO, size).grow(-1.3), Color("#67473b"), false, 2.6)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-3.2), Color("#d5a779"), false, 1.2)
	for chapter in SKYLINE.size():
		var at := _pin(chapter)
		var tint := Color(DeskStyle.ACCENTS[chapter])
		var marker_edge := at + Vector2(0.0, 12.0 if DeskStyle.compact else 17.0)
		draw_line(at, marker_edge, Color("#182826"), 4.0, true)
		draw_line(at, marker_edge, Color("#e0b676"), 1.4, true)
		if chapter == current:
			draw_circle(at, 10.5, Color(DeskStyle.INK, 0.86), true, -1, true)
			draw_circle(at, 8.2, DeskStyle.GOLD, false, 2.0, true)
		else:
			draw_circle(at, 7.5, DeskStyle.INK, true, -1, true)
		draw_circle(at, 4.2, tint if chapter <= frontier else DeskStyle.MIST, true, -1, true)


func _draw_route() -> void:
	for chapter in SKYLINE.size() - 1:
		var start := _pin(chapter)
		var finish := _pin(chapter + 1)
		var bend := Vector2((finish.x - start.x) * 0.48, (finish.y - start.y) * 0.15 - 13.0)
		var curve := Curve2D.new()
		curve.bake_interval = 3.0
		curve.add_point(start, Vector2.ZERO, bend)
		curve.add_point(finish, Vector2(-bend.x, bend.y), Vector2.ZERO)
		var trail := curve.get_baked_points()
		draw_polyline(trail, Color("#26352dd9"), 4.0, true)
		for distance in range(8, floori(curve.get_baked_length()) - 3, 11):
			var tint := DeskStyle.GOLD if chapter < frontier else Color("#e5d5a3")
			draw_circle(curve.sample_baked(float(distance)), 1.5, tint, true, -1, true)
