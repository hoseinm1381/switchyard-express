extends Button

const Icons := preload("res://shell/rail_icons.gd")
const Style := preload("res://shell/mission_style.gd")
const ENAMEL := {
	"story": Color("#894a39"), "endless": Color("#365c71"), "garage": Color("#67463a"),
	"shop": Color("#864858"), "achievements": Color("#695133"), "credits": Color("#4c455e"),
	"settings": Color("#3d485c"),
}
const GLYPHS := {"story": "route", "achievements": "medal", "credits": "brief"}

var glyph := "story"
var ticket := false
var caption: Label
var destination: Label
var _rim := DeskStyle.BRASS


func configure(title: String, icon_name: String, action: Callable, service := "", text_scale := 1.0) -> void:
	text = title
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glyph = icon_name
	ticket = not service.is_empty()
	accessibility_name = title if not ticket else "%s, %s" % [title, service]
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(action)
	custom_minimum_size.y = (66 if DeskStyle.compact else 82) if ticket else (55 if DeskStyle.compact else 52)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	var glaze: Color = Color("#ffc475") if ticket else ENAMEL[glyph]
	var rim := glaze.darkened(0.31) if ticket else glaze.lightened(0.36)
	_rim = rim
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill := glaze
		match state:
			"hover": fill = glaze.lightened(0.19)
			"pressed", "hover_pressed": fill = glaze.darkened(0.12)
			"disabled": fill = glaze.lerp(Color("#949781"), 0.45)
		var plate := Style.surface(fill, rim, 9 if ticket else 5, 0, 0, 2)
		plate.border_width_bottom = 4 if state != "pressed" else 2
		add_theme_stylebox_override(state, plate)
	var focus := DeskStyle.box(Color.TRANSPARENT, Color("#87543d") if ticket else DeskStyle.GOLD, 6, 0, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(-3)
	add_theme_stylebox_override("focus", focus)
	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(inset)
	var rail := 62 if ticket else (42 if DeskStyle.compact else 47)
	inset.add_theme_constant_override("margin_left", rail if not is_layout_rtl() else 9)
	inset.add_theme_constant_override("margin_right", rail if is_layout_rtl() else 9)
	var inline := ticket and DeskStyle.compact and is_layout_rtl()
	var lines: BoxContainer = HBoxContainer.new() if inline else VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 10 if inline else 0)
	inset.add_child(lines)
	var point_size := (22 if DeskStyle.compact else 24) if ticket else 16
	var scaled_points := roundi(point_size * text_scale)
	caption = DeskStyle.label(title, scaled_points, Style.INK if ticket else DeskStyle.PALE, ticket)
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(caption)
	var title_width := ceilf(caption.get_theme_font("font").get_string_size(title,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, scaled_points).x)
	custom_minimum_size.x = title_width + rail + 16.0
	if inline:
		caption.custom_minimum_size.x = title_width + 2.0
	if ticket:
		destination = DeskStyle.label(service, roundi((13 if DeskStyle.compact else 14) * text_scale), Color("#433b2a"))
		destination.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if inline:
			destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines.add_child(destination)
		custom_minimum_size.y = maxf(custom_minimum_size.y, lines.get_combined_minimum_size().y + 9.0)
	resized.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func lock(reason: String) -> void:
	disabled = true
	tooltip_text = reason
	accessibility_description = reason
	caption.modulate = Color("#d2bcb3")
	queue_redraw()


func _draw() -> void:
	if caption == null:
		return
	var rtl := is_layout_rtl()
	var icon_x := 30.0 if ticket else 20.0
	var rail_x := 51.0 if ticket else 34.0
	if rtl:
		icon_x = size.x - icon_x
		rail_x = size.x - rail_x
	var at := Vector2(icon_x, size.y * 0.5 - 1.0)
	var radius := 22.0 if ticket else (15.0 if DeskStyle.compact else 17.0)
	var trailing := 5.0 if rtl else size.x - 6.0
	for y in [6.0, size.y - 7.0]:
		draw_circle(Vector2(trailing, y), 1.7, _rim, true, -1.0, true)
	draw_circle(at + Vector2(0, 1.5), radius + 1.0, Color("#614b3768"), true, -1.0, true)
	draw_circle(at, radius, Color("#fff4d8"), true, -1.0, true)
	draw_arc(at, radius, 0.0, TAU, 34, Color("#a17d56"), 1.3, true)
	if ticket:
		rail_x += -5 if rtl else 5
		draw_dashed_line(Vector2(rail_x, 8.0), Vector2(rail_x, size.y - 8.0), Color("#98633f"),
			1.2, 2.6, true, true)
	var dimensions := Vector2.ONE * (38.0 if ticket else radius * 1.64)
	var texture: Texture2D = Icons.ART["locked" if disabled else GLYPHS.get(glyph, glyph)]
	draw_texture_rect(texture, Rect2(at - dimensions * 0.5, dimensions), false)
