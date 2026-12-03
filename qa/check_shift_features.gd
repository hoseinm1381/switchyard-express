extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const Features := preload("res://campaign/shift_features.gd")
const SAVE := "res://.scratch/shift-features-test.save"

var issues := 0
var shots := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--feature-shots="):
			shots = argument.trim_prefix("--feature-shots=")
	_run.call_deferred()
	create_timer(80.0).timeout.connect(quit.bind(2))


func _run() -> void:
	var campaign := Operations.new()
	for mission in range(1, campaign.missions.size() + 1):
		var definition: Dictionary = campaign.missions[mission - 1]
		var feature: Dictionary = definition.get("shift_feature", {})
		_check(feature == Features.FEATURES.get(mission, {}), "Only the selected shifts have new features.")
		if feature.is_empty():
			continue
		var normal := _simulated(definition)
		_check(normal.won and normal.optional_complete(), "Shift %02d retains its mastery route." % mission)
		_check(normal.feature_visits.size() == feature["calls"].size(), "All authored local calls occurred in shift %02d." % mission)
		for call: String in feature["calls"]:
			_check(normal.feature_visits.get(call, 0.0) > 0.0, "Shift %02d reaches %s through real dispatch." % [mission, call])
		if feature.has("detour"):
			var alternate := _simulated(definition, true)
			var direct := _simulated(definition, false)
			_check(alternate.won and alternate.feature_detour_complete, "Shift %02d can earn the optional route payoff." % mission)
			_check(direct.won and not direct.feature_detour_complete, "Shift %02d can clear through the direct route." % mission)
			print("SHIFT %02d detour %.1fs, direct %.1fs" % [mission, alternate.time, direct.time])

	var app := MAIN.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(SAVE)
	app.save.state["settings"]["motion"] = false
	if not shots.is_empty():
		DirAccess.make_dir_recursive_absolute(shots)
	for number: int in Features.FEATURES:
		await _check_yard(app, number)
	app._start(3, false)
	var shift: ShiftScreen = app.shift
	shift._skip_radio()
	shift.set_physics_process(false)
	shift._launch()
	_drive(shift.model)
	shift.close_moment()
	await process_frame
	_check(app.screen == "results" and app.page.find_child("NextDeparture", true, false) != null,
		"The Sleepy Signal report offers the Platform Mix-Up preview.")
	_check(app.save.mission_stars(3) > 0, "The chapter path saves a win before presenting the next departure.")
	app._skip_voice()
	if not shots.is_empty():
		await _frame("next-departure", Rect2i())
	var next := root.gui_get_focus_owner() as Button
	_check(next != null and next.tooltip_text.contains(Strap.yard(campaign.missions[4], "title")),
		"The focused Next Mission action names the shift waiting on the ticket.")
	if next != null and next.text == Strap.ui("ui.next_mission"):
		next.pressed.emit()
		_check(app.screen == "shift" and app.mission == 4, "Next Mission opens the previewed shift.")
	app.sound.stop_all()
	await create_timer(0.35).timeout
	app.free()
	for suffix in ["", ".backup", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)
	print("SHIFT FEATURES %d authored missions, %d issues" % [Features.FEATURES.size(), issues])
	quit(int(issues > 0))


func _simulated(definition: Dictionary, detour: Variant = null) -> RailDispatch:
	var model := RailDispatch.new(definition)
	_drive(model, detour)
	return model


func _drive(model: RailDispatch, detour: Variant = null) -> void:
	for tick in 18000:
		if model.finished:
			break
		Driver.drive(model)
		if detour != null:
			_set_detour(model, detour)
		model.step()


func _set_detour(model: RailDispatch, use_detour: bool) -> void:
	var bakery := int(model.data["id"]) == 28
	var service := "06" if bakery else "01"
	var junction := "F" if bakery else "D"
	var alternate := "E" if use_detour else "H"
	for train: RailTrain in model.running:
		if train.service != service or train.node != junction or not train.next.is_empty() or model.is_locked(junction):
			continue
		for option in model.graph.links[junction].size():
			if model.active_exit(junction) == alternate:
				break
			model.cycle(junction)


func _check_yard(app: Control, mission: int) -> void:
	app._start(mission - 1, false)
	var shift: ShiftScreen = app.shift
	var definition: Dictionary = shift.rules
	var feature: Dictionary = definition["shift_feature"]
	var board := shift.board as DispatchDiorama
	_check(shift._brief_text().contains(Features.brief(definition)), "Shift %02d briefs its local payoff in planning." % mission)
	_check(board != null and is_instance_valid(board.yard.shift_scenery)
		and board.yard.shift_scenery.get_child_count() == feature["calls"].size(), "Shift %02d builds every authored scene." % mission)
	if shots.is_empty() or board == null:
		return
	shift._skip_radio()
	shift.set_physics_process(false)
	shift._launch()
	if mission in [5, 11, 34, 39]:
		await _portrait(board, mission, "before")
	for tick in 6800:
		if shift.model.feature_visits.size() == feature["calls"].size():
			break
		Driver.drive(shift.model)
		if feature.has("detour"):
			_set_detour(shift.model, true)
		shift.model.step()
	shift.model.time += 0.62 if mission == 8 else 1.0
	board.motion = true
	await _portrait(board, mission, "after")


func _portrait(board: DispatchDiorama, mission: int, phase: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var last := board.yard.shift_scenery.get_child_count() - 1
	var fixture := board.yard.shift_scenery.get_child(last) as Node3D
	var at := board.get_global_rect().position + board.screen_position(fixture.global_position + Vector3.UP * 0.34)
	var extent := Vector2i(362, 226)
	var origin := (Vector2i(at) - extent / 2).clamp(Vector2i.ZERO, root.size - extent)
	await _frame("%02d-%s" % [mission, phase], Rect2i(origin, extent))


func _frame(key: String, region: Rect2i) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if region.has_area():
		frame = frame.get_region(region)
	_check(frame.save_webp(shots.path_join(key + ".webp"), true, 0.88) == OK, "Captured " + key)


func _check(condition: bool, issue: String) -> void:
	if not condition:
		issues += 1
		printerr("FAIL " + issue)
