extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const SAVE := "res://.scratch/finale-check.save"
const CAPTURE := "res://.scratch/finale-capture.png"
const BROWSER_FIXTURE := "res://.scratch/finale-profile.save"

var failures := 0


func _initialize() -> void:
	call_deferred("_run")
	create_timer(12).timeout.connect(quit.bind(2))


func _run() -> void:
	_cleanup_save()
	var capture := "--capture-finale" in OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 800)
	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(SAVE)
	app._start(Operations.FESTIVAL_MAP, true, true)
	_check(app.screen == "home", "The reopening festival is locked before the final story shift.")
	await _test_chapters(app)
	var persian := "--persian-finale" in OS.get_cmdline_user_args()
	if persian:
		app.save.setting("lang", "fa")
		app._apply_language()
		app._apply_theme()
	app._start(47, false)
	app.shift._skip_radio()
	app.shift.launch_button.pressed.emit()
	var model: RailDispatch = app.shift.model
	var first := model.pending[0]
	for tick in range(18000):
		if model.finished:
			break
		Driver.drive(model)
		model.step()
	_check(model.won and first.rolled_distance > 100.0, "The final route clears and reports traveled wheel distance.")
	_check(app.screen == "shift" and app.shift.stage == "closing_moment" and app.shift.board.heartline.finish_age >= 0.0,
		"The last physical arrival starts the town celebration on the finished board.")
	var persisted := DispatchSave.new(SAVE)
	_check(persisted.mission_stars(47) == 3 and persisted.owns("0_15") and persisted.owns("3_9")
		and "finish" in persisted.state["achievements"], "Ending mastery, rewards, and achievement save before the celebration.")
	app.shift.close_moment()
	_check(app.screen == "results" and app.story_scene != null and not app.page.visible,
		"A real final-shift clear opens the cinematic above its report.")
	if "--browser-fixture" in OS.get_cmdline_user_args() and failures == 0:
		var browser_state := persisted.state.duplicate(true)
		for index in range(47):
			browser_state["missions"][str(index)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write(BROWSER_FIXTURE, browser_state), "The browser fixture includes campaign unlocks.")
	if app.story_scene != null:
		var scene: ChapterScene = app.story_scene
		if capture:
			await create_timer(ChapterScene.ARRIVAL_SECONDS + 0.55).timeout
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			_check(frame != null and frame.get_size() == Vector2i(1280, 800) and frame.save_png(CAPTURE) == OK,
				"The rendered finale produced a complete viewport capture.")
		else:
			scene._process(ChapterScene.ARRIVAL_SECONDS + 0.1)
		_check(scene._line == 0 and scene._subtitle.text.begins_with("ارزش راه‌آهن" if persian else "A railway")
			and app.sound.previous_music == "ending", "The reunion starts the existing voiced finale and ending theme.")
		_check(scene._cast.size() == 6, "All six characters are visible in the reunion.")
		var coins: int = app.save.coins()
		for line in range(4):
			if app.story_scene != null:
				app.story_scene._advance.pressed.emit()
		_check(app.story_scene == null and app.page.visible, "Advancing the last line returns to the shift report.")
		app.save.setting("motion", false)
		app._show_finale()
		_check(app.story_scene._line == 0 and not app.story_scene._stage.motion,
			"Reduced motion opens on the parked train and starts dialogue immediately.")
		app.story_scene._dismiss()
		_check(app.story_scene == null and app.page.visible and app.save.coins() == coins,
			"Skipping and replaying preserve the saved ending and never repeat rewards.")
		root.size = Vector2i(844, 390)
		await process_frame
		app._route_map()
		app._show_finale()
		await process_frame
		await process_frame
		var button_bounds: Rect2 = app.story_scene._advance.get_global_rect()
		_check(DeskStyle.compact and button_bounds.end.y <= app.size.y and app.story_scene._stage.size.y >= 142.0,
			"The scene and continue control fit in a compact landscape viewport.")
		app.story_scene._dismiss()
		_check(app.screen == "map" and app.page.visible, "A replay from the campaign map returns to the map.")
	_test_festival(app)
	_test_stock()
	app.sound.stop_all()
	await create_timer(0.15).timeout
	app.queue_free()
	await process_frame
	_cleanup_save()
	print("FINALE %d failures; final route %.1fs; %d services" % [failures, model.time, model.deliveries])
	quit(1 if failures else 0)


func _test_chapters(app: Control) -> void:
	var capture := "--capture-chapters" in OS.get_cmdline_user_args()
	app._journal()
	app._show_chapter(0)
	_check(app.story_scene == null and _button(app, ChapterScene.clue_title(0)) == null,
		"The journal and replay action keep unsolved clues locked.")
	for chapter in range(Operations.FINAL_CHAPTER):
		var last_shift := Operations.chapter_final_mission(chapter)
		var prepared: Dictionary = app.save.state.duplicate(true)
		for earlier in range(chapter * Operations.SHIFTS_PER_CHAPTER, last_shift):
			prepared["missions"][str(earlier)] = {"stars": 1, "challenge": false, "time": 0.0}
		_check(DispatchSave._write(SAVE, prepared), "Chapter prerequisite shifts can be restored from a test save.")
		app.save = DispatchSave.new(SAVE)
		var coins: int = app.save.coins()
		var model := _play_story(app, last_shift)
		app.shift.close_moment()
		var scene: ChapterScene = app.story_scene
		_check(model.won and scene != null and app.screen == "results" and not app.page.visible,
			"The first clear of shift %d opens its chapter scene above the report." % (last_shift + 1))
		if scene == null:
			continue
		var persisted := DispatchSave.new(SAVE)
		var award := true
		for id: String in RailCatalog.AWARDS:
			if RailCatalog.AWARDS[id] == chapter + 1:
				award = award and persisted.owns(id)
		_check(persisted.mission_stars(last_shift) == 3 and persisted.coins() == coins + 265 and award
			and persisted.next_mission() == last_shift + 1 and "chapter%d" % (chapter + 1) in persisted.state["achievements"],
			"Chapter %d records mastery, coins, equipment, achievement, and the next shift before dialogue." % (chapter + 1))
		_check(scene.chapter == chapter and scene._stage.art.get_size() == Vector2(1152, 640) and scene._lines.size() == 3,
			"Chapter %d has its own illustration and three voiced lines." % (chapter + 1))
		scene._process(0.29)
		scene._process(0.52)
		scene._process(0.70)
		_check(scene._line == 0 and not scene._advance.disabled and not scene._subtitle.text.is_empty(),
			"Chapter %d starts the first subtitle and voice cue after its lead-in." % (chapter + 1))
		for line in range(ChapterScene.CLUE_REVEAL_LINES[chapter]):
			scene._advance.pressed.emit()
		_check(scene._clue.visible and scene._clue.text == ChapterScene.clue_note(chapter),
			"Chapter %d reveals its own readable clue at the correct line." % (chapter + 1))
		if chapter == 0:
			_check(scene._signal_beat == 1, "Junction Nine cues the distant whistle before dialogue.")
		if chapter == 2:
			_check(scene._signal_beat == 2 and scene._clue.text == "The Heartline still lives.",
				"Frostpeak plays both signal beats and identifies the decoded message.")
		if capture:
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			_check(frame != null and frame.save_png("res://.scratch/chapter-%02d-view.png" % (chapter + 1)) == OK,
				"The chapter scene rendered to the native viewport.")
		scene._dismiss()
		_check(app.story_scene == null and app.page.visible and _button(app, Strap.ui("ui.replay_chapter_scene")) != null,
			"Skip restores the result and its chapter replay action.")
		_check(app.save.coins() == persisted.coins(), "Closing the scene adds no reward.")
	var coins_before_retry: int = app.save.coins()
	var repeated := _play_story(app, Operations.chapter_final_mission(0))
	_check(repeated.won and app.story_scene == null and app.page.visible and app.save.coins() == coins_before_retry,
		"A replay clear exposes the report and retains manual scene replay without another reward.")
	app._journal()
	var jump := _button(app, ChapterScene.clue_title(0))
	_check(jump != null and _button(app, ChapterScene.clue_title(4)) != null and _button(app, Strap.ui("ui.replay_finale")) == null,
		"The journal exposes the earned chapter scenes and keeps the final reunion locked.")
	if jump != null:
		jump.grab_focus()
		var coins: int = app.save.coins()
		var former_music: String = app.sound.previous_music
		jump.pressed.emit()
		if app.story_scene != null:
			app.story_scene._dismiss()
		_check(app.screen == "journal" and app.page.visible and app.save.coins() == coins and jump.has_focus()
			and app.sound.previous_music == former_music, "Journal replay restores keyboard focus, music, and the same saved rewards.")
	root.size = Vector2i(844, 390)
	app.save.setting("motion", false)
	app.save.setting("lang", "fa")
	app.save.setting("text_scale", 1.35)
	app._apply_language()
	app._apply_theme()
	await process_frame
	app._journal()
	app._show_chapter(1)
	await process_frame
	await process_frame
	var compact: ChapterScene = app.story_scene
	if compact != null:
		compact._advance.pressed.emit()
		await process_frame
		var control_bottom := compact._advance.get_global_rect().end.y
		_check(DeskStyle.compact and app.is_layout_rtl() and not compact._stage.motion and compact._line == 1
			and compact._subtitle.text.begins_with("رسید") and compact._clue.visible and control_bottom <= app.size.y,
			"The Persian letter scene fits compact landscape with large captions and reduced motion (%.1f/%.1f)." % [control_bottom, app.size.y])
		if capture:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			_check(frame != null and frame.save_png("res://.scratch/chapter-compact-view.png") == OK,
				"The localized scene rendered to the compact native viewport.")
		compact._dismiss()
	else:
		_check(false, "The saved letter opens in compact Persian.")
	root.size = Vector2i(1280, 800)
	app.save.setting("motion", true)
	app.save.setting("lang", "en")
	app.save.setting("text_scale", 1.0)
	app._apply_language()
	app._apply_theme()
	await process_frame
	print("CHAPTERS checked 5 first-clear scenes, journal replays, and compact RTL")


func _play_story(app: Control, index: int) -> RailDispatch:
	app._start(index, false)
	app.shift._skip_radio()
	app.shift.launch_button.pressed.emit()
	var model: RailDispatch = app.shift.model
	for tick in range(18000):
		if model.finished:
			break
		Driver.drive(model)
		model.step()
	return model


func _button(app: Control, caption: String) -> Button:
	for button: Button in app.page.find_children("*", "Button", true, false):
		if button.text == caption:
			return button
	return null


func _test_festival(app: Control) -> void:
	var index := Operations.FESTIVAL_MAP
	var previous := app.save.state.duplicate(true) as Dictionary
	previous["endless"][str(index)] = {"score": 8000, "deliveries": 15, "time": 90.0, "paid": 3}
	_check(DispatchSave._write(SAVE, previous), "A legacy endless record can be written for migration coverage.")
	app.save = DispatchSave.new(SAVE)
	app._endless_map()
	var launch: Button
	for button: Button in app.page.find_children("*", "Button", true, false):
		if button.tooltip_text == Strap.ui("ui.reopening_festival"):
			launch = button
			break
	_check(launch != null and not launch.disabled, "The completed campaign exposes the festival in the Heartline card.")
	if launch == null:
		return
	launch.pressed.emit()
	var shift: ShiftScreen = app.shift
	_check(shift.model.endless and shift.rules.get("festival", false) and app.sound.previous_music == "ending",
		"The menu launches the festival yard with the ending theme.")
	_check(shift.phase_label.visible and shift.phase_label.text == Strap.ui("ui.traffic_level") % Strap.number(1),
		"The festival departure board announces its starting traffic level.")
	shift.launch_button.pressed.emit()
	var festival: RailDispatch = shift.model
	for tick in range(18000):
		shift.director.prepare()
		Driver.drive(festival)
		festival.step()
		if festival.finished or festival.deliveries >= 35:
			break
	_check(not festival.finished and festival.deliveries == 35 and festival.best_streak == 35,
		"A festival shift can settle after thirty-five safe deliveries.")
	var original_coins: int = app.save.coins()
	shift.return_requested.emit()
	var saved := DispatchSave.new(SAVE)
	var regular := saved.endless_record(index)
	var celebration := saved.endless_record(index, true)
	_check(app.screen == "results" and regular.get("score") == 8000 and regular.get("paid") == 3
		and celebration.get("score") == festival.score and celebration.get("time") == festival.time
		and celebration.get("streak") == 35 and celebration.get("paid") == 7 and saved.coins() - original_coins == 7 * 23,
		"Festival bests and milestones save independently from Heartline normal records.")
	var normal := RailDispatch.new(Operations.endless_map(index), false, true)
	normal.deliveries = 40
	normal.best_streak = 37
	_check(saved.settle_endless(index, normal) == 4 * 23 and saved.settle_endless(index, normal) == 0
		and saved.settle_endless(index, festival) == 0
		and saved.endless_record(index).get("streak") == 37 and saved.endless_record(index, true) == celebration,
		"Ordinary Heartline replays preserve festival bests and pay each milestone once.")
	for button: Button in app.page.find_children("*", "Button", true, false):
		if button.text == Strap.ui("ui.retry"):
			button.pressed.emit()
			break
	_check(app.screen == "shift" and app.shift.rules.get("festival", false), "Retry selects the same festival variant.")
	print("FESTIVAL RECORD %d safe, %d points in %.1fs" % [festival.best_streak, festival.score, festival.time])


func _test_stock() -> void:
	_check(RollingStock.TEXTURE.get_size() == Vector2(168, 572) and RollingStock.ROWS.size() == RailTrain.SPEEDS.size(),
		"The fleet atlas includes a loop of both parts for every train kind.")
	for kind: String in RailTrain.SPEEDS:
		_check(RollingStock.ROWS.has(kind), "Train kind %s maps to a fleet row." % kind)
	_check(RollingStock.phase(4.0, true) == 1 and RollingStock.phase(4.0, false) == 0,
		"Wheel phases advance by distance and honor reduced motion.")
	var data := Operations.new().missions[0]
	var graph := RailwayGraph.new(data)
	var train := RailTrain.new(data["trains"][0])
	train.previous_node = "A"
	train.node = "D"
	train.next = "L"
	train.fraction = 0.02
	var wagon := train.position_behind(graph, RollingStock.WAGON_GAP)
	var track_point := Geometry2D.get_closest_point_to_segment(wagon, graph.points["A"], graph.points["D"])
	_check(wagon.distance_to(track_point) < 0.001, "A wagon stays on the rail behind the locomotive across a turnout.")
	var board := RailBoard.new()
	board.model = RailDispatch.new(data)
	board.model.running.append(train)
	_check(board._stock_at(wagon - Vector2(0.0, 8.0), 29.0) == train, "Tapping the wagon selects its service.")
	board.free()


func _cleanup_save() -> void:
	for file: String in [SAVE, SAVE + ".backup", SAVE + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


func _check(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		print("FAIL ", issue)
