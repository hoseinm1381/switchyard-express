extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Market := preload("res://shell/night_market.gd")
const PATH := "res://.scratch/ui-check.save"
var failures := 0


func _initialize() -> void:
	call_deferred("_run")
	create_timer(10.0).timeout.connect(quit.bind(2))


func _run() -> void:
	if "--capture-brassbell" in OS.get_cmdline_user_args():
		root.size = Vector2i(1280, 800)
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(PATH)
	_check(app.screen == "home", "Main menu opens.")
	app._route_map()
	await process_frame
	_check(app.screen == "map", "Campaign map opens.")
	app._start(0, false)
	await process_frame
	var shift: ShiftScreen = app.shift
	_check(shift.radio.visible and shift.line_label.text.length() > 0 and shift.portrait.texture != null, "Opening dialogue renders with portrait.")
	_check(shift.model.time == 0 and shift.stage == "planning", "Planning starts stationary.")
	await process_frame
	var first_face := shift.radio.portrait
	_check(shift.radio.card.get_global_rect().get_center().distance_to(app.get_global_rect().get_center()) < 4.0
		and first_face == shift.radio.cast[shift.story[0]["speaker"]],
		"The character conversation is centered and presents the speaking portrait.")
	shift.radio.advance.pressed.emit()
	shift.radio.advance.pressed.emit()
	_check(shift.last_radio["id"] == shift.story[2]["id"] and shift.radio.portrait != first_face
		and shift.radio.portrait == shift.radio.cast[shift.story[2]["speaker"]]
		and shift.radio._tail.target == shift.radio.portrait,
		"Next moves the speech bubble to the new speaker.")
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.pause_button.pressed.emit()
	_check(shift.stage == "paused", "Play and pause controls.")
	shift.pause_button.pressed.emit()
	shift.fast.pressed.emit()
	_check(shift.speed == 2.0 and shift.stage == "running", "Resume and fast-forward controls.")
	var position_changed := false
	for index in range(1800):
		if shift.model.time > 10 and not position_changed:
			position_changed = shift.model.cycle("D")
		shift.model.step()
		if app.screen == "results":
			break
	shift.close_moment()
	_check(app.screen == "results" and app.save.mission_stars(0) == 3, "Clearing tutorial opens results and persists progression.")
	_check(app.conversation != null and app.conversation.visible
		and app.conversation.advance.has_focus(), "A voiced shift report opens a focused conversation.")
	app.conversation.skip.pressed.emit()
	_check(app.conversation == null and app.page.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_INHERITED
		and root.gui_get_focus_owner() != null, "Skipping report dialogue restores focus to the report.")
	var metrics := app.page.find_child("ShiftMetrics", true, false) as GridContainer
	_check(metrics != null and metrics.get_child_count() == 4,
		"The shift report separates deliveries, punctuality, points and coins.")
	if "--capture-result" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		_check(frame != null and frame.save_png("res://.scratch/shift-metrics.png") == OK,
			"The shift report produced a rendered frame.")
	app._shop(false)
	app._select_item("0_0", false)
	_check(app.screen == "shop" and app.save.coins() >= 65, "Shop can preview an affordable first cosmetic.")
	app._commendations()
	_check(app.screen == "achievements", "Achievement gallery is reachable.")
	app._settings()
	_check(_select_locale(app, "en_XA"), "The text language picker offers the expanded test locale.")
	await process_frame
	_check(Strap.locale == "en_XA", "Expanded locale applies through Settings.")
	_check(app.page.get_combined_minimum_size().x <= app.size.x, "Expanded-text settings fit the desktop viewport.")
	_check(_select_locale(app, "fr"), "The text language picker offers the French preview.")
	app._start(0, false)
	await process_frame
	_check(app.shift.line_label.text.begins_with("Avant") and app.save.state["settings"]["voice_lang"] == "en",
		"French subtitles and an independent English voice choice reach the active shift.")
	app._settings()
	_check(_select_locale(app, "en"), "English remains selectable at runtime.")
	await _test_dispatch_keys(app)
	app._home()
	_check(app.screen == "home" and app.save.next_mission() == 1, "Continue reads the saved next shift.")
	await _test_brassbell(app)
	root.size = Vector2i(844, 390)
	await process_frame
	app._start(1, false)
	await process_frame
	await process_frame
	var compact_shift: ShiftScreen = app.shift
	_check(DeskStyle.compact and compact_shift.brief_button.visible,
		"Compact landscape keeps the schedule visible with a separate briefing.")
	var departures := compact_shift.schedule.get_parent() as ScrollContainer
	_check(departures.size.y >= 105, "Compact departure board has space for multiple train tickets (%.1f px)." % departures.size.y)
	compact_shift.brief_button.pressed.emit()
	await process_frame
	var brief := compact_shift.get_node_or_null("MissionBrief") as AcceptDialog
	var briefing := brief.find_child("MissionBriefText", true, false) as Label if brief != null else null
	_check(brief != null and brief.visible and briefing != null and briefing.text == compact_shift._brief_text(),
		"The briefing opens on demand with the mission instructions.")
	if brief != null:
		brief.hide()
		brief.canceled.emit()
		await process_frame
		await process_frame
		_check(compact_shift.brief_button.has_focus(), "Closing the briefing restores keyboard focus.")
	app._settings()
	_check(_select_locale(app, "fa"), "Persian can be selected after a compact resize.")
	app._start(0, false)
	await process_frame
	await process_frame
	var right_to_left: ShiftScreen = app.shift
	var rtl_departures := right_to_left.schedule.get_parent() as ScrollContainer
	_check(app.is_layout_rtl() and right_to_left.is_layout_rtl() and right_to_left.clock.text == "۰۰:۰۰",
		"Persian applies RTL layout and native numerals while the railway geometry stays fixed.")
	_check(right_to_left.line_label.text.begins_with("پیش") and rtl_departures.size.y >= 95,
		"Persian captions and departure tickets remain visible on compact landscape.")
	var saved := DispatchSave.new(PATH)
	_check(saved.state["settings"]["lang"] == "fa" and saved.state["settings"]["voice_lang"] == "en",
		"Text and voice locale survive save reload as separate settings.")
	await _test_persian_campaign(app)
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	for file: String in [PATH, PATH + ".backup", PATH + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("UI %d failures" % failures)
	quit(1 if failures else 0)


func _test_dispatch_keys(app: Control) -> void:
	var legacy: Dictionary = app.save.state.duplicate(true)
	legacy["settings"].erase("dispatch_keys")
	legacy["settings"].erase("key_labels")
	_check(DispatchSave._write(PATH, legacy), "Legacy settings fixture is valid.")
	app.save = DispatchSave.new(PATH)
	_check(app.save.state["settings"]["dispatch_keys"] == DispatchKeys.DEFAULTS, "Existing saves receive the original control scheme.")
	app._keyboard_settings()
	await process_frame
	var point := DispatchKeys.FIRST_POINT
	var button: Button = app._key_buttons[point]
	button.grab_focus()
	_press_key(KEY_ENTER)
	_press_key(KEY_UP)
	_check(app._key_target == point and app._key_prompt.text == Strap.ui("ui.key_invalid"),
		"Keyboard Settings can be operated from focus and preserves capture after a rejected key.")
	_press_key(KEY_ESCAPE)
	_check(app._key_target == -1 and app.save.state["settings"]["dispatch_keys"][point] == KEY_D,
		"Escape cancels a pending rebind.")
	_press_key(KEY_ENTER)
	_press_key(KEY_E)
	var reloaded := DispatchSave.new(PATH)
	_check(reloaded.state["settings"]["dispatch_keys"][point] == KEY_E
		and reloaded.state["settings"]["dispatch_keys"][DispatchKeys.EMERGENCY] == KEY_D,
		"Rebinding to a used key swaps the two actions and survives save reload.")
	var labels: Array[Node] = app.page.find_children("*", "CheckButton", true, false)
	(labels[0] as CheckButton).button_pressed = true
	app.save = DispatchSave.new(PATH)
	app._start(0, false)
	await process_frame
	app.shift._skip_radio()
	var exit: String = app.shift.model.active_exit("D")
	_press_key(KEY_D)
	_check(app.shift.model.active_exit("D") == exit, "The old key no longer changes the point.")
	_press_key(KEY_E, true)
	_check(app.shift.model.active_exit("D") == exit, "Modified browser shortcuts do not change the point.")
	_press_key(KEY_E)
	_check(app.shift.model.active_exit("D") != exit
		and app.shift.board.point_keys.get("D") == DispatchKeys.key_label(KEY_E),
		"The new key changes the correct point and matches the key on the board.")
	app._keyboard_settings()
	app._restore_dispatch_keys()
	_check(DispatchSave.new(PATH).state["settings"]["dispatch_keys"] == DispatchKeys.DEFAULTS,
		"Restoring keys persists the default layout.")
	app.save.setting("key_labels", false)
	app.save.setting("dispatch_keys", [KEY_E])
	_check(app.save.state["settings"]["dispatch_keys"] == DispatchKeys.DEFAULTS,
		"Invalid key arrays are normalized before an active shift can use them.")


func _press_key(code: int, control := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = control
	event.pressed = true
	root.push_input(event)
	var released := event.duplicate() as InputEventKey
	released.pressed = false
	root.push_input(released)


func _test_persian_campaign(app: Control) -> void:
	app.save.setting("text_scale", 1.3)
	app._apply_theme()
	app._keyboard_settings()
	await process_frame
	await process_frame
	var key_list := app._key_buttons[0].get_parent().get_parent() as ScrollContainer
	_check(app.page.get_combined_minimum_size().x <= app.size.x and key_list.size.y >= 135
		and app._key_buttons[DispatchKeys.FIRST_POINT].text.contains("۱"),
		"The keyboard editor fits compact Persian at 130% text and uses localized slot numbers.")
	for index: int in [15, 37, 47]:
		app._start(index, false)
		await process_frame
		await process_frame
		var shift: ShiftScreen = app.shift
		var first_ticket := shift.schedule.get_child(0) as Button
		var service := shift.model.pending[0]
		_check(shift._brief_text() != shift.rules["brief"] and shift.line_label.text != shift.story[0]["text"]
			and first_ticket.accessibility_name.contains(Strap.station(shift.rules, service.destination()))
			and first_ticket.alignment == HORIZONTAL_ALIGNMENT_RIGHT,
			"Persian shift %d shows a localized briefing, subtitle, and station sequence." % (index + 1))
		_check(app.page.get_combined_minimum_size().x <= app.size.x and first_ticket.size.y >= 48,
			"Persian shift %d fits the compact dispatch layout with large text." % (index + 1))
		_check(app.get_global_rect().encloses(shift.radio.card.get_global_rect()) and shift.radio_scroll.focus_mode == Control.FOCUS_ALL,
			"Persian shift %d keeps dialog controls on-screen with a scrollable subtitle panel." % (index + 1))
		if index == 15:
			first_ticket.pressed.emit()
			await process_frame
			await process_frame
			_check(service.calls.size() == 2 and shift.bulletin.text.contains("توقفگاه پیچک ‹ ایستگاه دریاچه"),
				"A tapped compact ticket reveals the complete Persian route and its stop order.")
			_check(app.get_global_rect().encloses(shift.radio.card.get_global_rect()),
				"Ticket inspection keeps the compact radio controls visible (radio bottom %.1f, viewport %.1f)." % [
					shift.radio.card.get_global_rect().end.y, app.size.y])
	app._shop(false)
	var card := app.page.find_child("Cosmetic_0_0", true, false) as Button
	var title_displayed := false
	var price_displayed := false
	var price := Strap.number(int(RailCatalog.item("0_0")["price"]))
	if card != null:
		for copy: Label in card.find_children("*", "Label", true, false):
			title_displayed = title_displayed or (copy.text == "قطار توت‌فرنگی" and copy.is_layout_rtl())
			price_displayed = price_displayed or (copy.text == price and copy.is_layout_rtl())
	_check(card != null and card.accessibility_name.contains(price) and title_displayed and price_displayed,
		"Persian cosmetic cards use native price digits and right-to-left reading order.")
	root.size = Vector2i(1280, 800)
	await process_frame
	app._start(47, false)
	await process_frame
	await process_frame
	var dispatcher: ShiftScreen = app.shift
	var desktop_tickets := dispatcher.schedule.get_parent() as ScrollContainer
	_check(not DeskStyle.compact and dispatcher.brief_button.visible
		and desktop_tickets.size.y >= 110, "Desktop Persian at 130% has room for tickets beside the final shift's briefing.")
	if "--persian-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var fixture := DispatchSave._blank()
		fixture["settings"]["lang"] = "fa"
		fixture["settings"]["text_scale"] = 1.3
		for index in range(47):
			fixture["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/persian-profile.save", fixture), "The Persian late-campaign browser fixture saves.")


func _test_brassbell(app: Control) -> void:
	app._start(26, false)
	await process_frame
	var shift: ShiftScreen = app.shift
	var model := shift.model
	var cycle := InputEventKey.new()
	cycle.pressed = true
	cycle.physical_keycode = KEY_D
	shift._unhandled_key_input(cycle)
	_check(model.active_exit("E") == "H" and model.turntable_progress("E") == 1.0,
		"The turntable can be set by keyboard with the clock stopped.")
	await _capture_brassbell("great-turntable")
	await process_frame
	shift.launch_button.pressed.emit()
	shift._unhandled_key_input(cycle)
	_check(model.active_exit("E") == "I" and model.turntable_progress("E") < 1.0 and model.is_locked("E"),
		"A turntable input during dispatch starts an interlocked rotation.")
	shift.pause_button.pressed.emit()
	var progress := model.turntable_progress("E")
	await process_frame
	_check(model.turntable_progress("E") == progress, "Pausing holds a turntable rotation at its current angle.")
	app.save.setting("motion", false)
	app._start(27, false)
	await process_frame
	shift = app.shift
	_check(shift.rules.get("market", false) and app.sound.previous_music == "6" and not shift.board.motion,
		"Night Market Mayhem selects the festive cue and honors reduced motion.")
	var market_board := shift.board as DispatchDiorama
	var shoppers := market_board.yard.story.people.visitors
	_check(shoppers.size() == 4, "Both Night Market platforms have their own shoppers in 3D.")
	if not shoppers.is_empty():
		var shopper = shoppers[0]
		shopper.present(1.0, true, false)
		var walk_step: Vector3 = shopper.person.position
		shopper.present(2.0, true, false)
		_check(walk_step.distance_to(shopper.person.position) > 0.08,
			"The shoppers move around the promenade with independent steps.")
		shopper.present(2.0, false, false)
		var still: Vector3 = shopper.person.position
		shopper.present(3.0, false, false)
		_check(still.is_equal_approx(shopper.person.position), "Reduced Motion holds the shopper poses.")
	_check(Market.SPRITES.get_size() == Vector2(420, 30) and Market._walk_frame(0.14) == 1
		and Market._walk_frame(0.24) == 2 and Market._walk_frame(0.385) == 3 and Market._walk_frame(0.48) == 0,
		"Both walker sets use their Aseprite key poses and 480 millisecond timing.")
	if "--capture-brassbell" in OS.get_cmdline_user_args():
		shift.board.motion = true
		shift._skip_radio()
		shift.launch_button.pressed.emit()
		for tick in range(55):
			shift.model.step()
		await _capture_brassbell("night-market")
	app.save.setting("motion", true)
	app._start(5, false)
	var festival_board := app.shift.board as DispatchDiorama
	_check(festival_board.yard.story.people.visitors.size() == 3,
		"Bellflower has a walking festival crowd on its promenade.")
	if "--brassbell-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var fixture := DispatchSave._blank()
		for index in range(26):
			fixture["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/turntable-profile.save", fixture), "The turntable fixture saves.")
		fixture["missions"]["26"] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/market-profile.save", fixture), "The night market fixture saves.")


func _capture_brassbell(name: String) -> void:
	if "--capture-brassbell" not in OS.get_cmdline_user_args():
		return
	if DisplayServer.get_name() == "headless":
		_check(false, "Brassbell capture requires the graphics renderer.")
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.get_size() == Vector2i(1280, 800)
		and frame.save_png("res://.scratch/%s.png" % name) == OK, "Rendered Brassbell screenshot at 1280 by 800.")


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		print("FAIL ", description)


func _select_locale(app: Control, language: String) -> bool:
	for control: Node in app.page.find_children("*", "OptionButton", true, false):
		var options := control as OptionButton
		for index in range(options.item_count):
			if options.get_item_metadata(index) == language:
				options.select(index)
				options.item_selected.emit(index)
				return true
	return false
