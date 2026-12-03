extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const Brassbell := preload("res://shell/brassbell_moments.gd")
const SAVE := "res://.scratch/brassbell-check.save"

var capture := "--capture-city" in OS.get_cmdline_user_args()
var failures := 0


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
	await _arrival(app)
	await _priority(app, true)
	await _priority(app, false)
	_turntable_and_market(app)
	await _clock(app)
	await _inspection(app)
	await _challenge(app)
	await _archive(app)
	if "--browser-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var profile: Dictionary = app.save.state.duplicate(true)
		profile["missions"].clear()
		for index in range(31):
			profile["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/archive-profile.save", profile), "The browser fixture opens The Impossible Timetable.")
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	_clean()
	print("BRASSBELL %d failures; all eight shifts exercised" % failures)
	quit(1 if failures else 0)


func _arrival(app: Control) -> void:
	var shift := _launch(app, 24)
	var model := shift.model
	_check(Brassbell.occupied_approaches(model) == 0, "The central approach display starts clear.")
	_drive(model, 12.0)
	_check(Brassbell.occupied_approaches(model) > 0 and model.running.size() >= 2,
		"The central approach display reflects the live blocks beneath simultaneous arrivals.")
	await _capture("arrival", shift)
	_drive(model)
	_check(model.won and model.optional_complete(), "Brassbell's opening timetable clears at mastery.")


func _priority(app: Control, express_first: bool) -> void:
	var shift := _launch(app, 25)
	var model := shift.model
	var freight: RailTrain = model.pending[0]
	var express: RailTrain = model.pending[1]
	_check(Brassbell.express(model) == express and express.deadline == 23.0, "The first priority marker comes from the express ticket deadline.")
	var arrivals: Array[String] = []
	model.train_arrived.connect(func(train: RailTrain, _station: String, final_call: bool) -> void:
		if final_call:
			arrivals.append(train.service))
	if express_first:
		while express.call_index == 0 and not model.finished and model.time < express.deadline:
			Driver.drive(model)
			if model.signals["B"]:
				model.toggle_signal("B")
			model.step()
			if capture and is_equal_approx(model.time, 8.0):
				await _capture("priority", shift)
	_drive(model)
	var order := arrivals.find(express.service) < arrivals.find(freight.service)
	_check(model.won and model.optional_complete() and express.call_index == 1 and freight.call_index == 1 and order == express_first,
		"The priority yard clears at mastery with the %s delivered first." % ("express" if express_first else "freight"))


func _turntable_and_market(app: Control) -> void:
	var model := _launch(app, 26).model
	_check(model.turntables == PackedStringArray(["E"]) and model.graph.links["E"].size() == 3,
		"The rotating bridge keeps its authored three exits.")
	_drive(model)
	_check(model.won and model.optional_complete(), "The Great Turntable clears at mastery.")
	var shift := _launch(app, 27)
	model = shift.model
	_check(model.closure("G/U") == &"platform" and shift.sound.previous_music == "6", "Lantern Market starts with its restriction and festive audio.")
	_drive(model, 10.1)
	_check(model.closure("H/M") == &"platform", "The Spice Arcade window uses its own timing.")
	_drive(model)
	_check(model.won and model.optional_complete(), "Night Market Mayhem clears at mastery.")


func _clock(app: Control) -> void:
	var shift := _launch(app, 28)
	var model := shift.model
	_check(float(model.data["mastery_clock"]) == 420.0, "The city clock uses a seven-minute target.")
	_drive(model, 258.0)
	_check(model.closure("E/H") == &"", "The planned outage has advance warning while the block is open.")
	await _capture("clock", shift)
	_drive(model, 275.1)
	_check(model.closure("E/H") == &"power", "The outage closes exactly the posted block.")
	_drive(model, 283.1)
	_check(model.closure("E/H") == &"", "Power returns after the posted eight seconds.")
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and model.time <= 420.0 and _label(app.page, Strap.ui("ui.clock_met")),
		"A real clear beats the seven-minute target and records it.")
	shift = _launch(app, 28)
	model = shift.model
	var last_mail: RailTrain = model.pending.back()
	while not model.finished and model.time < 490.0:
		Driver.drive(model)
		if last_mail.node == "F" and last_mail.next.is_empty() and model.active_exit("F") != "E":
			model.cycle("F")
		if last_mail.node == "E" and last_mail.next.is_empty() and model.time < 421.0 and model.signals["E"]:
			model.toggle_signal("E")
		model.step()
	app.shift.close_moment()
	_check(model.won and model.time > 420.0 and not model.optional_complete() and _label(app.page, Strap.ui("ui.clock_missed"))
		and DispatchSave.new(SAVE).mission_stars(28) == 3, "Overtime still clears the shift and preserves earlier mastery.")


func _inspection(app: Control) -> void:
	var shift := _launch(app, 29)
	var model := shift.model
	_check(model.signal_faulted("D") and not model.signals["D"], "The inspected west post starts in manual hold.")
	_drive(model, 14.0)
	await _capture("inspection", shift)
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and model.signal_faulted("D") and _label(app.page, "Slate’s safety record"),
		"The inspection records safe arrivals after a successful full timetable.")
	var conflict := RailDispatch.new(model.data)
	var approaching := RailTrain.new({"id": "91", "at": 0.0, "kind": "mail", "from": "D", "calls": ["M"]})
	var occupying := RailTrain.new({"id": "92", "at": 0.0, "kind": "passenger", "from": "C", "calls": ["M"]})
	conflict.nodes_in_use["H"] = occupying
	_check(conflict.entry_rule(approaching, "D", "H") == &"hold", "Manual HOLD protects the owned block.")
	conflict.toggle_signal("D")
	conflict._advance(approaching)
	_check(conflict.finished and conflict.reason == &"collision", "An unsafe manual release fails the safety inspection.")


func _challenge(app: Control) -> void:
	var shift := _launch(app, 30)
	var model := shift.model
	_drive(model, 13.0)
	_check(model.closure("H/M") == &"platform" and model.closure("E/I") == &"", "The platform window closes before the crew route.")
	await _capture("challenge", shift)
	_drive(model, 25.0)
	_check(model.closure("H/M") == &"" and model.closure("E/I") == &"maintenance", "The crew closure starts on its own schedule.")
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and _label(app.page, "Slate’s safety record"),
		"The advanced timetable earns its safety report and investigation dialogue.")


func _archive(app: Control) -> void:
	var shift := _launch(app, 31)
	var model := shift.model
	var archive_train: RailTrain = model.pending[0]
	var opener: Dictionary = app.story.section(31, "intro")[0]
	_check(opener["id"] == "32_1" and ValleyStory.voice(opener, "en") != null, "The archive introduction loads Nix's revised voice clip.")
	_check(shift._ticket_stops(archive_train).contains(Strap.ui("ui.archive_unlisted")) and not model.archive_revealed,
		"The two-stop archive ticket begins with its second station unlisted.")
	await _capture("archive-sealed", shift)
	while not model.archive_revealed and not model.finished and model.time < 25.0:
		Driver.drive(model)
		model.step()
	_check(model.archive_revealed and archive_train.call_index == 1 and model.running.has(archive_train)
		and shift._ticket_stops(archive_train) == Strap.station(model.data, "M")
		and shift.bulletin.text == Strap.ui("ui.archive_stamp"), "The real first stop stamps the ticket and reveals the same train's next destination.")
	await _capture("archive-open", shift)
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and app.story_scene != null
		and DispatchSave.new(SAVE).mission_stars(31) == 3 and _label(app.page, Strap.ui("ui.archive_stamp")),
		"The archived route saves mastery, preserves the stamped note, and opens the second ledger.")


func _launch(app: Control, index: int) -> ShiftScreen:
	app._start(index, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	return shift


func _drive(model: RailDispatch, until := 490.0) -> void:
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
	_check(frame != null and frame.save_png("res://.scratch/brassbell-%s.png" % name) == OK,
		"%s produced the rendered viewport." % name)


func _clean() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)
