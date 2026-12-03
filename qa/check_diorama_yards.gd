extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const Paths := preload("res://shell/yard3d/rail_paths.gd")
const PROFILE := "res://.scratch/diorama-yards.save"
const SIZES: Array[Vector2] = [Vector2(910, 594), Vector2(1440, 850), Vector2(575, 270), Vector2(420, 230)]
const CAPTURES := {0: 5.0, 2: 7.0, 8: 8.0, 17: 12.0, 26: 10.7, 32: 13.0, 45: 108.0}

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var route_map := Operations.new()
	var definitions := route_map.missions.duplicate()
	for index in 5:
		definitions.append(Operations.endless_map(index))
	definitions.append(Operations.endless_map(Operations.FESTIVAL_MAP, true))
	for index in definitions.size():
		var model := RailDispatch.new(definitions[index], false, index >= 48)
		_validate_yard(index, model)
	if "--capture" in OS.get_cmdline_user_args() or "--capture-all" in OS.get_cmdline_user_args():
		await _capture_views()
	print("DIORAMA YARDS %d checked, %d layouts per yard, %d issues" % [definitions.size(), SIZES.size(), failures])
	quit(int(failures > 0))


func _validate_yard(index: int, model: RailDispatch) -> void:
	var board := DispatchDiorama.new()
	root.add_child(board)
	board.size = SIZES[0]
	board.configure(model, {}, false, true)
	var yard = board.yard
	var count := 0
	for block: String in model.graph.crossings:
		count += model.graph.crossings[block].size() - 1
		var ends := block.split("/")
		var length: float = yard.paths.length(ends[0], ends[1])
		var chord := model.graph.points[ends[0]].distance_to(model.graph.points[ends[1]]) * Paths.SCALE
		_check(length >= chord - 0.0001 and length < chord + 0.3,
			"Yard %d keeps a bounded visual arc for %s" % [index + 1, block])
		if model.graph.crossings[block].size() > 1:
			_check(not yard.paths.curved.has(block), "Yard %d keeps the original crossing location" % (index + 1))
		var start: Vector3 = yard.paths.sample(ends[0], ends[1], 0.0).origin
		var end: Vector3 = yard.paths.sample(ends[1], ends[0], 0.0).origin
		_check(start.is_equal_approx(yard.paths.nodes[ends[0]]) and end.is_equal_approx(yard.paths.nodes[ends[1]]),
			"Yard %d has a gap at %s" % [index + 1, block])
	_check(yard.paths.crossings.size() * 2 == count, "Yard %d crossing count" % (index + 1))
	_check(yard.stations.size() == model.graph.stations.size(), "Yard %d station count" % (index + 1))
	var festival: bool = model.data.get("festival", false) or model.data.get("setpiece") == &"heartline_reunion"
	var expected_batches := 2 if int(model.data["region"]) < 5 or festival else 1
	if model.data.get("setpiece") == &"bellflower":
		var forecourt: Node = yard.story.find_child("FestivalPromenade", true, false)
		_check(not yard.regional_props.is_empty() and forecourt != null and yard.story.people.visitors.size() == 3,
			"Bellflower contains the regional kit and its authored festival forecourt.")
	else:
		_check(yard.regional_props.size() == expected_batches, "Yard %d contains its regional scenery" % (index + 1))
	for batch: MultiMeshInstance3D in yard.regional_props:
		var props := batch.multimesh
		_check(props.mesh.get_surface_count() == 1 and props.instance_count <= 4, "Yard %d regional kit is batched" % (index + 1))
		if DisplayServer.get_name() != "headless":
			for instance in props.instance_count:
				var at := props.get_instance_transform(instance).origin
				at.y = Paths.RAIL_TOP
				for curve: Curve3D in yard.paths.blocks.values():
					_check(curve.get_closest_point(at).distance_to(at) >= 1.53,
						"Yard %d regional kit clears the visible rail" % (index + 1))
	for layout: Vector2 in SIZES:
		board.size = layout
		board.reset_view()
		for node: String in model.switches:
			_check_control(board, index, node, false)
		for node: String in model.signals:
			_check_control(board, index, node, true)
		for node: String in model.graph.stations:
			var at := board.screen_position(yard.paths.nodes[node])
			_check(Rect2(Vector2.ZERO, board.size).grow(-4.0).has_point(at),
				"Yard %d station %s lies outside the camera" % [index + 1, node])
	board.free()


func _check_control(board: DispatchDiorama, index: int, node: String, signal_post: bool) -> void:
	var at := board.control_position(node, signal_post)
	var kind := "signal" if signal_post else "point"
	_check(Rect2(Vector2.ZERO, board.size).grow(-7.0).has_point(at),
		"Yard %d %s %s lies outside the camera at %s" % [index + 1, kind, node, board.size])
	for finger in [false, true]:
		var selection := board.pick(at, finger)
		_check(selection.get("id") == node and selection.get("kind") == kind,
			"Yard %d %s %s overlaps an input target at %s" % [index + 1, kind, node, board.size])


func _capture_views() -> void:
	var app := MAIN.instantiate()
	root.add_child(app)
	app.save = DispatchSave.new(PROFILE)
	var size_tag := "%dx%d" % [root.size.x, root.size.y]
	app._route_map()
	await process_frame
	await RenderingServer.frame_post_draw
	var map := root.get_texture().get_image()
	_check(map != null and map.save_png("res://.scratch/diorama-campaign-%s.png" % size_tag) == OK,
		"Native campaign map capture")
	var cases := CAPTURES.duplicate()
	if "--capture-all" in OS.get_cmdline_user_args():
		for index in range(54):
			if not cases.has(index):
				cases[index] = 12.0
		app.save.state["missions"]["47"] = {"stars": 3, "challenge": true, "time": 300.0}
	var ordered := cases.keys()
	ordered.sort()
	for index: int in ordered:
		var endless := index >= 48
		var festival := index == 53
		var map_index := Operations.FESTIVAL_MAP if festival else (index - 48 if endless else index)
		app._start(map_index, endless, festival)
		var shift: ShiftScreen = app.shift
		shift.set_physics_process(false)
		shift._skip_radio()
		shift._launch()
		var model := shift.model
		var board := shift.board as DispatchDiorama
		if board == null:
			_check(false, "Capture requires --diorama")
			break
		for tick in int(float(cases[index]) / RailDispatch.STEP):
			if shift.director:
				shift.director.prepare()
			Driver.drive(model)
			model.step()
			board.sync_tick()
		shift._refresh()
		if not model.running.is_empty():
			shift._selected(model.running.front())
		await process_frame
		board.interpolation = 1.0
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var output := "res://.scratch/diorama-%02d-%s.png" % [index + 1, size_tag]
		_check(image != null and image.save_png(output) == OK, "Could not capture " + output)
		app.sound.stop_all()
	app.queue_free()
	await process_frame
	for path in [PROFILE, PROFILE + ".backup", PROFILE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		printerr(issue)
