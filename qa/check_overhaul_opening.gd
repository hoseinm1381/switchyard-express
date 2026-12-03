extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const PROFILE := "res://.scratch/overhaul-opening.save"

var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(200.0).timeout.connect(quit.bind(2))


func _run() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(PROFILE + suffix):
			DirAccess.remove_absolute(PROFILE + suffix)
	var app := MAIN.instantiate()
	root.add_child(app)
	app.save = DispatchSave.new(PROFILE)
	app._home()
	root.size = Vector2i(1280, 800)
	await process_frame
	var started := Time.get_ticks_msec()
	(app.page.find_child("BoardNextShift", true, false) as Button).pressed.emit()
	var shift: ShiftScreen = app.shift
	await process_frame
	_check(shift.radio.visible and shift.stage == "planning", "Radio is optional during planning.")
	_press(shift, "point", "D")
	_check(shift.model.active_exit("D") == "L", "The projected turnout changes before launch.")
	shift._skip_radio()
	shift.fast.pressed.emit()
	shift.launch_button.pressed.emit()
	while app.screen == "shift" and not shift.model.finished:
		await process_frame
	shift.close_moment()
	_check(app.screen == "results" and app.page.find_child("FailureTrackDiagram", true, false) != null,
		"The wrong-platform report marks the failed service on the network.")
	var retry := root.gui_get_focus_owner() as Button
	_check(retry != null and retry.text == Strap.ui("ui.retry"), "Retry receives keyboard focus after the incident.")
	if retry == null:
		quit(1)
		return
	retry.pressed.emit()
	_check(app.shift.stage == "planning" and not app.shift.radio.visible and app.shift.model.time == 0.0,
		"Retry restarts the timetable directly in planning.")
	for index in 3:
		shift = app.shift
		shift._skip_radio()
		if index > 0:
			shift.fast.pressed.emit()
		var model := shift.model
		var launch_at := Time.get_ticks_msec()
		var first_delivery := PackedInt64Array()
		var arrived := func(_train: RailTrain, _station: String, final_call: bool) -> void:
			if final_call and first_delivery.is_empty():
				first_delivery.append(Time.get_ticks_msec())
		model.train_arrived.connect(arrived)
		await process_frame
		shift.launch_button.pressed.emit()
		while not model.finished:
			await physics_frame
			var issue := func(action: String, node: String) -> bool:
				# Wait for the crossing to reopen before releasing the held first train.
				if index == 2 and action == "signal" and node == "A" and model.time < 8.0:
					return false
				return _press(shift, action, node)
			Driver.drive(model, issue)
		model.train_arrived.disconnect(arrived)
		_check(model.won, "The native control path completes shift %d." % (index + 1))
		_check(not first_delivery.is_empty(), "The native control path records its first delivery.")
		print("OPENING shift %d %.1fs simulation, %.1fs wall, first delivery %.1fs from launch"
			% [index + 1, model.time, (Time.get_ticks_msec() - launch_at) / 1000.0,
				(first_delivery[0] - launch_at) / 1000.0 if not first_delivery.is_empty() else -1.0])
		while app.screen == "shift" and shift.stage == "closing_moment":
			await process_frame
		if not model.won:
			break
		if index < 2:
			if app.conversation != null:
				app.conversation.skip.pressed.emit()
			var next := root.gui_get_focus_owner() as Button
			_check(next != null and next.text == Strap.ui("ui.next_mission"),
				"The passed shift report focuses the next mission.")
			if next == null or next.text != Strap.ui("ui.next_mission"):
				break
			next.pressed.emit()
	_check(app.save.next_mission() == 3 and DispatchSave.new(PROFILE).next_mission() == 3,
		"The uninterrupted opening survives profile reload.")
	print("OPENING %d failures, %.1fs wall with deliberate failure and retry" % [
		failures, (Time.get_ticks_msec() - started) / 1000.0])
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(PROFILE + suffix):
			DirAccess.remove_absolute(PROFILE + suffix)
	quit(int(failures > 0))


func _press(shift: ShiftScreen, action: String, node: String) -> bool:
	if action not in ["point", "signal"]:
		return false
	var signal_post := action == "signal"
	var before: Variant = shift.model.signals[node] if signal_post else shift.model.switches[node]
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = true
	input.position = (shift.board as DispatchDiorama).control_position(node, signal_post)
	shift.board._gui_input(input)
	return before != (shift.model.signals[node] if signal_post else shift.model.switches[node])


func _check(ok: bool, issue: String) -> void:
	if not ok:
		failures += 1
		printerr(issue)
