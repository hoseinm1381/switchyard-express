extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const SAVE := "res://.scratch/frostpeak-check.save"

var failures := 0
var capture := "--capture-frostpeak" in OS.get_cmdline_user_args()


func _initialize() -> void:
	call_deferred("_run")
	create_timer(18.0).timeout.connect(quit.bind(2))


func _run() -> void:
	_clean()
	if capture:
		root.size = Vector2i(1280, 800)
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(SAVE)
	await _mountain(app)
	await _single(app, 17, "E", "G", "tunnels")
	await _snowplow(app)
	await _ice(app)
	_mail(app)
	await _avalanche(app)
	await _single(app, 22, "E", "H", "viaduct")
	await _tower(app)
	if "--browser-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var profile: Dictionary = app.save.state.duplicate(true)
		profile["missions"].clear()
		for index in range(17):
			profile["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/frostpeak-profile.save", profile), "The browser fixture opens Twin Tunnels.")
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	_clean()
	print("FROSTPEAK %d failures; all eight shifts exercised" % failures)
	quit(1 if failures else 0)


func _mountain(app: Control) -> void:
	var shift := _launch(app, 16)
	var model := shift.model
	var freight: RailTrain = model.pending[0]
	var passenger: RailTrain = model.pending[1]
	var arrivals: Array[String] = []
	model.train_arrived.connect(func(train: RailTrain, _station: String, final_call: bool) -> void:
		if final_call:
			arrivals.append(train.service))
	while freight.next != "I" and not model.finished and model.time < 19.0:
		Driver.drive(model)
		if freight.node == "F" and freight.next.is_empty() and model.active_exit("F") != "I":
			model.cycle("F")
		model.step()
	_drive(model, model.time + 0.8)
	var grade_speed := RailTrain.SPEEDS["freight"] * float(model.data["slow"]["F/I"])
	_check(model.tracks_in_use.get("F/I") == freight and is_equal_approx(freight.velocity, grade_speed),
		"The freight is governed by the posted 43-percent pace on the grade.")
	await _capture("grade", shift)
	_drive(model)
	_check(model.won and model.optional_complete() and arrivals.find(passenger.service) < arrivals.find(freight.service),
		"The later passenger on the open shelf reaches its station before the freight climbing the grade.")


func _single(app: Control, index: int, near: String, far: String, name: String) -> void:
	var shift := _launch(app, index)
	var model := shift.model
	_check(model.single_section_occupant() == null, "The %s starts unoccupied." % name)
	while model.single_section_occupant() == null and not model.finished and model.time < 20.0:
		Driver.drive(model)
		model.step()
	var occupant := model.single_section_occupant()
	_check(occupant != null, "The live %s registers the first approach reservation." % name)
	var opposite := RailTrain.new({"id": "91", "at": 0.0, "kind": "passenger", "from": "C", "calls": ["L"]})
	var prior_signal := model.signals["C"]
	model.signals["C"] = true
	_check(model.entry_rule(opposite, "C", far) == &"conflict",
		"The opposite approach holds through the %s reservation." % name)
	model.signals["C"] = prior_signal
	var section := RailwayGraph.block(near, far)
	var directions := {}
	var pictured := false
	while not model.finished and model.time < 340.0:
		Driver.drive(model)
		model.step()
		var crossing := model.tracks_in_use.get(section) as RailTrain
		if crossing != null:
			directions[crossing.node] = true
			var covered := shift.board._stock_covered(crossing.position_on(model.graph))
			if not pictured and ((index == 17 and covered) or (index == 22 and crossing.fraction > 0.42)):
				pictured = true
				await _capture(name, shift)
	_check(pictured and model.won and model.optional_complete() and directions.has(near) and directions.has(far),
		"The %s clears at mastery and carries real traffic in both directions." % name)


func _snowplow(app: Control) -> void:
	var shift := _launch(app, 18)
	var model := shift.model
	_check(model.closure("D/G", "passenger") == &"repair" and model.closure("D/G", "snowplow") == &"",
		"The blocked spur admits maintenance while holding passenger services.")
	await _capture("snowdrift", shift)
	while not model.restored.has("D/G") and not model.finished and model.time < 24.0:
		Driver.drive(model)
		model.step()
	_check(model.closure("D/G", "passenger") == &"" and model.repairs == 1
		and shift.board.frostpeak.cleared_at.has("D/G") and shift.bulletin.text == Strap.ui("ui.snowdrift_cleared"),
		"The snowplow opens the upper spur and cues its spray and notice.")
	await _capture("snow-clear", shift)
	_drive(model)
	_check(model.won and model.optional_complete() and model.repairs == 1,
		"Later services cross and later snowplows do not pay for the same clearance again.")


func _ice(app: Control) -> void:
	var shift := _launch(app, 19)
	var model := shift.model
	while model.switch_locks.is_empty() and not model.finished and model.time < 20.0:
		Driver.drive(model)
		model.step()
	var node: String = model.switch_locks.keys()[0]
	var deadline: float = model.switch_locks[node]
	_check(model.ice_remaining(node) > 1.3 and not model.cycle(node), "Ice visibly counts down and temporarily refuses switching.")
	await _capture("ice", shift)
	_drive(model, deadline + RailDispatch.STEP)
	_check(model.ice_remaining(node) == 0.0 and shift.board.frostpeak.thawed_at.has(node),
		"The ice lock expires at the posted time and emits the thaw effect.")
	await _capture("thaw", shift)
	_drive(model)
	_check(model.won and model.optional_complete(), "Slippery Switches remains clearable at mastery.")


func _mail(app: Control) -> void:
	var model := _launch(app, 20).model
	_drive(model)
	_check(model.won and model.stars() == 3 and model.route_goals_met.has("01")
		and model.route_goals_met.has("05"), "Both scheduled mail routes earn mastery.")
	model = _launch(app, 20).model
	var first: RailTrain = model.pending[0]
	while first.call_index == 0 and not model.finished and model.time < 39.0:
		Driver.drive(model)
		if first.node == "D" and first.next.is_empty() and model.active_exit("D") != "E":
			model.cycle("D")
		model.step()
	_drive(model)
	_check(model.won and not model.optional_complete() and not model.route_goals_met.has("01")
		and model.route_goals_met.has("05") and DispatchSave.new(SAVE).mission_stars(20) == 3,
		"Using the longer shelf for the first mail run still clears and preserves earlier mastery.")


func _avalanche(app: Control) -> void:
	var shift := _launch(app, 21)
	var model := shift.model
	var warnings: Array[float] = []
	var record_warning := func() -> void: warnings.append(model.time)
	model.avalanche_warning.connect(record_warning)
	_drive(model, 4.0)
	_check(warnings == [4.0] and shift.bulletin.text == Strap.ui("ui.avalanche_warning_notice")
		and model.closure("D/G") == &"", "The first warning plays nine seconds before the snow closes the track.")
	await _capture("warning", shift)
	_drive(model, 14.1)
	_check(model.closure("D/G") == &"snow" and model.closure("E/G") == &"snow",
		"The first forecast closes both announced blocks.")
	_drive(model, 135.0)
	_check(warnings == [4.0, 135.0] and model.closure("D/G") == &"",
		"The final bank of services receives a separate warning ahead of the second wave.")
	_drive(model, 146.1)
	_check(model.closure("D/G") == &"snow" and model.closure("E/G") == &"snow",
		"Both blocks close again only after the second warning.")
	_drive(model)
	model.avalanche_warning.disconnect(record_warning)
	_check(model.won and model.optional_complete(), "The scheduled detours keep the avalanche shift clearable at mastery.")


func _tower(app: Control) -> void:
	var shift := _launch(app, 23)
	var model := shift.model
	var seen := {0: true}
	while not model.finished and model.time < 310.0:
		Driver.drive(model)
		model.step()
		var panels := shift.board.frostpeak.tower_panels(model)
		if not seen.has(panels):
			seen[panels] = true
			if panels == 3:
				await _capture("tower", shift)
	app.shift.close_moment()
	_check(model.won and model.repairs == 2 and seen.size() == 4 and app.story_scene != null
		and DispatchSave.new(SAVE).mission_stars(23) == 3,
		"Two repairs and tower calls progressively light three panels and open the saved chapter clue.")


func _launch(app: Control, index: int) -> ShiftScreen:
	app._start(index, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	return shift


func _drive(model: RailDispatch, until := 350.0) -> void:
	while not model.finished and model.time < until:
		Driver.drive(model)
		model.step()


func _capture(name: String, shift: ShiftScreen) -> void:
	if not capture:
		return
	shift._refresh()
	shift.board.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.save_png("res://.scratch/frostpeak-%s.png" % name) == OK,
		"%s produced a rendered viewport." % name)


func _clean() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)
