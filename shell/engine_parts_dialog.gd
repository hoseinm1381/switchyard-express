extends ConfirmationDialog

const Consist := preload("res://shell/yard3d/rail_consist.gd")
const Icons := preload("res://shell/rail_icons.gd")
const MENU_SOCKETS := ["chimney", "headlamp", "roof", "front", "whistle", "trim"]
const PRESET_KEYS := ["ui.parts_starter", "ui.parts_touring", "ui.parts_festival", "ui.parts_royal"]

signal fit_requested(id: String, mask: int)

var finish_id := ""
var selection := 0
var appearance: Dictionary
var item: Dictionary
var preview: GaragePreview3D
var option_buttons: Array[OptionButton] = []


func configure(skin: Dictionary, configuration: Dictionary, owned: bool, motion: bool, resolution_scale: float,
		available: Vector2, text_scale: float) -> void:
	item = skin
	finish_id = item.get("id", "")
	appearance = configuration.duplicate(true)
	var scoped := appearance.duplicate()
	if not finish_id.is_empty():
		scoped["0"] = finish_id
	else:
		scoped.erase("0")
		appearance.erase("0")
	selection = Consist.part_mask("mail", scoped)
	title = Strap.ui("ui.engine_parts")
	ok_button_text = Strap.ui("ui.fit_engine_parts")
	cancel_button_text = Strap.ui("ui.cancel")
	get_ok_button().disabled = not owned
	confirmed.connect(func() -> void: fit_requested.emit(finish_id, selection))
	var bench := DeskStyle.dialog_body(self)
	var heading := HBoxContainer.new()
	bench.add_child(heading)
	heading.add_child(Icons.stamp("repair", 32))
	var look: String = Strap.ui("ui.starter_parts") if finish_id.is_empty() else Strap.ui(item["name"])
	var label := DeskStyle.label(look, roundi(22 * text_scale), DeskStyle.GOLD, true)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(label)
	bench.add_child(preload("res://shell/railway_rule.gd").new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bench.add_child(row)
	preview = GaragePreview3D.new()
	preview.motion = motion
	preview.resolution_scale = resolution_scale
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stand := PanelContainer.new()
	stand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stand.add_theme_stylebox_override("panel", DeskStyle.plate(Color("#3a262b"), Color("#a97c5b"), 5, 5))
	row.add_child(stand)
	stand.add_child(preview)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(minf(314.0, available.x - 430.0), 145.0)
	row.add_child(scroll)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 5)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(choices)
	for index in MENU_SOCKETS.size():
		var button := OptionButton.new()
		var category: String = MENU_SOCKETS[index]
		button.accessibility_name = Strap.ui("ui.part_%s" % category)
		button.tooltip_text = button.accessibility_name
		button.fit_to_longest_item = false
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size.y = 40
		var part := DeskStyle.wrapped(button.accessibility_name, roundi(14 * text_scale), DeskStyle.BRASS)
		choices.add_child(part)
		for option in 2:
			var name := Strap.ui("ui.part_%s_%d" % [category, option])
			button.add_item(name)
		button.select((selection >> index) & 1)
		button.item_selected.connect(_part_selected.bind(index))
		choices.add_child(button)
		option_buttons.append(button)
	if not owned:
		choices.add_child(DeskStyle.wrapped(Strap.ui("ui.parts_preview_only"), roundi(13 * text_scale), DeskStyle.BRASS))
	var rotate := Icons.decorate(DeskStyle.button(Strap.ui("ui.rotate_right"), preview.adjust_view.bind(PI / 4.0, 1.0)), "reset")
	rotate.custom_minimum_size.y = 40
	bench.add_child(rotate)
	_update_preview()


func _part_selected(value: int, slot: int) -> void:
	selection = (selection & ~(1 << slot)) | (value << slot)
	_update_preview()


func _update_preview() -> void:
	var override: Dictionary = appearance.get_or_add("part_overrides", {})
	override[finish_id] = selection
	if preview.is_inside_tree():
		preview.show_item(item, appearance)
	else:
		preview.item = item
		preview.equipped = appearance.duplicate(true)
