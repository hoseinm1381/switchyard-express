extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const SAVE := "res://.scratch/whistlewood-check.save"

var failures := 0
var capture := "--capture-whistlewood" in OS.get_cmdline_user_args()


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
	await _whistle(app)
	await _closing(app, 1, &"bakery", "U")
	await _ducks(app)
	await _closing(app, 3, &"sleepy", "M")
	_mixup(app)
	await _closing(app, 5, &"bellflower", "U")
	await _postbag(app)
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	_clean()
	print("WHISTLEWOOD %d failures; seven opening shifts exercised" % failures)
	quit(1 if failures else 0)


func _whistle(app: Control) -> void:
	app._start(0, false)
	var shift: ShiftScreen = app.shift
	var moments = shift.board.opening_moments
	shift._radio_next()
	shift._radio_next()
	_check(moments.cue == &"" and shift.last_radio.get("id") == "01_2", "Pip's setup precedes the whistle.")
	shift._radio_next()
	_check(moments.cue == &"whistle", "The whistle can play on the opening radio cue.")
	moments.advance(0.4)
	await _capture("whistle", shift)
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	_check(moments.age >= 0.4, "Dispatch does not repeat an earlier whistle.")
	shift.set_physics_process(false)
	_drive(shift.model)
	app._start(0, false)
	shift = _launch(app)
	_check(shift.board.opening_moments.cue == &"whistle", "Launching after skipping dialogue still cues the whistle.")


func _closing(app: Control, index: int, cue: StringName, station: String) -> void:
	if cue == &"sleepy" and not capture:
		app.save.setting("motion", false)
	app._start(index, false)
	var shift := _launch(app)
	var model := shift.model
	var moments = shift.board.opening_moments
	var coins: int = app.save.coins()
	while model.deliveries == 0 and not model.finished and model.time < 180.0:
		Driver.drive(model)
		model.step()
	_check(moments.cue == (&"bakery" if cue == &"bakery" else &"") and not moments.awake,
		"%s reacts at the intended arrival." % cue)
	_drive(model)
	_check(model.won and app.screen == "shift" and shift.stage == "closing_moment" and shift.report_button.visible,
		"%s holds the finished board with a report control." % cue)
	var persisted := DispatchSave.new(SAVE)
	_check(persisted.mission_stars(index) == 3 and persisted.coins() == coins + 115,
		"%s saves mastery and its reward before the last animation." % cue)
	_check(moments.cue == cue and moments.at == model.graph.points[station],
		"%s plays at the intended platform." % cue)
	if cue == &"sleepy":
		_check(moments.awake and (capture or not shift.board.motion), "The stationmaster wakes with either motion setting.")
	if capture:
		moments.advance(0.67)
		shift.board.queue_redraw()
		await _capture(String(cue), shift)
	match cue:
		&"bakery":
			shift.report_button.pressed.emit()
		&"sleepy":
			app._exit_shift()
			app.save.setting("motion", true)
		&"bellflower":
			await create_timer(shift.outcome.duration + 0.2).timeout
	_check(app.screen == "results" and app.save.coins() == coins + 115,
		"%s opens its report without repeating the payout." % cue)


func _ducks(app: Control) -> void:
	app._start(2, false)
	var shift := _launch(app)
	var model := shift.model
	var crossing := RailwayGraph.block("J", "G")
	_check(model.closure(crossing) == &"ducks", "The parade starts with the crossing closed.")
	_drive(model, 15.0)
	_check(model.closure(crossing) == &"", "The crossing opens while the parade continues onto the platform.")
	shift.board.queue_redraw()
	await _capture("ducks", shift)
	_drive(model)
	_check(model.won, "The redesigned parade timetable remains clearable.")


func _mixup(app: Control) -> void:
	app._start(4, false)
	var shift := _launch(app)
	var model := shift.model
	model.cycle("E")
	var coins: int = app.save.coins()
	while not model.finished and model.time < 180.0:
		model.step()
	_check(model.reason == &"wrong_station" and model.failed_stop == "M" and model.expected_stop == "U",
		"The wrong platform records both the actual and booked stations.")
	var report := Strap.ui("ui.station_mismatch").format({"actual": Strap.station(model.data, "M"),
		"expected": Strap.station(model.data, "U")})
	shift.close_moment()
	_check(app.screen == "results" and app.save.coins() == coins and _has_label(app.page, report),
		"The failed service places both stations in the report and leaves the balance alone.")
	_check(app.conversation != null and app.conversation.visible
		and app.conversation.line_label.text.contains("Platform three is not the bakery."),
		"Wren’s recorded reprimand opens in the report conversation.")
	app._skip_voice()
	var replay: Array = app.page.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
		return button.text == Strap.ui("ui.replay_conversation"))
	_check(replay.size() == 1, "The reprimand remains available after the conversation closes.")
	if replay.size() == 1:
		replay[0].pressed.emit()
		_check(app.conversation != null and app.conversation.line_label.text.contains("Platform three"),
			"The report replay opens the same speech bubble.")


func _postbag(app: Control) -> void:
	app._start(6, false)
	var shift: ShiftScreen = app.shift
	var ticket := shift.schedule.get_child(0) as Button
	var train := ticket.get_meta("train") as RailTrain
	var moments = shift.board.opening_moments
	ticket.pressed.emit()
	_check(train.kind == "passenger" and train.cargo == "sealed_postbag"
		and shift.bulletin.text.contains(Strap.ui("cargo.sealed_postbag")) and not moments.photo_found,
		"The manifest identifies the sealed postbag before its passenger service has delivered it.")
	shift = _launch(app)
	var model := shift.model
	_drive(model, 4.1)
	shift.board.train_selected.emit(train)
	_check(model.running.has(train) and shift.bulletin.text.contains(Strap.ui("cargo.sealed_postbag")),
		"The same manifest is available by selecting the moving passenger engine.")
	while model.deliveries == 0 and not model.finished and model.time < 180.0:
		Driver.drive(model)
		model.step()
	_check(moments.photo_found and moments.cue == &"postbag" and moments.at == model.graph.points["M"],
		"Delivering the postbag to the old sorting office uncovers the photograph.")
	moments.advance(0.67)
	shift.board.queue_redraw()
	await _capture("postbag", shift)
	_drive(model)
	app.shift.close_moment()
	_check(model.won and _has_label(app.page, Strap.ui("ui.postbag_photo")), "The cleared report presents the recovered photo.")
	var has_photo := false
	for child: TextureRect in app.page.find_children("*", "TextureRect", true, false):
		has_photo = has_photo or (child.texture != null and child.texture.resource_path == "res://art/chapter_01.jpg")
	_check(has_photo, "The recovered photo is the illustration also used by the chapter clue.")


func _launch(app: Control) -> ShiftScreen:
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	return shift


func _drive(model: RailDispatch, until := 360.0) -> void:
	while not model.finished and model.time < until:
		Driver.drive(model)
		model.step()


func _has_label(parent: Node, fragment: String) -> bool:
	for child: Label in parent.find_children("*", "Label", true, false):
		if child.text.contains(fragment):
			return true
	return false


func _capture(name: String, shift: ShiftScreen) -> void:
	if not capture:
		return
	shift._refresh()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.save_png("res://.scratch/whistlewood-%s.png" % name) == OK,
		"%s produces a real rendered frame." % name)


func _clean() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)
