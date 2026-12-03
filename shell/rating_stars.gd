class_name RatingStars
extends Control

const STAR := preload("res://art/ui/star.svg")
const FILLED_STAR := preload("res://art/ui/star-filled.svg")
var value := 0


func _ready() -> void:
	custom_minimum_size = Vector2(90, 26) if DeskStyle.compact else Vector2(112, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)


func _draw() -> void:
	var extent := custom_minimum_size.y - 2.0
	var rtl := is_layout_rtl()
	for index in range(3):
		var earned := index < value
		var tint := DeskStyle.GOLD if earned else DeskStyle.EDGE.lightened(0.24)
		var offset := 2.0 + index * (extent + 5.0)
		var x := size.x - offset - extent if rtl else offset
		draw_texture_rect(FILLED_STAR if earned else STAR, Rect2(x, 1, extent, extent), false, tint)
