extends Control

const VALLEY := preload("res://art/campaign_valley.webp")
const COVER := preload("res://art/whistlewood_cover.png")
const PALETTES := {
	"home": ["#1d1517", "#573022", "#e7b77e"],
	"map": ["#211a20", "#4e3036", "#d0a379"],
	"endless": ["#171f2b", "#2c4655", "#9bc5d2"],
	"shift": ["#171c27", "#323b52", "#b4adc4"],
	"results": ["#30201e", "#563833", "#f0bf89"],
	"journal": ["#281e27", "#543339", "#dcb6a7"],
	"garage": ["#201916", "#54402c", "#e8b47e"],
	"shop": ["#2b1d21", "#684139", "#e9ae9d"],
	"achievements": ["#241b29", "#553550", "#ddb1dc"],
	"settings": ["#181e2a", "#34465b", "#accbe4"],
	"keyboard": ["#181e2a", "#34465b", "#accbe4"],
	"credits": ["#25202b", "#4e364e", "#dbb2b0"],
}

var material_colors: Array = PALETTES["home"]
var room := "home"
var region_color := Color.TRANSPARENT


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)


func set_room(screen: String, regional_tint := Color.TRANSPARENT) -> void:
	room = screen
	material_colors = PALETTES.get(room, PALETTES["settings"])
	region_color = regional_tint
	queue_redraw()


func _draw() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var shadow := Color(material_colors[0])
	var enamel := Color(material_colors[1])
	var metal := Color(material_colors[2])
	if region_color.a > 0.0:
		enamel = enamel.lerp(region_color, 0.28)
		metal = metal.lerp(region_color, 0.65)
	var area := Rect2(Vector2.ZERO, size)
	if room == "home":
		_home_shade(shadow, metal)
		return

	_gradient(area, enamel, shadow, shadow.lightened(0.06), enamel.darkened(0.38))
	if room in ["journal", "credits", "endless", "results"]:
		_landscape(shadow)
	elif room in ["garage", "shop"]:
		for x in range(0, ceili(size.x), 88):
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(shadow, 0.38), 3)
			draw_line(Vector2(x + 3, 0), Vector2(x + 3, size.y), Color(metal, 0.09), 1)
	else:
		_diagram(metal)
	for y in range(15, ceili(size.y), 5):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(shadow, 0.10))
	_frame(metal)


func _home_shade(shadow: Color, metal: Color) -> void:
	var direction := -1.0 if is_layout_rtl() else 1.0
	var width := minf(680.0, size.x * 0.77)
	var opaque := Color(shadow, 0.93)
	var clear := Color(shadow, 0.0)
	var rect := Rect2(0 if direction > 0.0 else size.x - width, 0, width, size.y)
	if direction > 0.0:
		_gradient(rect, opaque, clear, clear, opaque)
	else:
		_gradient(rect, clear, opaque, opaque, clear)
	var band := minf(96.0, size.y * 0.16)
	_gradient(Rect2(0, 0, size.x, band), Color(shadow, 0.88), Color(shadow, 0.88), clear, clear)
	_frame(metal)


func _landscape(shadow: Color) -> void:
	var art := COVER if room == "credits" else VALLEY
	var cover := maxf(size.x / art.get_width(), size.y / art.get_height())
	var source := size / cover
	var inset := Rect2((art.get_size() - source) * Vector2(0.67, 0.5), source)
	draw_texture_rect_region(art, Rect2(Vector2.ZERO, size), inset, Color(0.67, 0.52, 0.48, 0.32))
	var veil := Color(shadow, 0.71)
	_gradient(Rect2(Vector2.ZERO, size), veil, Color(shadow, 0.28), veil, veil)


func _diagram(metal: Color) -> void:
	var guide := Color(metal, 0.08)
	for x in range(24, ceili(size.x), 48):
		draw_line(Vector2(x, 0), Vector2(x, size.y), guide)
	for y in range(24, ceili(size.y), 48):
		draw_line(Vector2(0, y), Vector2(size.x, y), guide)
	var points := [
		Vector2(-0.02, 0.84), Vector2(0.24, 0.84), Vector2(0.38, 0.68),
		Vector2(0.61, 0.68), Vector2(0.79, 0.42), Vector2(1.02, 0.42),
	]
	var track := PackedVector2Array()
	for point: Vector2 in points:
		track.append(point * size)
	draw_polyline(track, Color(metal, 0.16), 5, true)
	draw_polyline(track, Color(material_colors[0]), 1.4, true)
	for i in range(1, track.size() - 1):
		draw_circle(track[i], 11, Color(metal, 0.2), false, 1.4, true)
		draw_circle(track[i], 4, Color(metal, 0.25), true, -1, true)


func _frame(metal: Color) -> void:
	var inset := 9.0
	var corners := [Vector2(inset, inset), Vector2(size.x - inset, inset),
		Vector2(size.x - inset, size.y - inset), Vector2(inset, size.y - inset)]
	draw_rect(Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2), Color(metal, 0.31), false, 1)
	for i in corners.size():
		var at: Vector2 = corners[i]
		var ahead: Vector2 = (corners[(i + 1) % 4] - at).normalized()
		var behind: Vector2 = (corners[(i + 3) % 4] - at).normalized()
		draw_line(at, at + ahead * 36, metal, 2, true)
		draw_line(at, at + behind * 36, metal, 2, true)


func _gradient(area: Rect2, top_left: Color, top_right: Color, bottom_right: Color, bottom_left: Color) -> void:
	draw_polygon(PackedVector2Array([area.position, Vector2(area.end.x, area.position.y),
		area.end, Vector2(area.position.x, area.end.y)]),
		PackedColorArray([top_left, top_right, bottom_right, bottom_left]))
