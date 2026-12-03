extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const TRACE := "res://qa/baseline_2d/dispatch-traces.json"
const PROFILE := "res://.scratch/overhaul-controls.save"
const MISSIONS := [1, 8, 13, 16, 18, 24, 27, 32, 37, 40, 46, 48]

var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(64.0).timeout.connect(quit.bind(2))


func _run() -> void:
	_clean()
	var app := MAIN.instantiate()
	root.add_child(app)
	app.save = DispatchSave.new(PROFILE)
	var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRACE))
	for mission in MISSIONS:
		app._start(mission - 1, false)
		var shift: ShiftScreen = app.shift
		shift.set_physics_process(false)
		await process_frame
		shift._skip_radio()
		shift.launch_button.pressed.emit()
		var model := shift.model
		var board := shift.board as DispatchDiorama
		var expected: Dictionary = reference["mission-%02d" % mission]
		var commands: Array = expected["commands"]
		var cursor := 0
		for tick in int(expected["ticks"]):
			while cursor < commands.size() and int(commands[cursor][0]) == tick:
				var command: Array = commands[cursor]
				await process_frame
				var accepted := _apply(shift, board, command[1], command[2])
				_check(accepted == command[3], "Mission %d input diverged at tick %d" % [mission, tick])
				cursor += 1
			model.step()
			if model.finished:
				break
			board.sync_tick()
		_check(cursor == commands.size() and model.won and model.optional_complete(),
			"Mission %d completes at mastery through projected input" % mission)
		if shift.stage == "closing_moment":
			shift.report_button.pressed.emit()
		if mission % 8 == 0:
			_check(app.story_scene != null and app.save.mission_stars(mission - 1) == 3,
				"Mission %d saves mastery and reaches its chapter scene" % mission)
		print("CONTROLS shift %02d %d/%d commands, %d stars" % [mission, cursor, commands.size(), model.stars()])
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	_clean()
	print("CONTROLS %d missions, %d failures; accelerated reference clock, actual input handlers"
		% [MISSIONS.size(), failures])
	quit(int(failures > 0))


func _apply(shift: ShiftScreen, board: DispatchDiorama, action: String, node: String) -> bool:
	if action == "emergency":
		var before := shift.model.emergency_uses
		var event := InputEventKey.new()
		event.pressed = true
		event.physical_keycode = KEY_E
		shift._unhandled_key_input(event)
		return shift.model.emergency_uses > before
	var is_signal := action == "signal"
	var before: Variant = shift.model.signals[node] if is_signal else shift.model.switches[node]
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = board.control_position(node, is_signal)
	board._gui_input(click)
	return before != (shift.model.signals[node] if is_signal else shift.model.switches[node])


func _clean() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(PROFILE + suffix):
			DirAccess.remove_absolute(PROFILE + suffix)


func _check(ok: bool, issue: String) -> void:
	if not ok:
		failures += 1
		printerr(issue)
