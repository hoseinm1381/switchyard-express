extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const TRACE := "res://qa/baseline_2d/dispatch-traces.json"
const PROFILE := "res://.scratch/diorama-pilot.save"
const SCREENSHOT := "res://.scratch/diorama-27.png"

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var app := MAIN.instantiate()
	root.add_child(app)
	app.save = DispatchSave.new(PROFILE)
	app._start(26, false)
	var shift: ShiftScreen = app.shift
	shift.set_physics_process(false)
	await process_frame
	await process_frame
	var board := shift.board as DispatchDiorama
	if board == null:
		_check(false, "Pass --diorama to run the pilot")
		quit(1)
		return
	var model := shift.model
	_check(board.yard.paths.blocks.size() == model.graph.crossings.size(), "Canonical block coverage")
	_check(board.yard.stations.size() == model.graph.stations.size(), "Station model coverage")
	_check(board.yard.switches.size() == model.switches.size(), "Switch model coverage")
	for node: String in model.switches:
		var hit := board.pick(board.control_position(node, false), true)
		_check(hit.get("kind") == "point" and hit.get("id") == node, "Touch point %s" % node)
	for node: String in model.signals:
		var hit := board.pick(board.control_position(node, true), false)
		_check(hit.get("kind") == "signal" and hit.get("id") == node, "Mouse signal %s" % node)
	await _test_touch_and_fit(shift, board)
	shift._skip_radio()
	shift._launch()
	var traces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRACE))
	var reference: Dictionary = traces["mission-27"]
	var commands: Array = reference["commands"]
	var command_index := 0
	var arrivals: Array = []
	var record := func(train: RailTrain, station: String, final_call: bool) -> void:
		arrivals.append([model.ticks, train.service, station, final_call])
	model.train_arrived.connect(record)
	var saw_rotation := false
	var saw_wagon_history := false
	var acknowledgments: Array[float] = []
	var sample_rendering := DisplayServer.get_name() != "headless"
	for tick in int(reference["ticks"]):
		while command_index < commands.size() and int(commands[command_index][0]) == tick:
			var command: Array = commands[command_index]
			var node: String = command[2]
			var signal_post: bool = command[1] == "signal"
			var before: Variant = model.signals[node] if signal_post else model.switches[node]
			await process_frame
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = board.control_position(node, signal_post)
			var sent := Time.get_ticks_usec()
			board._gui_input(click)
			var after: Variant = model.signals[node] if signal_post else model.switches[node]
			_check((before != after) == command[3], "Pressed %s at tick %d" % [node, tick])
			if sample_rendering and before != after:
				await RenderingServer.frame_post_draw
				acknowledgments.append((Time.get_ticks_usec() - sent) / 1000.0)
			command_index += 1
		model.step()
		if not model.finished:
			board.sync_tick()
			saw_rotation = saw_rotation or model.turntable_progress("E") < 1.0
			for train: RailTrain in board.yard.consists:
				saw_wagon_history = saw_wagon_history or not board.yard.consists[train].history.is_empty()
		if tick == 320 and "--capture" in OS.get_cmdline_user_args():
			shift._selected(model.running.front())
			shift._refresh()
			board.interpolation = 1.0
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			_check(frame != null and frame.save_png(SCREENSHOT) == OK, "Native gameplay capture")
	model.train_arrived.disconnect(record)
	if not acknowledgments.is_empty():
		acknowledgments.sort()
		print("ACK %d projected commands to next rendered frame, median %.1fms, p95 %.1fms, max %.1fms"
			% [acknowledgments.size(), acknowledgments[acknowledgments.size() / 2],
				acknowledgments[ceili(acknowledgments.size() * 0.95) - 1], acknowledgments.back()])
	_check(command_index == commands.size(), "All recorded inputs consumed")
	_check(saw_rotation and saw_wagon_history, "Turntable rotation and traveled-edge history exercised")
	_check(model.won and model.stars() == int(reference["stars"]) and model.optional_complete(),
		"Previously recorded inputs finish at mastery")
	_check(JSON.parse_string(JSON.stringify(arrivals)) == reference["arrivals"], "Per-tick arrival parity")
	_check(app.save.coins() == int(reference["reward"]) and app.save.mission_stars(26) == 3,
		"Live results persist the same mastery reward")
	await process_frame
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	for path in [PROFILE, PROFILE + ".backup", PROFILE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("DIORAMA 27: %d inputs, %d stop calls, %d ticks, %d stars, %d issues" %
		[command_index, arrivals.size(), model.ticks, model.stars(), failures])
	quit(int(failures > 0))


func _check(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		printerr(issue)


func _test_touch_and_fit(shift: ShiftScreen, board: DispatchDiorama) -> void:
	var model := shift.model
	var node := "E"
	var before := model.active_exit(node)
	var tapped_at := board.control_position(node, false)
	var tap := InputEventScreenTouch.new()
	tap.position = tapped_at
	tap.pressed = true
	board._gui_input(tap)
	var after := model.active_exit(node)
	_check(after != before, "Touch command aligns the turntable in planning")
	await process_frame
	var duplicate := InputEventMouseButton.new()
	duplicate.position = tapped_at
	duplicate.button_index = MOUSE_BUTTON_LEFT
	duplicate.pressed = true
	board._gui_input(duplicate)
	_check(model.active_exit(node) == after, "Synthesized mouse press does not repeat the touch")
	board.last_touch_time = -1000
	for step in range(model.graph.links[node].size() - 1):
		await process_frame
		shift._point(node)
	_check(model.active_exit(node) == before, "The reference alignment is restored")
	var original_size := board.yard.camera.size
	var scroll := InputEventMouseButton.new()
	scroll.position = tapped_at
	scroll.button_index = MOUSE_BUTTON_WHEEL_UP
	scroll.pressed = true
	board._gui_input(scroll)
	board._process(0.20)
	_check(board.yard.camera.size < original_size, "Wheel input zooms the board")
	board.reset_view()
	_check(is_equal_approx(board.yard.camera.size, original_size), "Fit returns to the original camera framing")
