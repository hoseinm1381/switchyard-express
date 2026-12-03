extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const DRIVER := preload("res://qa/reference_driver.gd")
const PROFILES := [&"wrong_station", &"deadline", &"collision", &"duck_collision", &"runaway", &"dead_end"]
const SAVE := "res://.scratch/outcome-check.save"

var failures := 0
var evidence := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--evidence="):
			evidence = argument.trim_prefix("--evidence=")
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(SAVE)
	app._home()
	await _capture("storybook-menu")
	app._start(2, false)
	await _capture("storybook-dispatch")
	var flags: Array[String] = []
	for rating in [1, 2, 3]:
		app._start(0, false)
		var shift: ShiftScreen = app.shift
		var result := shift.model
		var original := result.data
		result.data = original.duplicate(true)
		if rating != 3:
			result.data["challenge"] = "delay"
			result.data["target"] = -1.0
			result.data["par"] = INF if rating == 2 else -1.0
		shift._skip_radio()
		shift.launch_button.pressed.emit()
		shift.set_physics_process(false)
		for tick in 1800:
			if result.finished:
				break
			DRIVER.drive(result)
			result.step()
			if is_instance_valid(shift.board) and shift.board is DispatchDiorama:
				shift.board.sync_tick()
		_check(result.won and result.stars() == rating and app.save.mission_stars(0) == rating,
			"Victory %d uses its actual star tier and saves progress before the reveal." % rating)
		await _verify_shot(app, StringName("win_%d" % rating), rating)
		flags.append("win_%d" % rating)
		if rating == 2:
			await create_timer(shift.outcome.duration + 0.15).timeout
		else:
			shift.report_button.pressed.emit()
		_check(app.screen == "results", "Pressing the report control or finishing the shot opens results.")
	for failure in PROFILES:
		app._start(2 if failure == &"duck_collision" else 0, false)
		var shift: ShiftScreen = app.shift
		var profile: RailDispatch = shift.model
		shift._skip_radio()
		shift.launch_button.pressed.emit()
		var coins: int = app.save.coins()
		if failure == &"duck_collision":
			profile.toggle_signal("J")
			shift.set_physics_process(false)
			while not profile.finished and profile.time < 13.0:
				profile.step()
				shift.board.sync_tick()
		else:
			profile._finish(false, failure, "01", profile.graph.points["D"])
		await _verify_shot(app, failure, 0)
		flags.append(String(failure))
		shift.report_button.pressed.emit()
		_check(app.screen == "results" and app.save.coins() == coins
			and app.page.find_child("FailureTrackDiagram", true, false) != null,
			"The %s incident opens its track report without awarding coins." % failure)
	app._start(0, true)
	app.shift._skip_radio()
	app.shift.model._finish(false, &"congestion", "02", Vector2.INF)
	_check(app.shift.outcome != null and app.shift.outcome.cue == &"congestion",
		"A gridlocked endless yard presents the congestion incident.")
	app.shift.close_moment()
	var explained := false
	for label: Label in app.page.find_children("*", "Label", true, false):
		if label.text.contains(Strap.ui("failure.congestion.hint")):
			explained = true
	_check(explained, "The endless report explains how to recover from gridlock.")
	app.save.setting("motion", false)
	app.save.setting("effects", 0.0)
	app.sound.mix(app.save.state["settings"])
	app._start(0, false)
	app.shift.model._finish(false, &"deadline", "01", app.shift.model.graph.points["D"])
	_check(app.shift.outcome != null and not app.shift.outcome.animated and not app.sound.outcome.playing,
		"Reduced motion shows a still card and the Effects mute silences its stinger.")
	app.shift.close_moment()
	_check(AudioServer.get_bus_index(app.sound.outcome.bus) == AudioServer.get_bus_index(&"Effects"),
		"Stingers use the existing Effects bus.")
	app.sound.stop_all()
	await create_timer(0.4).timeout
	app.free()
	await process_frame
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)
	print("SHIFT OUTCOMES %s: %d issues" % [", ".join(flags), failures])
	quit(int(failures > 0))


func _verify_shot(app: Control, key: StringName, stars: int) -> void:
	var shift: ShiftScreen = app.shift
	var outcome = shift.outcome
	_check(outcome != null and outcome.cue == key and outcome.rating == stars
		and shift.stage == "closing_moment" and shift.report_button.visible and not shift.departure_panel.visible,
		"The %s cinematic owns dispatch until the report." % key)
	var clip := load("res://audio/outcomes/%s.ogg" % key) as AudioStream
	_check(clip != null and clip.get_length() > 2.0, "The %s cue has its own full-length score." % key)
	if DisplayServer.get_name() != "headless":
		_check(app.sound.outcome.playing and app.sound.outcome.stream == clip
			and AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")) < -9.0,
			"The %s stinger plays through the muted test driver with music ducking." % key)
	if not evidence.is_empty() and key in [&"win_2", &"win_3", &"duck_collision", &"deadline"]:
		await create_timer(1.52 if key != &"duck_collision" else 0.89).timeout
		_check(outcome.focus_point.is_finite() and outcome.card.modulate.a > 0.8
			and outcome.card.size.y < outcome.size.y * 0.72, "The card fits beside the subject.")
		await _capture(String(key))


func _capture(tag: String) -> void:
	if evidence.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame.save_webp(evidence.path_join(tag + ".webp"), true, 0.88) == OK, "Capture %s." % tag)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
