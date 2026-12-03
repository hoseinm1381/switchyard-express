extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const SAVE := "res://.scratch/heartline-check.save"

var compact_capture := "--capture-heartline-compact" in OS.get_cmdline_user_args()
var capture := compact_capture or "--capture-heartline" in OS.get_cmdline_user_args()
var failures := 0


func _initialize() -> void:
	call_deferred("_run")
	create_timer(18.0).timeout.connect(quit.bind(2))


func _run() -> void:
	_clean()
	if capture:
		root.size = Vector2i(844, 390) if compact_capture else Vector2i(1280, 800)
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(SAVE)
	await _survey(app)
	await _power(app)
	await _post(app)
	await _reunion(app)
	await _inspection(app)
	await _storm(app)
	await _midnight(app)
	await _festival(app)
	if "--browser-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var profile: Dictionary = app.save.state.duplicate(true)
		profile["missions"].clear()
		for index in range(41):
			profile["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/heartline-profile.save", profile), "The browser fixture opens Stations in the Dark.")
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	_clean()
	print("HEARTLINE %d failures; all eight shifts exercised" % failures)
	quit(1 if failures else 0)


func _survey(app: Control) -> void:
	var shift := _launch(app, 40)
	var model := shift.model
	var survey: RailTrain = model.pending[0]
	shift._selected(survey)
	_check(survey.cargo == "caretaker_survey" and shift.bulletin.text.contains(Strap.ui("cargo.caretaker_survey")),
		"The recovered survey is on the first maintenance ticket.")
	_until(model, func() -> bool: return shift.board.heartline.survey_arrived)
	_check(survey.call_index == 2 and model.restored.has("D/G") and model.restored.has("H/U")
		and shift.bulletin.text == Strap.ui("ui.heartline_survey_arrived"), "Two cleared approaches lead to the caretaker's actual survey delivery.")
	await _capture("survey", shift)
	_drive(model)
	_check(model.won and model.optional_complete(), "The survey shift clears at mastery.")


func _power(app: Control) -> void:
	var shift := _launch(app, 41)
	var model := shift.model
	var lights := shift.board.heartline.powered
	_check(lights.is_empty(), "All three stations start dark.")
	var expected: Array[String] = ["U", "M", "L"]
	_assert_windows(shift, expected)
	for i in range(expected.size()):
		_until(model, func() -> bool: return lights.size() > i)
		_check(lights.keys() == expected.slice(0, i + 1), "The repair tender lights station %s in timetable order." % expected[i])
		_assert_windows(shift, expected)
		if i == 1:
			await _capture("lights", shift)
	_drive(model)
	_check(model.won and model.repairs == 2 and model.optional_complete(), "The supplies follow the repaired power route to a clear.")


func _assert_windows(shift: ShiftScreen, stations: Array[String]) -> void:
	var board := shift.board as DispatchDiorama
	if board == null:
		return
	var story := board.yard.story
	story.present(board.heartline, false, board.ambient_age)
	for station: String in stations:
		var surfaces: Array = story.windows.get(station, [])
		_check(not surfaces.is_empty(), "Station %s has modelled window glass." % station)
		for slot: Array in surfaces:
			var part: MeshInstance3D = slot[0]
			var lit := part.get_surface_override_material(slot[1]) != story.dim
			_check(lit == board.heartline.powered.has(station), "Station %s 3D windows follow power delivery." % station)


func _post(app: Control) -> void:
	var shift := _launch(app, 42)
	var model := shift.model
	var letter: RailTrain = model.pending[0]
	_check(shift._ticket_stops(letter) == Strap.ui("ui.heartline_ticket_code") and letter.calls == PackedStringArray(["U", "M"]),
		"The printed wax and blue clue corresponds to the two actual stations.")
	_until(model, func() -> bool: return letter.call_index == 1)
	_check(shift.board.heartline.stamps.has("U") and not shift.board.heartline.stamps.has("M")
		and shift._ticket_stops(letter) == Strap.station(model.data, "M") and shift.bulletin.text == Strap.ui("ui.heartline_post_next"),
		"The first stamp reveals the next destination while the same letter is still on the train.")
	await _capture("post", shift)
	_drive(model)
	_check(model.won and shift.board.heartline.stamps.has("M") and model.optional_complete(),
		"The full recovered route can be dispatched at mastery.")


func _reunion(app: Control) -> void:
	var shift := _launch(app, 43)
	var model := shift.model
	var moment := shift.board.heartline
	_until(model, func() -> bool: return moment.supplies_arrived)
	_check(moment.supplies_arrived and not moment.wren_arrived, "The relief reaches Far Hearth before Wren.")
	_until(model, func() -> bool: return moment.wren_arrived)
	_check(moment.wren_arrived, "Wren's passenger service actually arrives at Far Hearth.")
	_drive(model)
	_check(model.won and model.optional_complete() and shift.stage == "closing_moment" and shift.radio.visible
		and shift.last_radio.get("id") == "44_3" and DispatchSave.new(SAVE).mission_stars(43) == 3,
		"The saved report starts on the live board with Elio's original greeting.")
	moment.finish_age = 2.2
	await _capture("reunion", shift)
	shift._radio_next()
	_check(shift.last_radio.get("id") == "44_4" and shift.radio.visible, "Wren answers before the report.")
	shift._radio_next()
	_check(shift.last_radio.get("id") == "44_5", "Elio explains the answering porch lamp.")
	shift._radio_next()
	_check(app.screen == "results" and _label(app.page, Strap.ui("ui.heartline_reunited")),
		"The last reunion line opens the saved report.")


func _inspection(app: Control) -> void:
	var shift := _launch(app, 44)
	var model := shift.model
	_until(model, func() -> bool: return shift.board.heartline.inspection_arrived)
	_check(shift.board.heartline.inspection_arrived and not model.won,
		"The equipment arrives before the full safety timetable earns authorization.")
	await _capture("inspection", shift)
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and _label(app.page, Strap.ui("ui.heartline_approved")),
		"Success records Slate's formal approval.")


func _storm(app: Control) -> void:
	var shift := _launch(app, 45)
	var model := shift.model
	_drive(model, 14.4)
	_check(model.closure("E/H") == &"flood" and model.closure("G/U") == &"bridge",
		"The last storm can close both the bridge and the low route at once.")
	var board := shift.board as DispatchDiorama
	if board != null:
		board.sync_tick()
		var flood: MeshInstance3D = board.yard.flooded_blocks.get("E/H")
		_check(flood != null and flood.visible, "The model's active flood fills the low cut in 3D.")
	await _capture("storm", shift)
	_drive(model)
	_check(model.won and model.restored.has("E/I") and model.optional_complete(),
		"The repair and all prioritized relief services can complete the last storm plan.")


func _midnight(app: Control) -> void:
	var shift := _launch(app, 46)
	var model := shift.model
	var visited := shift.board.heartline.midnight_calls
	var tracks := ["1", "4", "ending"]
	for i in range(tracks.size()):
		_until(model, func() -> bool: return visited.size() > i)
		_check(visited.size() == i + 1 and shift.sound.previous_music == tracks[i],
			"A genuine Midnight Train stop advances the soundtrack.")
		if i == 0:
			_check(shift.last_radio.get("id") == "47_3", "Pip's lamp reaction plays at Whistlewood.")
		elif i == 1:
			shift._radio_next()
			_check(shift.last_radio.get("id") == "47_4", "Elio's reaction queues for Brassbell.")
			await _capture("midnight", shift)
	_check(visited == ["U", "M", "L"], "The recorded first train visits all three destinations in order.")
	_drive(model)
	_check(model.won and model.optional_complete(), "The commemorative timetable remains clearable at mastery.")


func _festival(app: Control) -> void:
	var shift := _launch(app, 47)
	var model := shift.model
	_drive(model)
	_check(model.won and model.optional_complete() and shift.stage == "closing_moment"
		and DispatchSave.new(SAVE).mission_stars(47) == 3, "Final progress saves before the last-arrival celebration.")
	shift.board.heartline.finish_age = 1.41
	var board := shift.board as DispatchDiorama
	if board != null:
		_check(not shift.departure_panel.visible and not shift.fit_button.visible,
			"The 3D finale frees the yard from the completed departure list and view controls.")
		_check(board.yard.last_arrival != null and board.yard.finale_station == "L"
			and board.yard.last_arrival.engine.position.is_equal_approx(board.yard.paths.nodes["L"]),
			"The closing shot retains the actual last locomotive at Whistlewood Central.")
		board.yard.story.present(board.heartline, true, board.ambient_age)
		_check(board.yard.story.paper.visible
			and board.yard.story.paper_origin.is_equal_approx(board.yard.stations["L"].position),
			"The finale launches the 3D paper celebration from the last train's platform.")
		board.yard.story.present(board.heartline, false, board.ambient_age)
		_check(not board.yard.story.paper.visible, "Reduced motion hides the paper celebration.")
	await _capture("festival", shift)
	if capture:
		shift.report_button.pressed.emit()
	else:
		await create_timer(shift.board.heartline.finish_length + 0.2).timeout
	_check(app.screen == "results" and app.story_scene != null,
		"The celebration continues to the six-character finale after the timer or the report button.")


func _launch(app: Control, index: int) -> ShiftScreen:
	app._start(index, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	return shift


func _until(model: RailDispatch, predicate: Callable) -> void:
	while not model.finished and model.time < 75.0 and not predicate.call():
		Driver.drive(model)
		model.step()


func _drive(model: RailDispatch, until := 440.0) -> void:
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
	var suffix := "-compact" if compact_capture else ""
	_check(frame != null and frame.save_png("res://.scratch/heartline-%s%s.png" % [name, suffix]) == OK,
		"%s produced a gameplay frame." % name)


func _clean() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)
