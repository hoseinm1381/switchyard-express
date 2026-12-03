class_name RollingStock
extends RefCounted

const TEXTURE := preload("res://art/rolling_stock.png")
const CELL := Vector2(42, 26)
const PIVOT := Vector2(21, 24)
const PHASES := 4
const WAGON_GAP := RailTrain.WAGON_GAP
const ROWS := {"mail": 0, "passenger": 1, "bakery": 2, "freight": 3, "express": 4,
	"maintenance": 5, "rescue": 6, "festival": 7, "snowplow": 8, "midnight": 9, "runaway": 10}


static func phase(distance: float, animated: bool) -> int:
	return floori(distance / 4.0) % PHASES if animated else 0


static func livery(item: Dictionary) -> Color:
	return Color.WHITE if item.is_empty() else Color.WHITE.lerp(item["color"], 0.48)


static func draw_part(canvas: CanvasItem, at: Vector2, kind: String, frame: int,
		wagon: bool, pixel_scale := 1.0, tint := Color.WHITE) -> void:
	var row := int(ROWS[kind]) + (ROWS.size() if wagon else 0)
	var region := Rect2(Vector2(frame, row) * CELL, CELL)
	canvas.draw_texture_rect_region(TEXTURE, Rect2(at - PIVOT * pixel_scale, CELL * pixel_scale), region, tint)
