extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const OUTPUT := "res://release/media/"
const PROFILE := "res://.scratch/store-capture.save"

var failed := false


func _initialize() -> void:
	_capture.call_deferred()
	create_timer(50.0).timeout.connect(quit.bind(2))


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT + "screenshots")
	root.size = Vector2i(1920, 1080)
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(PROFILE)
	Strap.use("en")
	app._apply_theme()
	app._home()
	await _save("screenshots/01-title")
	var button := app.page.find_child("BoardNextShift", true, false) as Button
	if button == null or not button.has_focus():
		_fail("Begin Story did not receive the title screen's initial focus.")
	else:
		button.pressed.emit()
		await process_frame
		var tutorial: ShiftScreen = app.shift
		if tutorial == null or not tutorial.radio.visible:
			_fail("Begin Story did not open the voiced tutorial.")
		else:
			await _save("screenshots/02-first-briefing")
			tutorial._skip_radio()
			tutorial.launch_button.pressed.emit()
			tutorial.set_physics_process(false)
			_drive(tutorial.model, 8.0)
			if not tutorial.model.running.is_empty():
				tutorial._selected(tutorial.model.running.front())
			await _save("screenshots/03-first-whistle")
			_drive(tutorial.model)
			tutorial.close_moment()
			if app.conversation != null:
				app.conversation.skip.pressed.emit()
			if app.screen != "results" or app.save.mission_stars(0) != 3:
				_fail("The fresh first shift did not save a three-star result.")
			else:
				await _save("screenshots/04-shift-report")
				app._home()
				if app.save.next_mission() != 1 or app.page.find_child("BoardNextShift", true, false).text != Strap.ui("ui.continue"):
					_fail("The title did not show Continue for the saved second shift.")
	app._route_map()
	await _save("screenshots/05-valley-route")
	app._shop(true)
	await _save("screenshots/06-garage")
	for shot: Array in [["The Silver Express", "07-fogbrook", 15.7], ["Twin Tunnels", "08-frostpeak", 12.3],
		["Night Market Mayhem", "09-brassbell", 15.1], ["First Rainfall", "10-stormwatch", 13.2],
		["Stations in the Dark", "11-heartline", 21.0], ["The Last Whistle", "12-last-arrival", INF]]:
		await _yard(app, shot[0], shot[1], shot[2])
	root.size = Vector2i(844, 390)
	await process_frame
	await process_frame
	app._home()
	await _save("compact-title")
	_check_title_buttons(app)
	app.save.state["settings"]["lang"] = "fa"
	app.save.state["settings"]["text_scale"] = 1.3
	app._apply_language()
	app._apply_theme()
	app._home()
	await _save("compact-persian-title")
	_check_title_buttons(app)
	app._start(15, false)
	await process_frame
	var localized_shift: ShiftScreen = app.shift
	localized_shift._selected(localized_shift.model.pending.front())
	await _save("compact-persian-dispatch")
	for language: String in ["fr", "en_XA", "en"]:
		app.save.state["settings"]["lang"] = language
		app._apply_language()
		app._apply_theme()
		app._home()
		await process_frame
		await process_frame
		_check_title_buttons(app)
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	for path in [PROFILE, PROFILE + ".backup", PROFILE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	quit(int(failed))


func _yard(app: Control, mission_title: String, name: String, at: float) -> void:
	var index := -1
	for entry: Dictionary in app.campaign.missions:
		if entry["title"] == mission_title:
			index = app.campaign.missions.find(entry)
			break
	if index < 0:
		_fail("No campaign yard named %s." % mission_title)
		return
	app._start(index, false)
	await process_frame
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	_drive(shift.model, at)
	if is_inf(at):
		if shift.stage != "closing_moment" or not shift.model.won:
			_fail("Finale marks were not earned on the active board.")
			return
		shift.board.heartline.finish_age = 1.50
	else:
		if shift.model.finished or shift.model.running.is_empty():
			_fail("No traffic at the planned screenshot in %s." % mission_title)
			return
		shift._selected(shift.model.running.back())
	shift._refresh()
	await _save("screenshots/" + name)


func _check_title_buttons(app: Control) -> void:
	for button: Button in app.page.find_children("*", "Button", true, false):
		if not app.get_global_rect().encloses(button.get_global_rect()):
			_fail("%s is clipped in compact %s." % [button.text, Strap.locale])


func _drive(model: RailDispatch, at := INF) -> void:
	while not model.finished and model.time < minf(at, 330.0):
		Driver.drive(model)
		model.step()


func _save(name: String) -> void:
	for frame in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(OUTPUT + name + ".png") != OK:
		_fail("Could not save %s." % name)
	else:
		print("STORE CAPTURE %s %s" % [name, image.get_size()])


func _fail(message: String) -> void:
	failed = true
	printerr(message)
