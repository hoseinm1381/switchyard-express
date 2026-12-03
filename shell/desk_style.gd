class_name DeskStyle
extends RefCounted

const INK := Color("#172b2a")
const PAGE := Color("#f2e5ce")
const PALE := Color("#ffeed0")
const MIST := Color("#d6c6bd")
const BRASS := Color("#edb56f")
const GOLD := Color("#ffcf80")
const PANEL := Color("#2e242a")
const EDGE := Color("#806056")
const DANGER := Color("#f39c8b")
const MOSS := Color("#92b86f")
const ACCENTS := ["#cf7c62", "#6fb3b6", "#93bdd9", "#d39c61", "#b192c7", "#edbd76"]
const ARABIC := preload("res://art/noto_sans_arabic.ttf")
const MARK := preload("res://art/railway_mark.svg")

static var compact := false
static var _latin_body: FontVariation
static var _multiscript_body: FontVariation
static var _multiscript_heading: FontVariation


static func box(fill: Color, outline := Color.TRANSPARENT, radius := 12, horizontal := 12, vertical := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(int(outline.a > 0.0))
	style.set_corner_radius_all(radius)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style


static func create_theme(text_scale := 1.0) -> Theme:
	var base := Theme.new()
	base.default_font_size = int(17 * text_scale)
	base.default_font = body_font(_uses_rtl())
	base.set_color("font_color", "Label", PALE)
	base.set_color("font_color", "Button", PALE)
	base.set_color("font_pressed_color", "Button", INK)
	base.set_color("font_hover_color", "Button", PALE)
	base.set_color("font_focus_color", "Button", PALE)
	base.set_color("font_disabled_color", "Button", Color("#c2adb1"))
	base.set_stylebox("normal", "Button", plate(Color("#493039"), EDGE, 12, 8))
	base.set_stylebox("hover", "Button", plate(Color("#633c43"), BRASS, 12, 8))
	base.set_stylebox("pressed", "Button", plate(BRASS, GOLD, 12, 8))
	base.set_stylebox("disabled", "Button", box(Color("#30262e"), Color("#594651"), 4))
	var focus := box(Color.TRANSPARENT, GOLD, 4, 0, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2.0)
	base.set_stylebox("focus", "Button", focus)
	base.set_stylebox("panel", "PanelContainer", fitting(PANEL, EDGE, 6, 16, 14))
	base.set_stylebox("panel", "AcceptDialog", fitting(Color("#30242e"), Color("#be895e"), 9, 18, 12))
	var casing := fitting(Color("#33252e"), Color("#b37e5e"), 7, 7, 7)
	casing.expand_margin_top = 34.0
	casing.expand_margin_left = 4.0
	casing.expand_margin_right = 4.0
	casing.expand_margin_bottom = 4.0
	base.set_stylebox("embedded_border", "Window", casing)
	base.set_stylebox("embedded_unfocused_border", "Window", casing)
	base.set_color("title_color", "Window", GOLD)
	base.set_constant("title_height", "Window", 34)
	base.set_constant("close_v_offset", "Window", 24)
	base.set_font_size("title_font_size", "Window", int(16 * text_scale))
	base.set_stylebox("panel", "PopupMenu", fitting(Color("#30242e"), Color("#be895e"), 5, 6, 5))
	base.set_stylebox("hover", "PopupMenu", box(Color("#664051"), Color.TRANSPARENT, 3, 5, 2))
	base.set_stylebox("scroll", "VScrollBar", box(Color("#281f2b"), Color("#674d59"), 3, 3, 3))
	base.set_stylebox("grabber", "VScrollBar", plate(Color("#9c755e"), Color("#be9a71"), 3, 2))
	base.set_stylebox("grabber_highlight", "VScrollBar", plate(Color("#c5956d"), GOLD, 3, 2))
	base.set_stylebox("grabber_pressed", "VScrollBar", plate(BRASS, GOLD, 3, 2))
	base.set_stylebox("slider", "HSlider", box(Color("#11151d"), Color("#757786"), 4, 6, 4))
	base.set_stylebox("grabber_area", "HSlider", box(Color("#9a694b"), Color("#cfa477"), 4, 6, 4))
	base.set_stylebox("grabber_area_highlight", "HSlider", box(Color("#b98354"), BRASS, 4, 6, 4))
	base.set_icon("grabber", "HSlider", _lever(false))
	base.set_icon("grabber_highlight", "HSlider", _lever(true))
	base.set_icon("checked", "CheckButton", _switch(true))
	base.set_icon("unchecked", "CheckButton", _switch(false))
	base.set_icon("checked_mirrored", "CheckButton", _switch(true, true))
	base.set_icon("unchecked_mirrored", "CheckButton", _switch(false, true))
	base.set_stylebox("hover", "CheckButton", box(Color("#3a3547"), Color("#7d7991"), 5, 8, 2))
	base.set_stylebox("focus", "CheckButton", focus)
	base.set_constant("separation", "HBoxContainer", 10)
	base.set_constant("separation", "VBoxContainer", 10)
	base.set_constant("h_separation", "GridContainer", 12)
	base.set_constant("v_separation", "GridContainer", 12)
	return base


static func plate(fill: Color, rim: Color, horizontal := 12, vertical := 8) -> StyleBoxFlat:
	var style := box(fill, rim, 4, horizontal, vertical)
	style.border_width_bottom = 2
	return style


static func fitting(fill: Color, rim: Color, radius: int, horizontal: int, vertical: int) -> StyleBoxFlat:
	var style := box(fill, rim, radius, horizontal, vertical)
	style.border_width_top = 2
	style.border_width_bottom = 3
	style.shadow_color = Color("#110e18aa")
	style.shadow_offset = Vector2(0, 3)
	style.shadow_size = 5
	return style


static func _lever(hover: bool) -> ImageTexture:
	var metal := GOLD if hover else BRASS
	var image := Image.create_empty(19, 22, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(1, 1, 17, 20), Color("#30212d"))
	image.fill_rect(Rect2i(3, 2, 13, 17), metal)
	image.fill_rect(Rect2i(6, 5, 2, 11), Color("#fff1da"))
	image.fill_rect(Rect2i(11, 5, 2, 11), Color("#87533f"))
	return ImageTexture.create_from_image(image)


static func _switch(closed: bool, mirrored := false) -> ImageTexture:
	var image := Image.create_empty(50, 25, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 2, 50, 21), Color("#8d745e"))
	image.fill_rect(Rect2i(2, 4, 46, 17), Color("#201d2b"))
	image.fill_rect(Rect2i(7, 11, 36, 3), Color("#8d745e"))
	var grip_x := 29 if (closed != mirrored) else 5
	image.fill_rect(Rect2i(grip_x, 1, 16, 23), GOLD if closed else Color("#a49daa"))
	image.fill_rect(Rect2i(grip_x + 3, 5, 10, 4), Color("#fff2db"))
	image.fill_rect(Rect2i(grip_x + 3, 16, 10, 4), Color("#72514a"))
	return ImageTexture.create_from_image(image)


static func mark(diameter: float) -> TextureRect:
	var sign := TextureRect.new()
	sign.texture = MARK
	sign.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sign.custom_minimum_size = Vector2.ONE * diameter
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sign


static func body_font(multiscript: bool) -> Font:
	if _latin_body == null:
		_latin_body = FontVariation.new()
		_latin_body.base_font = preload("res://art/nunito.ttf")
		_latin_body.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
		_latin_body.variation_embolden = 0.18
		_latin_body.fallbacks = [ThemeDB.fallback_font]
		_multiscript_body = _latin_body.duplicate() as FontVariation
		_multiscript_body.fallbacks = [ARABIC, ThemeDB.fallback_font]
	return _multiscript_body if multiscript else _latin_body


static func _uses_rtl() -> bool:
	return TextServerManager.get_primary_interface().is_locale_right_to_left(TranslationServer.get_locale())


static func label(caption: String, point_size: int, tint := PALE, serif := false) -> Label:
	var item := Label.new()
	item.text = caption
	item.add_theme_color_override("font_color", tint)
	item.add_theme_font_size_override("font_size", point_size)
	if serif:
		var heading: Font = preload("res://art/fraunces.ttf")
		if _uses_rtl():
			if _multiscript_heading == null:
				_multiscript_heading = FontVariation.new()
				_multiscript_heading.base_font = heading
				_multiscript_heading.fallbacks = [ARABIC, ThemeDB.fallback_font]
			heading = _multiscript_heading
		item.add_theme_font_override("font", heading)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


static func wrapped(caption: String, point_size: int, tint := PALE) -> Label:
	var item := label(caption, point_size, tint)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return item


static func text_width(caption: String, font: Font, points: int) -> float:
	return ceilf(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x)


static func fit_line(item: Label, preferred: int, minimum: int) -> void:
	# Fit single-line signs without changing the amount of space the container gives them.
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var update := size_line.bind(item, preferred, minimum)
	item.resized.connect(update)
	if item.is_inside_tree():
		update.call()
	else:
		item.ready.connect(update, CONNECT_ONE_SHOT)


static func size_line(item: Label, preferred: int, minimum: int) -> void:
	if not is_instance_valid(item) or not item.is_inside_tree() or item.size.x <= 0.0:
		return
	var font := item.get_theme_font("font")
	var points := preferred
	while points > minimum and text_width(item.text, font, points) > item.size.x:
		points -= 1
	if item.get_theme_font_size("font_size") != points:
		item.add_theme_font_size_override("font_size", points)


static func restore_focus(item: Control) -> void:
	if is_instance_valid(item) and item.is_inside_tree() and item.is_visible_in_tree() and not item.is_queued_for_deletion():
		item.grab_focus()


static func dialog_body(dialog: AcceptDialog) -> VBoxContainer:
	# AcceptDialog places its immediate child above the button bar. A plain Control
	# keeps a wrapped label's provisional minimum size from growing that window.
	var frame := Control.new()
	dialog.add_child(frame)
	var body := VBoxContainer.new()
	frame.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fit := func() -> void: body.size = frame.size
	body.minimum_size_changed.connect(fit.call_deferred)
	frame.resized.connect(fit.call_deferred)
	return body


static func open_dialog(dialog: AcceptDialog, owner: Control, preferred: Vector2i) -> void:
	var window := owner.get_window()
	var center := func() -> void:
		if not is_instance_valid(dialog) or not owner.is_inside_tree():
			return
		var budget := Vector2i(owner.get_viewport_rect().size) - Vector2i(76, 78)
		var target := preferred.min(budget).max(Vector2i(260, 210))
		dialog.min_size = target
		dialog.popup_centered(target)
	var recenter := func() -> void:
		if dialog.visible:
			center.call_deferred()
	window.size_changed.connect(recenter)
	dialog.tree_exited.connect(func() -> void:
		if is_instance_valid(window) and window.size_changed.is_connected(recenter):
			window.size_changed.disconnect(recenter))
	center.call()


static func button(caption: String, action: Callable, primary := false) -> Button:
	var item := Button.new()
	item.text = caption
	item.custom_minimum_size.y = 56 if compact else 44
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if action.is_valid():
		item.pressed.connect(action)
	if primary:
		item.add_theme_stylebox_override("normal", plate(BRASS, GOLD, 16, 8))
		item.add_theme_stylebox_override("hover", plate(GOLD, PALE, 16, 8))
		item.add_theme_stylebox_override("pressed", plate(Color("#d9a267"), GOLD, 16, 8))
		item.add_theme_color_override("font_color", INK)
		item.add_theme_color_override("font_hover_color", INK)
		item.add_theme_color_override("font_focus_color", INK)
		item.add_theme_color_override("font_pressed_color", INK)
	return item
