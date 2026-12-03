extends Button

const Icons := preload("res://shell/rail_icons.gd")
const Style := preload("res://shell/mission_style.gd")

var kind_icon: TextureRect
var service_id: Label
var title: Label
var phase: Label
var route: Label
var deadline: Label
var eta: HBoxContainer
var inset := MarginContainer.new()
var compact := false
var livery := DeskStyle.BRASS
var accent := Color("#dfc992")
var selected := false
var running := false
var waiting := false


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(inset)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	inset.add_child(row)
	var stub := _stack(row)
	kind_icon = Icons.stamp("cargo", 20)
	kind_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stub.add_child(kind_icon)
	service_id = _label(stub, Style.INK, true)
	service_id.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var detail := _stack(row)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title = _label(detail, Style.INK, true)
	route = _label(detail, Color("#526753"))

	eta = HBoxContainer.new()
	eta.add_theme_constant_override("separation", 6)
	eta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(eta)
	phase = _label(eta, Color("#4e6756"))
	deadline = _label(eta, Color("#804b38"))
	phase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	service_id.autowrap_mode = TextServer.AUTOWRAP_OFF
	inset.minimum_size_changed.connect(_update_height.call_deferred)

	var focus := DeskStyle.box(Color.TRANSPARENT, Style.RED, 10, 0, 0)
	focus.set_border_width_all(2)
	add_theme_stylebox_override("focus", focus)
	_update_style()
	resized.connect(queue_redraw)


func set_metrics(is_compact: bool, large_points: int, small_points: int) -> void:
	compact = is_compact
	for side in ["left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 11 if compact else 14)
	for side in ["top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 4 if compact else 5)
	title.add_theme_font_size_override("font_size", large_points)
	route.add_theme_font_size_override("font_size", small_points)
	for label in [phase, deadline, service_id]:
		label.add_theme_font_size_override("font_size", maxi(12, small_points - 2))
	kind_icon.custom_minimum_size = Vector2.ONE * (17 if compact else 21)
	_fit_deadline()
	_update_height()


func set_details(details: Array) -> void:
	title.text = details[0]
	var service: String = details[5]
	var icon_id := "passenger" if service in ["passenger", "express"] else "cargo"
	if service in ["maintenance", "snowplow", "rescue"]:
		icon_id = "repair"
	kind_icon.texture = Icons.ART[icon_id]
	phase.text = details[1]
	route.text = details[2]
	deadline.text = details[3]
	livery = details[4]
	service_id.text = details[6]
	running = details[7]
	waiting = details[8]
	deadline.visible = not deadline.text.is_empty()
	_fit_deadline()
	accessibility_name = "%s %s, %s, %s" % [service_id.text, title.text, phase.text, route.text]
	if deadline.visible:
		accessibility_name += ", " + deadline.text
	tooltip_text = accessibility_name
	_update_style()
	_update_height()


func set_selected(active: bool) -> void:
	if selected == active:
		return
	selected = active
	_update_style()


func _update_style() -> void:
	accent = livery.lerp(Color("#f5e7c3"), 0.59)
	var paper := Style.LIGHT
	if waiting:
		paper = Color("#fae1c8")
	elif running:
		paper = Color("#e2efcd")
	if selected:
		paper = Color("#ffdaa2")
	var rim := Style.RED if waiting else livery.darkened(0.12)
	if selected:
		rim = Color("#99603d")
	for state in ["normal", "hover", "pressed"]:
		var face := paper
		if state == "hover":
			face = paper.lightened(0.20)
		elif state == "pressed":
			face = paper.darkened(0.08)
		var backing := Style.surface(face, rim, 9, 0, 0, 1)
		backing.set_border_width_all(2 if selected else 1)
		backing.border_width_bottom = 3
		add_theme_stylebox_override(state, backing)
	phase.add_theme_color_override("font_color", Style.RED if waiting else Color("#385746"))
	queue_redraw()


func _draw() -> void:
	var rtl := is_layout_rtl()
	var edge := size.x - 8.0 if rtl else 8.0
	draw_style_box(DeskStyle.box(accent, Color.TRANSPARENT, 5, 0, 0),
		Rect2(Vector2(edge - 2, 9), Vector2(4, maxf(0.0, size.y - 18))))
	var seam := size.x - 42.0 if rtl else 42.0
	for y in range(5, floori(size.y) - 3, 6):
		draw_circle(Vector2(seam, y), 0.75, Color("#9b805ea0"), true, -1, true)
	draw_circle(Vector2(seam, 0), 2.3, Style.PAPER, true, -1, true)
	draw_circle(Vector2(seam, size.y), 2.3, Style.PAPER, true, -1, true)


func _stack(parent: Container) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 0)
	parent.add_child(stack)
	return stack


func _label(parent: Container, tint: Color, serif := false) -> Label:
	var label := DeskStyle.label("", 14, tint, serif)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _update_height() -> void:
	custom_minimum_size.y = maxf(48.0 if compact else 59.0, inset.get_combined_minimum_size().y)


func _fit_deadline() -> void:
	deadline.custom_minimum_size.x = minf(110.0,
		DeskStyle.text_width(deadline.text, deadline.get_theme_font("font"), deadline.get_theme_font_size("font_size")) + 2.0)
