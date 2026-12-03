extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const COIN := preload("res://shell/rail_coins.gd")
const PROFILE := "user://workshop-interaction-test.save"
const Parts := preload("res://shell/engine_parts_dialog.gd")
var app: Control
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	app = MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(PROFILE)
	app.save.reset()
	app.save.state["coins"] = 230
	Strap.use("en")
	app._apply_theme()
	app._shop(true)
	await _layout()
	var columns := _find("WorkshopSplit") as HBoxContainer
	var showroom := _find("Showroom") as PanelContainer
	var proportion := showroom.size.x / columns.size.x
	_check(proportion >= 0.55 and proportion <= 0.7, "Showroom fill %0.2f" % proportion)
	var item := _find("Cosmetic_0_3") as Button
	var unlock := _find("Cosmetic_0_4") as Button
	_check(item != null and item.accessibility_name.contains("83 Rail Coins"), "Fresh profile shows available stock with local price")
	_check(unlock != null and unlock.accessibility_name.contains("chapter"), "Fresh profile shows chapter rewards and unlock condition")
	var preview := _find("WorkshopPreview") as GaragePreview3D
	var initial_subject := preview.subject
	var initial_item: String = app.selection
	item.pressed.emit()
	_check(app.selection == "0_3" and initial_item != app.selection and preview.subject != initial_subject,
		"Catalog selection replaces actual locomotive")
	_check(not app.save.owns("0_3") and app.save.coins() == 230 and app.save.state["equipped"].is_empty(),
		"Preview never changes the economy or inventory")
	_press("Engine parts")
	await _layout()
	var unlocked := _confirmation() as Parts
	_check(unlocked != null and unlocked.get_ok_button().disabled, "Unowned appearance can be previewed without purchase")
	if unlocked != null:
		unlocked.hide()
		await _layout()
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(-90, 0)
	preview._gui_input(drag)
	var original := preview.stage.rotation.y
	preview._process(0.08)
	_check(absf(preview.stage.rotation.y - original) > 0.1 and not is_equal_approx(preview.stage.rotation.y, preview._target_yaw),
		"Drag eases the turntable")
	preview.adjust_view(0.0, 1.30)
	preview._process(0.08)
	_check(preview.zoom > 1.0 and preview._applied_zoom > 1.0, "Zoom eases camera")
	preview.reset_view()
	preview._process(2.0)
	_check(is_zero_approx(preview.stage.rotation.y) and is_equal_approx(preview.zoom, 1.0), "Reset returns to initial cinematic view")
	_press("Cosmetic Shop")
	_check(app.screen == "shop" and app.selection == "0_3", "Garage routes to selected shop item")
	_press("Buy")
	await _layout()
	var confirm := _confirmation()
	_check(confirm != null and _coin_labels(confirm).has("83 Rail Coins"), "Confirmation identifies the coin price accessibly")
	if confirm == null:
		quit(1)
		return
	confirm.canceled.emit()
	await process_frame
	_check(not app.save.owns("0_3") and app.save.coins() == 230, "Cancel leaves balance and ownership intact")
	_press("Buy")
	confirm = _confirmation()
	if confirm == null:
		_check(false, "Purchase confirmation reopened")
		quit(1)
		return
	confirm.confirmed.emit()
	await _layout()
	_check(app.save.owns("0_3") and app.save.coins() == 147, "One confirmed purchase, one debit")
	app._shop(true)
	_press("Equip")
	_check(app.save.state["equipped"].get("0") == "0_3", "Garage equips purchased cosmetic")
	_check(_coin_labels(app.page).has("147 Rail Coins"), "Garage balance uses accessible coin chip")
	_press("Engine parts")
	await _layout()
	var editor := _confirmation() as Parts
	_check(editor != null and not editor.get_ok_button().disabled and editor.option_buttons.size() == 6,
		"Owned engine exposes all six swappable parts")
	var chosen_mask := -1
	if editor != null:
		for index in editor.option_buttons.size():
			var option := editor.option_buttons[index]
			var choice := 1 - option.selected
			option.select(choice)
			option.item_selected.emit(choice)
		chosen_mask = editor.selection
		editor.confirmed.emit()
		editor.hide()
		await _layout()
	var reloaded := DispatchSave.new(PROFILE)
	_check(reloaded.state.get("engine_parts", {}).get("0_3", -2) == chosen_mask,
		"Fitted parts persist after reopening the save")
	_check(reloaded.owns("0_3") and reloaded.coins() == 147 and reloaded.state["equipped"].get("0") == "0_3",
		"Purchase, balance and equipment survive actual save reload")
	_press("Unequip")
	_check(not app.save.state["equipped"].has("0"), "Unequip restores default appearance")
	root.size = Vector2i(844, 390)
	await _layout()
	app.save.state["settings"]["lang"] = "fa"
	app.save.state["settings"]["text_scale"] = 1.3
	app._apply_language()
	app._apply_theme()
	app._shop(true)
	await _layout()
	var action := _find("CosmeticActions") as VBoxContainer
	_check(app.is_layout_rtl() and app.get_global_rect().encloses(action.get_global_rect()),
		"Compact Persian large-text purchase/equip actions remain inside viewport")
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	for file in [PROFILE, PROFILE + ".backup", PROFILE + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("WORKSHOP INTERACTION %d issues" % failures)
	quit(int(failures > 0))


func _layout() -> void:
	await process_frame
	await process_frame
	await process_frame


func _find(wanted: String) -> Node:
	return app.page.find_child(wanted, true, false)


func _press(caption: String) -> void:
	for button: Button in app.page.find_children("*", "Button", true, false):
		if button.text == caption and not button.disabled:
			button.pressed.emit()
			return
	_check(false, "Missing enabled action " + caption)


func _confirmation() -> ConfirmationDialog:
	for child in app.get_children():
		if child is ConfirmationDialog and child.visible:
			return child
	return null


func _coin_labels(location: Node) -> Array[String]:
	var labels: Array[String] = []
	for child: Node in location.find_children("*", "PanelContainer", true, false):
		if child.get_script() == COIN:
			labels.append(child.accessibility_name)
	return labels


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS " + message)
	else:
		printerr("FAIL " + message)
		failures += 1

