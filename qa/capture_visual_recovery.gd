extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const DRIVER := preload("res://qa/reference_driver.gd")
const LEGACY := "res://qa/baseline_2d/dispatch-v1.save"

var folder := ""
var app: Control
var failures := 0

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			folder = argument.trim_prefix("--shots=")
	if folder.is_empty():
		printerr("Pass --shots=<absolute output folder>.")
		quit(2)
		return
	call_deferred("_run")
	create_timer(180.0).timeout.connect(quit.bind(2))

func _run() -> void:
	app = MAIN.instantiate()
	root.add_child(app)
	await process_frame
	for resolution: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(844, 390)]:
		root.size = resolution
		root.position = Vector2i(0, 26)
		await process_frame
		await process_frame
		var output := folder.path_join("%dx%d" % [resolution.x, resolution.y])
		DirAccess.make_dir_recursive_absolute(output)
		await _sweep(output)
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	quit(int(failures > 0))

func _sweep(output: String) -> void:
	app.save = DispatchSave.new("user://visual-sweep.save")
	app.save.reset()
	app.save.state["coins"] = 230
	app._apply_language()
	app._apply_theme()
	app._home()
	await _shot(output, "01-main-menu")
	app.shop_group = 0
	app.selection = ""
	app._shop(true)
	await _shot(output, "09-garage-fresh")
	app._route_map()
	await _shot(output, "02-campaign")
	app._start(0, false)
	await _shot(output, "03-dialogue")
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	await _shot(output, "04-mission-brief")
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	_drive_to(shift.model, 8.0)
	if not shift.model.running.is_empty():
		shift._selected(shift.model.running.front())
	shift._refresh()
	await _shot(output, "05-gameplay-hud")
	shift._toggle_pause()
	await _shot(output, "06-pause")
	shift._toggle_pause()
	_drive_to(shift.model, 60.0)
	if shift.stage == "closing_moment":
		shift.close_moment()
	await _shot(output, "07-report-conversation")
	app._skip_voice()
	await _shot(output, "07-mission-result")
	app._settings()
	await _shot(output, "08-settings")
	app.selection = "0_3"
	app._shop(false)
	await _shot(output, "10-shop")
	app._confirm_purchase("0_3")
	await _shot(output, "11-purchase")
	for child: Node in app.get_children():
		if child is ConfirmationDialog:
			child.hide()
			child.queue_free()
	app._endless_map()
	await _shot(output, "12-endless-selection")
	var legacy := DispatchSave.new(LEGACY)
	app.save = DispatchSave.new("user://visual-sweep-legacy.save")
	app.save.state = legacy.state.duplicate(true)
	app.save.state["settings"]["lang"] = "en"
	app._apply_language()
	app._apply_theme()
	app._route_map(1)
	await _shot(output, "20-mission-selection")
	app._show_chapter(0)
	app.story_scene._begin_dialogue()
	await _shot(output, "21-chapter-dialogue")
	app._endless_map()
	await _shot(output, "22-endless-unlocked")
	app._start(0, true)
	shift = app.shift
	shift.launch_button.pressed.emit()
	shift.set_physics_process(false)
	_drive_to(shift.model, 105.0)
	if app.screen == "shift":
		app._results(shift.model)
	await _shot(output, "13-endless-result")
	app._commendations()
	await _shot(output, "14-achievements")
	app._journal()
	await _shot(output, "15-journal")
	app._show_conversation(app.story.section(0, "intro"), Strap.yard(app.campaign.missions[0], "title"), true)
	await _shot(output, "15-journal-conversation")
	app._credits()
	await _shot(output, "16-credits")
	for id: String in ["0_3", "0_8", "0_15", "5_3"]:
		app.shop_group = RailCatalog.item(id)["group"]
		app.selection = id
		app._shop(false)
		await _shot(output, "17-preview-" + id)
	app.save.state["settings"]["lang"] = "fa"
	app.save.state["settings"]["text_scale"] = 1.3
	app._apply_language()
	app._apply_theme()
	app.shop_group = 0
	app.selection = ""
	app._shop(true)
	await _shot(output, "18-garage-fa-large")
	app._start(15, false)
	await _shot(output, "19-dialogue-fa-large")
	if root.size == Vector2i(1600, 900):
		await _regional_yards(output)


func _regional_yards(output: String) -> void:
	app.save.state["settings"]["lang"] = "en"
	app.save.state["settings"]["text_scale"] = 1.0
	app._apply_language()
	app._apply_theme()
	for specification in [[2, 15.1, "23-whistlewood-ducks"], [11, 16.9, "24-fogbrook-bridge"],
			[17, 15.0, "25-frostpeak-tunnels"], [27, 15.1, "26-brassbell-market"],
			[39, 65.0, "27-stormwatch-crossing"], [41, 40.0, "28-heartline-lamps"]]:
		app._start(specification[0], false)
		var active: ShiftScreen = app.shift
		active._skip_radio()
		active.launch_button.pressed.emit()
		active.set_physics_process(false)
		_drive_to(active.model, specification[1])
		if not active.model.running.is_empty():
			active._selected(active.model.running.front())
		active._refresh()
		await _shot(output, specification[2])

func _drive_to(model: RailDispatch, limit: float) -> void:
	while not model.finished and model.time < limit:
		DRIVER.drive(model)
		model.step()

func _shot(output: String, name: String) -> void:
	for frame: int in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	for child: Node in app.get_children():
		if child is ConfirmationDialog and child.visible and child.get_texture() != null:
			var popup: Image = child.get_texture().get_image()
			if popup != null and not popup.is_empty():
				var center := (image.get_size() - popup.get_size()) / 2
				image.blit_rect(popup, Rect2i(Vector2i.ZERO, popup.get_size()), center)
	if image == null or image.is_empty() or image.save_webp(output.path_join(name + ".webp"), true, 0.86) != OK:
		printerr("Failed to capture " + name)
		failures += 1
	else:
		print("VISUAL SWEEP %s %s [%s]" % [name, image.get_size(), app.screen])


