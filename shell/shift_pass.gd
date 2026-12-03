extends Button

const Icons := preload("res://shell/rail_icons.gd")
const PAPER := Color("#f0dec0")
const NAVY := Color("#332931")
const STUB_X := 53.0

var _serial := ""
var _tint := Color.WHITE
var _ink := NAVY
var _rail := Color("#a08069")
var _status: Texture2D


func configure(title: String, serial: int, stars: int, available: bool, current: bool,
		tint: Color, action: Callable, text_scale: float) -> void:
	text = title
	_serial = Strap.number(serial, 2)
	_tint = tint
	_ink = NAVY if available else Color("#e5d4cb")
	_rail = Color("#a08069") if available else Color("#8b737c")
	_status = Icons.ART["locked" if not available else ("medal" if stars > 0 else "route")]
	disabled = not available
	tooltip_text = title
	accessibility_name = "%s, %s" % [_serial, title]
	if stars > 0:
		accessibility_name += ", " + Strap.ui("ui.d_of_3_stars") % [Strap.number(stars), Strap.number(3)]
	if not available:
		accessibility_name += ", " + Strap.ui("ui.locked")
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 56 if DeskStyle.compact else 68
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pressed.connect(action)
	for state in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)

	var fill := Color("#ffd299") if current else PAPER
	add_theme_stylebox_override("normal", DeskStyle.fitting(fill, tint.darkened(0.25), 6, 0, 0))
	add_theme_stylebox_override("hover", DeskStyle.fitting(fill.lightened(0.17), DeskStyle.GOLD, 6, 0, 0))
	add_theme_stylebox_override("pressed", DeskStyle.plate(fill.darkened(0.12), DeskStyle.BRASS, 0, 0))
	add_theme_stylebox_override("disabled", DeskStyle.plate(Color("#3a303c"), Color("#78616d"), 0, 0))
	var focus := DeskStyle.box(Color.TRANSPARENT, Color("#832f2c"), 5, 0, 0)
	focus.set_border_width_all(3)
	focus.set_expand_margin_all(-3)
	add_theme_stylebox_override("focus", focus)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 7 if is_layout_rtl() else 63)
	margin.add_theme_constant_override("margin_right", 63 if is_layout_rtl() else 7)
	add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", -2)
	margin.add_child(column)
	var caption := DeskStyle.label(title, roundi(17 * text_scale), _ink, true)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(caption)
	if stars > 0:
		column.add_child(DeskStyle.label("★".repeat(stars) + "☆".repeat(3 - stars), 14, Color("#81472e")))
	var minimum_height := custom_minimum_size.y
	var fit := func() -> void:
		custom_minimum_size.y = maxf(minimum_height, margin.get_combined_minimum_size().y + 10)
	margin.minimum_size_changed.connect(fit.call_deferred)
	fit.call_deferred()
	resized.connect(queue_redraw)


func _draw() -> void:
	var direction := -1.0 if is_layout_rtl() else 1.0
	var left := size.x if direction < 0.0 else 0.0
	var cut := left + STUB_X * direction
	draw_dashed_line(Vector2(cut, 5), Vector2(cut, size.y - 5), _rail, 1, 3, true)
	for y in [6.0, size.y - 7.0]:
		draw_line(Vector2(left + 8.0 * direction, y), Vector2(cut - 6.0 * direction, y), _rail)
	var center := Vector2(left + 26.0 * direction, size.y * 0.5)
	var font := get_theme_default_font()
	var serial_width := font.get_string_size(_serial, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x
	draw_string(font, center - Vector2(serial_width * 0.5, 3.0), _serial, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _ink)
	draw_texture_rect(_status, Rect2(center + Vector2(-9.0, 1), Vector2(18, 18)), false,
		Color.WHITE if not disabled else _tint.lightened(0.22))
