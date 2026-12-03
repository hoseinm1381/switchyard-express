extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const DRIVER := preload("res://qa/reference_driver.gd")
const LEGACY := "res://qa/baseline_2d/dispatch-v1.save"
const Layouts := [
	[Vector2i(1280, 800), "en", 1.0], [Vector2i(1920, 1080), "fr", 1.15],
	[Vector2i(2560, 1080), "fa", 1.3], [Vector2i(1024, 768), "en_XA", 1.3],
	[Vector2i(844, 390), "en", 1.0], [Vector2i(844, 390), "fa", 1.3],
	[Vector2i(640, 360), "fr", 1.3], [Vector2i(640, 360), "en_XA", 1.3],
	[Vector2i(640, 360), "fa", 1.3], [Vector2i(1280, 720), "en", 1.15],
]

var app: Control
var profile: DispatchSave
var completed: Dictionary
var pristine: Dictionary
var issues: Dictionary[String, String] = {}
var trims: Dictionary[String, String] = {}
var states := 0
var lines := 0
var scenario := ""
var configuration := ""
var captures := ""
var selected_layout := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			captures = argument.trim_prefix("--shots=")
		elif argument.begins_with("--layout="):
			selected_layout = argument.trim_prefix("--layout=")
	call_deferred("_run")
	create_timer(600.0).timeout.connect(quit.bind(2))


func _run() -> void:
	root.gui_embed_subwindows = true
	app = MAIN.instantiate()
	root.add_child(app)
	profile = DispatchSave.new("user://ui-layout-audit.save")
	pristine = profile.state.duplicate(true)
	completed = DispatchSave.new(LEGACY).state.duplicate(true)
	app.save = profile
	var resize_only := "--resize-only" in OS.get_cmdline_user_args()
	for variant: Array in ([] if resize_only else Layouts):
		configuration = "%dx%d-%s-%d" % [variant[0].x, variant[0].y, variant[1], roundi(variant[2] * 100)]
		if not selected_layout.is_empty() and configuration != selected_layout:
			continue
		root.size = variant[0]
		if not captures.is_empty():
			root.position = Vector2i(0, 25)
		await _frames()
		if root.size != variant[0]:
			_issue("Window resize", str(root.size))
		await _set_profile(pristine, variant)
		await _menus(true)
		await _set_profile(completed, variant)
		await _menus(false)
		await _workshop()
		await _story()
		if "--menus-only" not in OS.get_cmdline_user_args():
			await _yards()
			await _ratings()
		print("UI LAYOUT ", configuration, " · ", states, " cumulative states")
	if resize_only or selected_layout.is_empty():
		await _resize_open_dialogs()
	for key in issues:
		print("LAYOUT ", key, " · ", issues[key])
	if "--trims" in OS.get_cmdline_user_args():
		for key in trims:
			print("TRIM ", key, " · ", trims[key])
	print("UI LAYOUT ", states, " states, ", lines, " dialogue lines, ", issues.size(), " layout issues, ", trims.size(), " distinct text trims")
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	for path in [profile.location, profile.location + ".backup", profile.location + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	quit(int(states == 0 or not issues.is_empty()))


func _set_profile(source: Dictionary, variant: Array) -> void:
	profile.state = source.duplicate(true)
	profile.state["settings"]["lang"] = variant[1]
	profile.state["settings"]["text_scale"] = variant[2]
	profile.state["settings"]["motion"] = false
	profile.state["settings"]["subtitles"] = true
	app._apply_language()
	app._apply_theme()
	await _frames()


func _menus(fresh: bool) -> void:
	app._home()
	await _check("home-fresh" if fresh else "home-continue", true)
	app._route_map()
	await _check("campaign-map", true)
	app._endless_map()
	await _check("endless-locked" if fresh else "endless-unlocked", true)
	app._journal()
	await _check("journal-empty" if fresh else "journal-filled", true)
	app._commendations()
	await _check("achievements-empty" if fresh else "achievements-earned", true)
	if fresh:
		return
	for region in 6:
		app._route_map(region)
		await _check("chapter-%d" % (region + 1), region == 4)
	app._settings()
	await _check("settings", true)
	app._confirm(Strap.ui("ui.reset_all_progress_and_settings_on_this_device"), func() -> void: pass)
	await _check("reset-confirmation", true)
	_close_dialog()
	app._keyboard_settings()
	await _check("keyboard", true)
	app._choose_dispatch_key(0)
	await _check("keyboard-capture", true)
	app._credits()
	await _check("credits", true)


func _workshop() -> void:
	for garage in [true, false]:
		for group in RailCatalog.GROUPS.size():
			app.shop_group = group
			app.selection = ""
			app._shop(garage)
			await _check("%s-group-%d" % [app.screen, group], group == 0)
			for item: Dictionary in RailCatalog.group_items(group):
				app._select_item(item["id"], garage)
				await _check("%s-item-%s" % [app.screen, item["id"]])
		app.shop_group = 0
		app.selection = "0_3"
		app._shop(garage)
		if garage:
			app._open_engine_parts("", true)
			await _check("starter-workbench", true)
			_close_dialog()
			app._open_engine_parts("0_3", true)
			await _check("engine-workbench", true)
		else:
			app._confirm_purchase("0_3")
			await _check("purchase", true)
		_close_dialog()


func _story() -> void:
	app._journal()
	for region in 6:
		app._show_chapter(region)
		await _check("clue-%d" % region, region == 5)
		var chapter: ChapterScene = app.story_scene
		chapter._begin_dialogue()
		await _check("chapter-conversation-%d" % region, region == 5)
		app._close_story_scene()
	# All journal dialogue is replayable even when subtitles are turned off.
	for index in app.campaign.missions.size():
		var entries: Array = app.story.section(index, "intro") + app.story.section(index, "outro")
		if entries.is_empty():
			continue
		app._show_conversation(entries, Strap.yard(app.campaign.missions[index], "title"), true)
		var conversation: Control = app.conversation
		for step in entries.size():
			conversation.show_line(entries[step], step + 1, entries.size(), Strap.ui("ui.close"))
			await _check("conversation-%02d" % (index + 1), index == 2 and step == 0)
			lines += 1
		app._skip_voice()


func _yards() -> void:
	for index in app.campaign.missions.size():
		app._start(index, false)
		var shift: ShiftScreen = app.shift
		shift.set_physics_process(false)
		if shift.radio.visible:
			await _check("yard-dialogue-%02d" % (index + 1), index == 0)
			shift._skip_radio()
		await _check("plan-%02d" % (index + 1), index in [2, 28, 47])
		shift._show_brief()
		await _check("brief-%02d" % (index + 1), index in [2, 28, 47])
		_close_dialog(shift)
		shift._launch()
		var model := shift.model
		while not model.finished and model.running.is_empty() and model.time < 45:
			DRIVER.drive(model)
			model.step()
		if not model.running.is_empty():
			shift._selected(model.running.front())
		shift._refresh()
		await _check("dispatch-%02d" % (index + 1), index in [2, 28, 47])
		shift._toggle_pause()
		await _check("pause-%02d" % (index + 1), index == 2)
		shift._toggle_pause()
		if model.data.has("phases"):
			# Exercise the authored display states independently of routing success.
			for phase: Dictionary in model.data["phases"]:
				model.time = float(phase["at"]) + 0.1
				shift._refresh()
				await _check("phase-%02d" % (index + 1))
		app._route_map()
		model.finished = true
		model.won = true
		model.deliveries = model.total
		model.on_time = model.total
		app._results(model)
		app._close_story_scene()
		app._skip_voice()
		await _check("success-%02d" % (index + 1), index in [2, 28, 47])
	for index in 6:
		app._start(index if index < 5 else Operations.FESTIVAL_MAP, true, index == 5)
		var shift: ShiftScreen = app.shift
		shift.set_physics_process(false)
		shift._launch()
		await _check("endless-dispatch-%d" % index, index == 5)
		var model := shift.model
		app._endless_map()
		app._results(model)
		await _check("endless-report-%d" % index, index == 5)
	var fails := {"wrong_station": 1, "duck_collision": 2, "deadline": 11,
		"collision": 16, "runaway": 34, "dead_end": 47}
	for reason: String in fails:
		app._start(fails[reason], false, false, true)
		app.shift.set_physics_process(false)
		var model: RailDispatch = app.shift.model
		model.finished = true
		model.reason = StringName(reason)
		model.failed_service = "01"
		model.failure_point = model.graph.points.values()[0]
		if reason == "wrong_station":
			model.failed_stop = model.graph.stations.keys()[0]
			model.expected_stop = model.graph.stations.keys()[1]
		else:
			model.failed_stop = ""
		app._results(model)
		await _check("incident-" + reason, reason == "duck_collision")
		app.shift.close_moment()
		app._skip_voice()
		await _check("failure-" + reason, reason == "duck_collision")


func _ratings() -> void:
	for rating in [1, 2, 3]:
		app._start(0, false, false, true)
		app.shift.set_physics_process(false)
		var model: RailDispatch = app.shift.model
		model.won = true
		model.finished = true
		model.deliveries = model.total
		model.on_time = model.total
		model.emergency_uses = 0 if rating == 3 else 1
		model.total_delay = 40.0 if rating == 1 else 0.0
		if model.stars() != rating:
			_issue("Fixture rating", str(rating))
		app._results(model)
		await _check("outcome-%d-stars" % rating, rating != 3)
		app.shift.close_moment()
		app._skip_voice()
		await _check("report-%d-stars" % rating, rating == 1)


func _resize_open_dialogs() -> void:
	configuration = "live-resize-fa-130"
	root.size = Vector2i(1280, 800)
	await _set_profile(completed, [root.size, "fa", 1.3])
	app._start(2, false, false, true)
	var shift: ShiftScreen = app.shift
	shift.set_physics_process(false)
	shift._show_brief()
	await _check("brief-before-resize")
	root.size = Vector2i(640, 360)
	await _check("brief-after-resize", true)
	_close_dialog(shift)
	root.size = Vector2i(1280, 800)
	await _frames()
	app.shop_group = 0
	app.selection = "0_3"
	app._shop(true)
	app._open_engine_parts("0_3", true)
	await _check("workbench-before-resize")
	root.size = Vector2i(640, 360)
	await _check("workbench-after-resize", true)
	_close_dialog()


func _close_dialog(parent: Node = app) -> void:
	for child in parent.get_children():
		if child is AcceptDialog and child.visible:
			child.canceled.emit()
			child.hide()


func _frames() -> void:
	for frame in 3:
		await process_frame


func _check(name: String, shot := false) -> void:
	scenario = name
	await _frames()
	states += 1
	_walk(app, root.get_visible_rect(), false, "")
	if shot and not captures.is_empty():
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image != null and not image.is_empty():
			var modal := _visible_window(app)
			if modal != null:
				var overlay := modal.get_texture().get_image()
				if overlay != null and not overlay.is_empty():
					var center := (image.get_size() - overlay.get_size()) / 2
					image.blit_rect(overlay, Rect2i(Vector2i.ZERO, overlay.get_size()), center)
			var directory := captures.path_join(configuration)
			DirAccess.make_dir_recursive_absolute(directory)
			image.save_webp(directory.path_join(name + ".webp"))


func _visible_window(node: Node) -> Window:
	for child in node.get_children():
		if child is Window and child.visible:
			return child
		var window := _visible_window(child)
		if window != null:
			return window
	return null


func _walk(node: Node, bounds: Rect2, vertical_scroll: bool, area: String) -> void:
	if node is Window:
		if not node.visible:
			return
		var available := root.get_visible_rect().size
		if node.size.x > available.x + 2.0 or node.size.y > available.y + 2.0:
			_issue("Dialog size", "%s %s > %s" % [node.title, node.size, available])
		bounds = node.get_visible_rect()
		vertical_scroll = false
	if node is Control:
		if not node.is_visible_in_tree() or node.modulate.a <= 0.01:
			return
		var rect: Rect2 = node.get_global_rect()
		if node.name != "" and not String(node.name).begins_with("@"):
			area = str(node.name)
		if node is Button or node is Label or node is ScrollContainer:
			var title: String = node.text if node is Label or node is Button else area
			if rect.position.x < bounds.position.x - 3.0 or rect.end.x > bounds.end.x + 3.0:
				_issue("Horizontal bounds", "%s %s %s" % [area, rect, title])
			if not vertical_scroll and (rect.position.y < bounds.position.y - 3.0 or rect.end.y > bounds.end.y + 3.0):
				_issue("Vertical bounds", "%s %s %s" % [area, rect, title])
			if node is Label and not title.is_empty():
				_check_label(node, title, area)
		if node is ScrollContainer:
			if node.name == "CatalogScroll" and node.size.y < 95.0:
				_issue("Catalog hidden", str(node.size))
			if node.name == "TrainSchedule" and node.size.y < 95.0:
				_issue("Departures hidden", str(node.size))
			bounds = rect
			vertical_scroll = node.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
			if node.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				bounds.position.x = -100000.0
				bounds.size.x = 200000.0
	for child in node.get_children(node is Window):
		_walk(child, bounds, vertical_scroll, area)


func _check_label(label: Label, title: String, area: String) -> void:
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var font := label.get_theme_font("font")
		var points := label.get_theme_font_size("font_size")
		for paragraph in title.split("\n"):
			var width := font.get_string_size(paragraph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
			if width > label.size.x + 3.0:
				var detail := "%s %s needs %.0f px, has %.0f" % [area, paragraph.left(90), width, label.size.x]
				if label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
					if not trims.has(configuration + "/" + detail):
						trims[configuration + "/" + detail] = scenario
				else:
					_issue("Uncontained label", detail)
	elif label.max_lines_visible == -1 and label.get_visible_line_count() < label.get_line_count():
		_issue("Wrapped text clipped", title.left(90))


func _issue(kind: String, detail: String) -> void:
	var group := scenario.get_slice("-", 0)
	var key := "%s %s %s %s" % [configuration, group, kind, detail]
	if not issues.has(key):
		issues[key] = scenario
