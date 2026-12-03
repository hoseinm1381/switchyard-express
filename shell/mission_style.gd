extends RefCounted

const INK := Color("#254039")
const LIGHT := Color("#fff7df")
const PAPER := Color("#f0e1bb")
const PAPER_LINE := Color("#bc9d6e")
const DARK := Color("#173934")
const DEEP := Color("#0f2827")
const SAGE := Color("#44695c")
const APRICOT := Color("#ffc779")
const RED := Color("#a34241")


static func surface(fill: Color, edge: Color, radius: int, pad_x: int, pad_y: int, depth := 0) -> StyleBoxFlat:
	var plate := DeskStyle.box(fill, edge, radius, pad_x, pad_y)
	plate.border_width_bottom = 2
	if depth > 0:
		plate.shadow_color = Color("#0d201f70")
		plate.shadow_offset = Vector2(0, depth)
		plate.shadow_size = depth
	return plate


static func button(button: Button, tone := "wood") -> Button:
	var fill := Color("#514155")
	var face := LIGHT
	var edge := Color("#a98798")
	var pressed := Color("#342834")
	match tone:
		"cream":
			fill = LIGHT
			face = INK
			edge = PAPER_LINE
			pressed = Color("#edca8a")
		"brass":
			fill = APRICOT
			face = Color("#3e312a")
			edge = Color("#e49d58")
			pressed = Color("#f4a85a")
		"brake":
			fill = RED
			edge = Color("#db7968")
			pressed = Color("#802f33")
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var tint := fill
		if state in ["pressed", "hover_pressed"]:
			tint = pressed
		elif state == "hover":
			tint = fill.lightened(0.12)
		var plate := surface(tint, edge, 6, 8 if DeskStyle.compact else 12, 4 if DeskStyle.compact else 6, 2)
		plate.border_width_bottom = 4 if state != "pressed" else 2
		button.add_theme_stylebox_override(state, plate)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, face)
	var muted := surface(fill.lerp(Color("#77786b"), 0.55), edge.darkened(0.18), 6,
		8 if DeskStyle.compact else 12, 4 if DeskStyle.compact else 6)
	button.add_theme_stylebox_override("disabled", muted)
	button.add_theme_color_override("font_disabled_color", face.lerp(fill, 0.26))
	var focus := DeskStyle.box(Color.TRANSPARENT, APRICOT if tone == "wood" else Color("#795237"), 6, 0, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", focus)
	return button


static func chip(parent: Container, fill: Color, edge: Color, radius := 10, pad_x := 10, pad_y := 4) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", surface(fill, edge, radius, pad_x, pad_y))
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(result)
	return result
