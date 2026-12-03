extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const Fogbrook := preload("res://shell/fogbrook_moments.gd")
const SAVE := "res://.scratch/fogbrook-check.save"

var failures := 0
var capture := "--capture-fogbrook" in OS.get_cmdline_user_args()


func _initialize() -> void:
	call_deferred("_run")
	create_timer(16).timeout.connect(quit.bind(2))


func _run() -> void:
	_clean()
	if capture:
		root.size = Vector2i(1280, 800)
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(SAVE)
	await _mist(app)
	await _orchard(app)
	_express(app)
	await _bridge(app)
	await _ivy(app)
	await _fault(app)
	_midnight(app)
	_letter(app)
	if "--browser-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var profile: Dictionary = app.save.state.duplicate(true)
		profile["missions"].clear()
		for index in range(11):
			profile["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write("res://.scratch/bridge-profile.save", profile), "The browser fixture opens The Opening Bridge.")
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	_clean()
	print("FOGBROOK %d failures; all eight shifts exercised" % failures)
	quit(1 if failures else 0)


func _mist(app: Control) -> void:
	var shift := _launch(app, 8)
	var model := shift.model
	_drive(model, 11.0)
	_check(shift.board.fogbrook != null and model.tracks_in_use.size() > 0 and model.signals.has("E"),
		"The mist renders over scenery while the occupied tracks and entrance signal remain available.")
	await _capture("mist", shift)
	_drive(model)
	_check(model.won and model.optional_complete(), "Into the Mist reaches mastery with the existing schedule.")


func _orchard(app: Control) -> void:
	var shift := _launch(app, 9)
	var model := shift.model
	var train: RailTrain = model.pending[0]
	var ticket := shift.schedule.get_child(0) as Button
	ticket.pressed.emit()
	_check(train.cargo == "fragile_peaches" and shift.bulletin.text.contains(Strap.ui("cargo.fragile_peaches")),
		"The freight uses the localized fragile cargo manifest.")
	_drive(model, 7.0)
	_check(model.running.has(train) and model.closure("D/G") == &"flood" and not model.fragile_delivery_safe,
		"The early fruit service faces the flooded block and begins without a bonus.")
	_drive(model, train.deadline)
	_check(model.fragile_delivery_safe and train.call_index == 1, "Routing the peach crates safely and on time earns the bonus.")
	await _capture("orchard", shift)
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.stars() == 3 and _label(app.page, Strap.ui("ui.peaches_safe")),
		"The intact peaches earn mastery and appear on the shift report.")
	shift = _launch(app, 9)
	model = shift.model
	train = model.pending[0]
	_drive(model, 7.0)
	_check(model.emergency_stop() and train.used_emergency, "Emergency braking marks the moving fruit service.")
	_drive(model)
	app.shift.close_moment()
	_check(model.won and not model.optional_complete() and _label(app.page, Strap.ui("ui.peaches_bruised")),
		"The same orchard timetable clears with a lower award when the fragile crates were emergency braked.")
	_check(DispatchSave.new(SAVE).mission_stars(9) == 3, "A later missed bonus preserves the player's earlier orchard mastery.")


func _express(app: Control) -> void:
	var shift := _launch(app, 10)
	var model := shift.model
	var local: RailTrain = model.pending[0]
	var express: RailTrain = model.pending[1]
	var deliveries: Array[String] = []
	model.train_arrived.connect(func(train: RailTrain, _station: String, final_call: bool) -> void:
		if final_call:
			deliveries.append(train.service))
	while express.call_index == 0 and not model.finished and model.time < express.deadline:
		Driver.drive(model)
		if model.signals["A"]:
			model.toggle_signal("A")
		model.step()
	_drive(model)
	_check(express.kind == "express" and RailTrain.SPEEDS[&"express"] > RailTrain.SPEEDS[&"freight"]
		and express.call_index == express.calls.size() and local.call_index == local.calls.size()
		and deliveries.find(express.service) < deliveries.find(local.service),
		"The priority express arrives before the goods service despite its later departure.")
	_check(model.won and model.optional_complete(), "Silver Express remains clearable at mastery.")


func _bridge(app: Control) -> void:
	var shift := _launch(app, 11)
	var model := shift.model
	var first_order: Array[String] = []
	var mail_first_times: Dictionary = {}
	var record_mail_first := func(train: RailTrain, dock: String, final_call: bool) -> void:
		if dock == "U" and final_call:
			first_order.append(train.service)
			mail_first_times[train.service] = model.time
	model.train_arrived.connect(record_mail_first)
	shift._refresh()
	_check(shift.phase_label.text == Strap.ui("ui.forecast_closes").format({
		"hazard": Strap.ui("hazard.bridge"), "time": Strap.ui("ui.short_seconds") % "3"}),
		"The departure board forecasts the first lift before the span closes.")
	_check(app.sound._under_pressure, "An imminent bridge lift requests the tension layer.")
	_check(model.closure(Fogbrook.BRIDGE) == &"", "The bridge starts laid for the first approach.")
	_drive(model, 6.3)
	shift._refresh()
	_check(not app.sound._under_pressure, "The bridge countdown returns to the regional score after the lift starts.")
	_check(model.closure(Fogbrook.BRIDGE) == &"bridge" and not model.tracks_in_use.has(Fogbrook.BRIDGE)
		and Fogbrook._salute_frame(0.5) == 2 and Fogbrook._salute_frame(0.9) == 0,
		"The scheduled lift leaves a free span for the captain's timed salute.")
	await _capture("bridge", shift)
	_drive(model, 10.1)
	_check(model.closure(Fogbrook.BRIDGE) == &"", "The span reopens to trains at the authored deadline.")
	_drive(model, 22.2)
	_check(model.closure(Fogbrook.BRIDGE) == &"bridge", "The bridge repeats its operating cycle.")
	_drive(model)
	model.train_arrived.disconnect(record_mail_first)
	_check(model.won and model.optional_complete(), "The original passenger and freight windows still support mastery.")
	_check(first_order.slice(0, 2) == ["01", "03"], "The first opening serves the mail before the freight.")
	var mail_first_delay := model.total_delay

	shift = _launch(app, 11)
	model = shift.model
	var freight_first_order: Array[String] = []
	var freight_first_times: Dictionary = {}
	var record_freight_first := func(train: RailTrain, dock: String, final_call: bool) -> void:
		if dock == "U" and final_call:
			freight_first_order.append(train.service)
			freight_first_times[train.service] = model.time
	model.train_arrived.connect(record_freight_first)
	await process_frame
	shift.board.signal_pressed.emit("D")
	_check(not model.signals["D"], "The player can hold mail on the west approach.")
	while freight_first_order.is_empty() and not model.finished and model.time < 30.0:
		Driver.drive(model, func(action: String, node: String) -> bool:
			match action:
				"signal": return node != "D" and model.toggle_signal(node)
				"point": return model.cycle(node)
			return false)
		model.step()
	shift._selected(model.running[0] if not model.running.is_empty() else null)
	await _capture("bridge-freight-first", shift)
	await process_frame
	shift.board.signal_pressed.emit("D")
	_drive(model)
	model.train_arrived.disconnect(record_freight_first)
	_check(model.won and model.optional_complete() and freight_first_order.slice(0, 2) == ["03", "01"],
		"Holding mail gives freight the bridge first and still earns mastery.")
	_check(freight_first_times.get("03", INF) < mail_first_times.get("03", 0.0)
		and mail_first_times.get("01", INF) < freight_first_times.get("01", 0.0)
		and model.total_delay > mail_first_delay, "Both priority choices advance the chosen train and have a cost.")
	print("BRIDGE mail first %.1fs holds, arrival mail/freight %.1f/%.1f; freight first %.1fs holds, arrival mail/freight %.1f/%.1f"
		% [mail_first_delay, mail_first_times.get("01", -1), mail_first_times.get("03", -1),
			model.total_delay, freight_first_times.get("01", -1), freight_first_times.get("03", -1)])
	var legacy := DispatchSave.new("res://qa/baseline_2d/dispatch-v1.save")
	var earlier: Dictionary = legacy.state["missions"]["11"]
	var original_time := float(earlier["time"])
	var coins := legacy.coins()
	var versioned_path := SAVE + ".bridge"
	_check(DispatchSave._write(versioned_path, legacy.state), "Stage the original 0.1.14 record.")
	var updated := DispatchSave.new(versioned_path)
	_check(updated.settle(11, model) == 0, "Bridge replay pays no duplicate first-clear or mastery reward.")
	var reloaded := DispatchSave.new(versioned_path)
	var record: Dictionary = reloaded.state["missions"]["11"]
	_check(reloaded.coins() == coins and reloaded.mission_stars(11) == 3 and record["record_revision"] == 2
		and is_equal_approx(record["earlier_timings"]["1"], original_time)
		and is_equal_approx(record["time"], model.time), "Old and revised bridge times survive reload as distinct records.")
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(versioned_path + suffix):
			DirAccess.remove_absolute(versioned_path + suffix)


func _ivy(app: Control) -> void:
	var shift := _launch(app, 12)
	var model := shift.model
	_check(model.closure("H/U") == &"repair" and not shift.ivy_clue_reported, "The hidden platform begins with a blocked approach.")
	await _capture("ivy-covered", shift)
	while not shift.ivy_clue_reported and not model.finished and model.time < 45.0:
		Driver.drive(model)
		model.step()
	_check(model.restored.has("H/U") and model.repairs == 1 and shift.ivy_clue_reported
		and shift.bulletin.text == Strap.ui("ui.ivy_clock_clue"), "Maintenance frees the spur, and the first mail run finds Elio's clock.")
	await _capture("ivy-open", shift)
	_drive(model)
	app.shift.close_moment()
	_check(model.won and _label(app.page, Strap.ui("ui.ivy_clock_clue")), "The shift report keeps the recovered clue visible.")


func _fault(app: Control) -> void:
	var shift := _launch(app, 13)
	var model := shift.model
	var restore_at: float = model.data["fault_until"]
	_check(model.signal_faulted("D") and not model.signals["D"] and not model.signal_faulted("E"),
		"The manual west post starts at HOLD while other posts retain protection.")
	_drive(model, 14.0)
	_check(model.closure("E/G") == &"power", "The independent power isolation starts on schedule.")
	await _capture("fault", shift)
	_drive(model, 18.1)
	_check(model.closure("E/G") == &"" and model.signal_faulted("D"), "Feeder power returns before the signal interlock.")
	_drive(model, restore_at - RailDispatch.STEP)
	_check(model.signal_faulted("D"), "Manual protection is required until the announced instant.")
	_drive(model, restore_at + RailDispatch.STEP)
	_check(not model.signal_faulted("D"), "The interlock restores at the posted time.")
	await _capture("fault-clear", shift)
	_drive(model)
	_check(model.won and model.optional_complete(), "The Fogbrook fault timetable remains clearable at mastery.")
	var before := RailDispatch.new(model.data)
	var after := RailDispatch.new(model.data)
	after.time = restore_at
	var exposed := _conflict_at_west_signal(before)
	var protected := _conflict_at_west_signal(after)
	_check(before.reason == &"collision" and not after.finished and protected.waiting == &"conflict"
		and exposed.next.is_empty(), "Before restoration a bad signal release can fail the shift. After restoration the interlock holds.")


func _conflict_at_west_signal(model: RailDispatch) -> RailTrain:
	var train := RailTrain.new({"id": "01", "at": 0.0, "kind": "mail", "from": "D", "calls": ["U"]})
	var conflicting := RailTrain.new({"id": "02", "at": 0.0, "kind": "freight", "from": "B", "calls": ["M"]})
	model.nodes_in_use[model.active_exit("D")] = conflicting
	model.signals["D"] = true
	model._advance(train)
	return train


func _midnight(app: Control) -> void:
	var model := _launch(app, 14).model
	_drive(model)
	_check(model.won and model.optional_complete() and model.total_delay <= float(model.data["target"]),
		"The midnight diamond earns its efficiency bonus through the real hold budget.")


func _letter(app: Control) -> void:
	var model := _launch(app, 15).model
	var packet: RailTrain = model.pending[0]
	while packet.call_index == 0 and not model.finished and model.time < packet.scheduled + 20.0:
		Driver.drive(model)
		model.step()
	_check(packet.calls == PackedStringArray(["U", "M"]) and packet.call_index == 1 and model.running.has(packet),
		"The same engine collects at Ivy Halt before continuing to the lake.")
	_drive(model)
	app.shift.close_moment()
	_check(model.won and model.optional_complete() and app.story_scene != null,
		"Delivering the packet completes Fogbrook and opens Elio's voiced letter.")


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
	_check(frame != null and frame.save_png("res://.scratch/fogbrook-%s.png" % name) == OK,
		"%s produced a rendered viewport." % name)


func _label(page: Control, fragment: String) -> bool:
	for child: Label in page.find_children("*", "Label", true, false):
		if child.text.contains(fragment):
			return true
	return false


func _clean() -> void:
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)
