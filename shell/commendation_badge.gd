extends Control

const Icons := preload("res://shell/rail_icons.gd")
const FAMILIES := {
	"clears": ["board", "#ae6750"], "perfect": ["trophy", "#bb824b"], "chapters": ["route", "#b48758"],
	"no_stop": ["signal", "#657b75"], "challenges": ["pennant", "#a4674f"], "stars": ["medal", "#ae784a"],
	"repairs": ["repair", "#8d6556"], "runaway": ["runaway", "#aa5a55"], "restoration": ["signal", "#6a887d"],
	"midnight": ["clock", "#676489"], "purchases": ["shop", "#a16c78"], "owned": ["garage", "#945e62"],
	"equipped": ["garage", "#8a6e57"], "favorites": ["medal", "#9d6277"], "streak": ["speed", "#677e95"],
	"maps": ["endless", "#527687"], "deliveries": ["cargo", "#917250"], "last": ["trophy", "#ab7650"],
}
var trim := Color("#a17c93")
var _earned: bool
var _icon: Texture2D


func configure(rule: Array, earned: bool) -> void:
	var family: Array = FAMILIES[rule[3]]
	_earned = earned
	trim = Color(family[1]) if earned else Color("#8c788b")
	if earned and rule[3] == "chapters":
		trim = Color(DeskStyle.ACCENTS[int(rule[4]) - 1]).darkened(0.18)
	_icon = Icons.ART[family[0] if earned else "locked"]
	var extent := 47.0 if DeskStyle.compact else 61.0
	custom_minimum_size = Vector2.ONE * extent
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var at := size * 0.5
	var radius := minf(at.x, at.y) - 5.0
	var points := PackedVector2Array()
	for i in 12:
		points.append(at + Vector2.from_angle(TAU * i / 12.0) * (radius + 2.0))
	draw_colored_polygon(points, trim.darkened(0.49))
	draw_circle(at, radius - 1.0, trim.darkened(0.26), true, -1.0, true)
	draw_arc(at, radius - 3.0, 0, TAU, 32, trim.lightened(0.34), 1.4, true)
	draw_arc(at, radius - 6.0, 0, TAU, 32, trim.lightened(0.03), 1.0, true)
	draw_circle(at + Vector2(0, -radius + 7.0), 1.5, DeskStyle.GOLD if _earned else DeskStyle.MIST, true, -1.0, true)
	var extent := Vector2.ONE * radius * 1.28
	draw_texture_rect(_icon, Rect2(at - extent * 0.5, extent), false,
		Color.WHITE if _earned else Color("#d0c3ca"))
