extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const DuckActivity := preload("res://shell/duck_activity.gd")
const Paths := preload("res://shell/yard3d/rail_paths.gd")
const DRIVER := preload("res://qa/reference_driver.gd")
const DIRECT := "G/J"
const STAGING := "E/F"

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new("res://.scratch/duck-parade-test.save")
	await _check_bank_walks(app)
	await _check_station_marks(app)
	await _check_unsafe_dispatch(app)
	var direct_time := await _play(app, false)
	var bypass_time := await _play(app, true)
	_check(bypass_time < direct_time, "The first departure benefits from staging even with a brief stop.")
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.free()
	await process_frame
	for extension in ["", ".backup", ".tmp"]:
		var fixture: String = "res://.scratch/duck-parade-test.save" + extension
		if FileAccess.file_exists(fixture):
			DirAccess.remove_absolute(fixture)
	print("DUCK PARADE %d issues" % failures)
	quit(int(failures > 0))


func _check_bank_walks(app: Control) -> void:
	app._start(2, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.set_physics_process(false)
	var board := shift.board as DispatchDiorama
	var model := shift.model
	await process_frame
	var ducks := board.yard.creek_ducks.multimesh
	var pre_dispatch := ducks.get_instance_transform(0)
	board._process(0.9)
	_check(is_zero_approx(model.time) and board.preparation_age >= 0.9,
		"The flock has an ambient clock while dispatch waits for the player.")
	_check(DisplayServer.get_name() == "headless" or not pre_dispatch.is_equal_approx(ducks.get_instance_transform(0)),
		"The rendered flock walks before dispatch starts.")
	shift.launch_button.pressed.emit()
	var safe := true
	for sample in range(371):
		model.time = 13.0 + sample * 0.2
		if model.closure(DIRECT) == &"ducks":
			continue
		var strength := board.bank_wander(false)
		for index in RailDispatch.DUCK_COUNT:
			var pose := DuckActivity.pose(index, model.duck_parade(DIRECT), false, strength, model.time,
				board.preparation_age, false, true)
			var center := board.yard.duck_center
			var at := center.origin + center.basis.x * pose.x * Paths.SCALE + center.basis.z * pose.y * Paths.SCALE
			for curve: Curve3D in board.yard.paths.blocks.values():
				safe = safe and curve.get_closest_point(at).distance_to(at) >= 0.375
	_check(safe, "The duck paths stay clear of both the direct route and staging bypass between parades.")
	for seconds in [12.999, 13.0, 29.999, 30.0, 38.999, 39.0, 65.999, 66.0]:
		model.time = seconds
		_check(board.bank_wander(model.closure(DIRECT) == &"ducks").x < 0.001,
			"The ducks are lined up at crossing handovers.")
	model.time = 21.0
	board._process(0.1)
	var before: Array[Vector3] = []
	for index in RailDispatch.DUCK_COUNT:
		before.append(ducks.get_instance_transform(index).origin)
	board._process(1.0)
	var distance := 0.0
	for index in RailDispatch.DUCK_COUNT:
		distance = maxf(distance, ducks.get_instance_transform(index).origin.distance_to(before[index]))
	_check(DisplayServer.get_name() == "headless" or distance > 0.10,
		"The flock visibly wanders between timed crossing windows.")
	shift._toggle_pause()
	var paused := board.ambient_age
	board._process(0.5)
	_check(is_equal_approx(paused, board.ambient_age), "Pausing keeps the flock in place.")
	board.motion = false
	board._process(0.1)
	var still := ducks.get_instance_transform(0)
	board._process(1.0)
	_check(still.is_equal_approx(ducks.get_instance_transform(0)),
		"Reduced Motion keeps the ducks at the bank between crossings.")
	shift._toggle_pause()


func _check_station_marks(app: Control) -> void:
	app._start(2, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	var model := shift.model
	var board := shift.board as DispatchDiorama
	while model.time < 4.75:
		model.step()
	board.sync_tick()
	shift._refresh()
	await process_frame
	await process_frame

	var train: RailTrain = model.running.front()
	var engine: Node3D = board.yard.consists[train].engine
	var input := InputEventMouseButton.new()
	input.position = board.screen_position(engine.position + Vector3.UP * 0.39)
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = true
	board._gui_input(input)
	_check(board.selected == train, "Clicking the running locomotive selects its service.")
	var route := model.preview(train)
	_check(route["station"] == "U" and route["status"] == &"hold"
		and board.station_mark("U", route["station"]) == DispatchBoard.DestinationMark.CORRECT
		and board.station_mark("M", route["station"]) == DispatchBoard.DestinationMark.NONE,
		"The booked terminus glows green even with the crossing signal on hold.")
	await _input(board, "point", "H", false)
	route = model.preview(train)
	_check(route["station"] == "M" and route["status"] == &"hold"
		and board.station_mark("M", route["station"]) == DispatchBoard.DestinationMark.WRONG
		and board.station_mark("U", route["station"]) == DispatchBoard.DestinationMark.BOOKED,
		"The new route points to red Bakery while booked Duckpond stays solid green.")
	await process_frame
	await process_frame
	var bakery: MeshInstance3D = board.station_meshes["M"].front()
	var duckpond: MeshInstance3D = board.station_meshes["U"].front()
	_check(bakery.material_overlay == board.station_overlays[DispatchBoard.DestinationMark.WRONG]
		and duckpond.material_overlay == board.station_overlays[DispatchBoard.DestinationMark.BOOKED]
		and board.station_roof["M"].y > 0.5,
		"The station meshes receive their red and green materials and the marker anchors at roof height.")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--marker-shot="):
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			var saved := frame.save_webp(argument.trim_prefix("--marker-shot="), true, 0.90)
			_check(saved == OK, "Capture the live misroute and booked station markers.")
	await _input(board, "point", "H", false)
	route = model.preview(train)
	_check(route["station"] == "U" and board.station_mark("U", route["station"]) == DispatchBoard.DestinationMark.CORRECT
		and board.station_mark("M", route["station"]) == DispatchBoard.DestinationMark.NONE,
		"Correcting the turnout updates the selected train without another click.")
	await process_frame
	await process_frame
	_check(bakery.material_overlay == null
		and duckpond.material_overlay == board.station_overlays[DispatchBoard.DestinationMark.CORRECT],
		"Correcting the turnout restores Bakery's materials and highlights Duckpond.")
	shift._selected(null)
	await process_frame
	await process_frame
	_check(duckpond.material_overlay == null and board.station_mark("U", "U") == DispatchBoard.DestinationMark.NONE,
		"Deselecting the train clears the marker and restores the depot materials.")


func _check_unsafe_dispatch(app: Control) -> void:
	app._start(2, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	var model := shift.model
	var board := shift.board as DispatchDiorama
	while model.time < 5.75:
		model.step()
		board.sync_tick()
	await process_frame
	await process_frame
	var ducks := board.yard.creek_ducks.multimesh
	var feet := board.yard.duck_feet.multimesh
	var first_pose := ducks.get_instance_transform(0)
	var first_step := feet.get_instance_transform(0)
	for tick in 13:
		model.step()
		board.sync_tick()
	await process_frame
	await process_frame
	shift._refresh()
	var second_pose := ducks.get_instance_transform(0)
	_check(DisplayServer.get_name() == "headless" or (first_pose.origin.distance_to(second_pose.origin) > 0.03
		and not first_pose.basis.is_equal_approx(second_pose.basis)
		and not first_step.is_equal_approx(feet.get_instance_transform(0))),
		"The flock advances with visible waddling and alternating steps.")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--crossing-shot="):
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			var saved := frame.save_webp(argument.trim_prefix("--crossing-shot="), true, 0.90)
			_check(saved == OK, "Capture the live duck crossing.")
	var train: RailTrain = model.running.front()
	await _input(board, "signal", "J", false)
	_check(model.signals["J"] and model.preview(train)["status"] == &"ducks",
		"Clearing the signal shows the danger on the train's route.")
	var entered := false
	while not model.finished and model.time < 13.0:
		model.step()
		if is_instance_valid(board):
			board.sync_tick()
		entered = entered or model.tracks_in_use.get(DIRECT) == train
	_check(entered and model.finished and not model.won and model.reason == &"duck_collision"
		and model.failed_service == "01" and model.closure(DIRECT) == &"ducks",
		"A released train enters the occupied crossing and loses the mission.")
	_check(shift.stage == "closing_moment" and shift.outcome.cue == &"duck_collision",
		"The collision starts the duck-crossing cinematic.")
	shift.close_moment()
	_check(app.screen == "results"
		and model.failure_point.is_equal_approx(model.graph.points["J"].lerp(model.graph.points["G"], 0.5)),
		"The loss report identifies the crossing.")
	print("DUCK PARADE unsafe release %.2fs, outcome %s" % [model.time, model.reason])


func _play(app: Control, bypass: bool) -> float:
	app._start(2, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	var model := shift.model
	var board := shift.board as DispatchDiorama
	var calls: Array[String] = []
	var first_time := [INF]
	var used_stage := false
	var held_at_stage := false
	var held_at_crossing := false
	var record := func(train: RailTrain, node: String, final_call: bool) -> void:
		if final_call:
			calls.append(node)
		if train.service == "01":
			first_time[0] = model.time
	model.train_arrived.connect(record)
	await process_frame
	_check(model.closure(DIRECT) == &"ducks" and model.graph.crossings.values().all(
		func(crossings: PackedStringArray) -> bool: return crossings.size() == 1),
		"The closed crossing is the only hazard and rails have no diamonds.")
	if bypass:
		await _input(board, "point", "D", true)
		await _input(board, "signal", "F", false)
	while not model.finished and model.time < 120.0:
		var first: RailTrain
		for train: RailTrain in model.running:
			if train.service == "01":
				first = train
				break
		if first != null:
			used_stage = used_stage or model.tracks_in_use.get(STAGING) == first
			held_at_stage = held_at_stage or first.node == "F" and first.waiting == &"hold"
			held_at_crossing = held_at_crossing or first.node == "J" and first.waiting == &"hold"
			if bypass and held_at_stage and first.delay >= 0.7 and not model.signals["F"]:
				await _input(board, "signal", "F", true)
		var hold := DRIVER.duck_signal_should_hold(model, DIRECT)
		if model.signals["J"] == hold:
			await _input(board, "signal", "J", false)
		var commands: Array[Array] = []
		DRIVER.drive(model, func(kind: String, node: String) -> bool:
			if kind == "point" and node in ["H", "I"] and not model.is_locked(node):
				commands.append([kind, node])
			return false)
		for command in commands:
			await _input(board, command[0], command[1], false)
		model.step()
		if is_instance_valid(board):
			board.sync_tick()
	_check(model.won and model.deliveries == 10 and model.stars() == 3 and model.optional_complete(),
		"All ten services meet deadlines and mastery. %s %s" % [model.reason, model.failed_service])
	_check("U" in calls and "L" in calls and "M" in calls, "Each destination received a booked train.")
	_check(used_stage and held_at_stage if bypass else held_at_crossing and not used_stage,
		"The first train used the selected route and actually waited at its signal.")
	print("DUCK PARADE %s first arrival %.2fs, total %.2fs, %.2fs holds, stops %s" %
		["staging" if bypass else "direct", first_time[0], model.time, model.total_delay, str(calls)])
	model.train_arrived.disconnect(record)
	return first_time[0]


func _input(board: DispatchDiorama, kind: String, node: String, touch: bool) -> void:
	await process_frame
	var at := board.control_position(node, kind == "signal")
	var target := board.pick(at, touch)
	_check(target.get("kind") == kind and target.get("id") == node, "Board control %s %s" % [kind, node])
	if touch:
		var tap := InputEventScreenTouch.new()
		tap.position = at
		tap.pressed = true
		board._gui_input(tap)
	else:
		var click := InputEventMouseButton.new()
		click.position = at
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		board._gui_input(click)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
