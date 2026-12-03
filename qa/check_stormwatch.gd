extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const Stormwatch := preload("res://shell/stormwatch_moments.gd")
const SAVE := "res://.scratch/storm-check.save"

var failures := 0
var capture := "--capture-stormwatch" in OS.get_cmdline_user_args()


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
	await _flood(app)
	await _clinic(app)
	await _fire(app)
	await _blackout(app)
	await _runaway(app)
	await _convoy(app)
	await _school(app)
	await _crossing(app)
	if "--browser-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var profile: Dictionary = app.save.state.duplicate(true)
		profile["missions"].clear()
		for index in range(34):
			profile["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/brigade-profile.save", profile), "The browser fixture opens The Fire Brigade Express.")
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	_clean()
	print("STORMWATCH %d failures; all eight shifts exercised" % failures)
	quit(1 if failures else 0)


func _flood(app: Control) -> void:
	var shift := _launch(app, 32)
	var model := shift.model
	var revised := false
	for entry: Dictionary in app.story.section(32, "intro"):
		if entry["id"] == "33_1":
			revised = ValleyStory.voice(entry, "en") != null and ValleyStory.subtitle(entry).begins_with("A little rain")
	_check(revised, "Bramble's revised rain cue loads with its caption.")
	_drive(model, 9.0)
	_check(model.closure("D/G") == &"" and model.closure("E/I") == &"", "The flood forecast precedes both closures.")
	_drive(model, 11.1)
	_check(model.closure("D/G") == &"flood" and model.closure("E/I") == &"flood"
		and shift.board.stormwatch.status(model, &"storm_flood").contains(Strap.number(2)), "Both forecast low tracks become visibly flooded.")
	await _capture("flood", shift)
	_drive(model, 38.1)
	_check(model.closure("D/G") == &"" and model.closure("E/I") == &"", "Both tracks reopen on schedule.")
	_drive(model)
	_check(model.won and model.optional_complete(), "The high routes can handle the disruption.")


func _clinic(app: Control) -> void:
	var shift := _launch(app, 33)
	var model := shift.model
	var rescue := Stormwatch.next_priority(model, "rescue")
	shift._selected(rescue)
	_check(rescue.cargo == "clinic_medicine" and shift.bulletin.text.contains(Strap.ui("cargo.clinic_medicine")),
		"The first rescue ticket identifies the urgent medicine.")
	await _capture("clinic", shift)
	while rescue.call_index == 0 and not model.finished and model.time < rescue.deadline:
		Driver.drive(model)
		model.step()
	_check(rescue.call_index == 1 and shift.board.stormwatch.medicine_calls == 1
		and shift.bulletin.text == Strap.ui("ui.medicine_arrived"), "The real clinic call completes the first medicine delivery.")
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and _label(app.page, Strap.ui("ui.medicine_arrived")),
		"The shift saves mastery and records the medicine delivery.")


func _fire(app: Control) -> void:
	var shift := _launch(app, 34)
	var model := shift.model
	var scene := shift.board.stormwatch
	_check(not scene.workshop_safe and scene.hydrant_calls == 0, "The workshop begins waiting for the brigade.")
	while scene.hydrant_calls == 0 and not model.finished and model.time < 34.0:
		Driver.drive(model)
		model.step()
	_check(scene.hydrant_calls == 1 and not scene.workshop_safe and shift.bulletin.text == Strap.ui("ui.workshop_water_filled"),
		"The first brigade stops for water before the workshop changes state.")
	await _capture("fire", shift)
	_drive(model)
	_check(model.won and model.optional_complete() and scene.workshop_safe and shift.stage == "closing_moment"
		and DispatchSave.new(SAVE).mission_stars(34) == 3, "The restored workshop celebrates after progress saves.")
	await _capture("workshop", shift)
	shift.report_button.pressed.emit()
	_check(app.screen == "results" and _label(app.page, Strap.ui("ui.workshop_safe")), "The report records the crew reunion.")


func _blackout(app: Control) -> void:
	var shift := _launch(app, 35)
	var model := shift.model
	_drive(model, 9.0)
	_check(model.closure("H/M") == &"power" and model.signal_faulted("D")
		and shift.board.stormwatch.status(model, &"storm_blackout") == Strap.ui("ui.lanterns_backup"),
		"The recurring outage activates the lantern notice over a live manual signal.")
	await _capture("blackout", shift)
	_drive(model, 14.1)
	_check(model.closure("H/M") == &"" and model.signal_faulted("D"), "Returned power preserves the west gate's manual rules.")
	_drive(model)
	_check(model.won and model.optional_complete(), "The backup lantern timetable clears safely.")


func _runaway(app: Control) -> void:
	var shift := _launch(app, 36)
	var model := shift.model
	var freight := Stormwatch.next_priority(model, "runaway")
	while freight.next != "L" and not model.finished and model.time < 30.0:
		Driver.drive(model)
		model.step()
	_check(not model.runaway_in_brake_zone(freight), "Entering the siding alone does not satisfy the brake stripe.")
	shift._emergency()
	_check(not freight.intervention, "A premature brake leaves the runaway unstopped.")
	_drive(model)
	_check(model.finished and model.reason == &"runaway", "Missing the window fails the rescue.")
	shift = _launch(app, 36)
	model = shift.model
	freight = Stormwatch.next_priority(model, "runaway")
	while not model.runaway_in_brake_zone(freight) and not model.finished and model.time < 30.0:
		Driver.drive(model)
		model.step()
	shift._refresh()
	_check(model.runaway_in_brake_zone(freight) and not shift.emergency.disabled and shift.emergency.text == Strap.ui("ui.brake_now"),
		"The real stripe opens the same window on the board and the Emergency button.")
	await _capture("runaway", shift)
	shift.emergency.pressed.emit()
	_check(freight.intervention and shift.bulletin.text == Strap.ui("ui.runaway_braking"), "The timely emergency action arrests the freight.")
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and shift.board.stormwatch.runaway_saved
		and _label(app.page, Strap.ui("ui.runaway_secured")), "One timely stop rescues the driver and achieves mastery.")


func _convoy(app: Control) -> void:
	var shift := _launch(app, 37)
	var model := shift.model
	_check(model.closure("G/U", "rescue") == &"repair" and model.closure("E/H", "maintenance") == &"",
		"Relief trains wait while maintenance can enter the storm break.")
	while model.repairs < 2 and not model.finished and model.time < 35.0:
		Driver.drive(model)
		model.step()
	_check(model.restored.has("G/U") and model.restored.has("E/H"), "The separate crews reopen both routes.")
	await _capture("convoy", shift)
	_drive(model)
	_check(model.won and model.repairs == 2 and model.optional_complete(), "The relief convoy reaches mastery with exactly two repairs.")


func _school(app: Control) -> void:
	var shift := _launch(app, 38)
	var model := shift.model
	var reunion := shift.board.stormwatch
	_check(reunion.school_expected > 3 and reunion.school_home == 0, "The reunion tally includes the authored school services across all phases.")
	_drive(model)
	_check(model.won and model.optional_complete() and reunion.school_home == reunion.school_expected
		and shift.stage == "closing_moment" and DispatchSave.new(SAVE).mission_stars(38) == 3,
		"The families celebrate when all school services have reached both stops.")
	await _capture("reunion", shift)
	shift.report_button.pressed.emit()
	_check(app.screen == "results" and _label(app.page, Strap.ui("ui.school_reunion")), "The report records the safe reunion.")


func _crossing(app: Control) -> void:
	var shift := _launch(app, 39)
	var model := shift.model
	var survey: RailTrain = model.pending[0]
	_check(survey.cargo == "storm_survey" and survey.deadline == 39.0, "The survey ticket has the bridge cutoff.")
	while survey.call_index == 0 and not model.finished and model.time < survey.deadline:
		Driver.drive(model)
		model.step()
	_check(survey.call_index == 1 and shift.board.stormwatch.archive_safe and model.time < survey.deadline,
		"The archive case physically crosses to High Archive before the long closure.")
	_drive(model, 39.1)
	_check(model.closure(Stormwatch.SPAN) == &"bridge", "The advertised crossing window closes.")
	await _capture("crossing", shift)
	_drive(model, 54.1)
	_check(model.closure(Stormwatch.SPAN) == &"", "The temporary bridge closure ends on schedule.")
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and app.story_scene != null and _label(app.page, Strap.ui("ui.survey_arrived")),
		"The crossing preserves the survey result and opens the final chapter clue.")


func _launch(app: Control, index: int) -> ShiftScreen:
	app._start(index, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	return shift


func _drive(model: RailDispatch, until := 450.0) -> void:
	while not model.finished and model.time < until:
		Driver.drive(model)
		model.step()


func _label(page: Control, fragment: String) -> bool:
	for child: Label in page.find_children("*", "Label", true, false):
		if child.text.contains(fragment):
			return true
	return false


func _capture(name: String, shift: ShiftScreen) -> void:
	if not capture:
		return
	shift._refresh()
	shift.board.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.save_png("res://.scratch/storm-%s.png" % name) == OK, "%s produced a gameplay frame." % name)


func _clean() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)
