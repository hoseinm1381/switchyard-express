extends SceneTree

const Main := preload("res://shell/main.tscn")
const Fixture := "res://qa/baseline_2d/dispatch-v1.save"
const SavePath := "res://.scratch/resolution-scale-test.save"

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(2560, 1600)
	var app := Main.instantiate()
	root.add_child(app)
	await process_frame
	app.save = DispatchSave.new(SavePath)
	var old_save := DispatchSave.new(Fixture)
	_check(old_save.state["settings"]["resolution_scale"] == 1.0, "Legacy profiles use native resolution")
	app._start(2, false)
	await _layout()
	var board := app.shift.board as DispatchDiorama
	var full := board.view.size
	var expected := Vector2i((board.size * (Vector2(root.size) / Vector2(1280, 800))).ceil())
	_check(full.x > 1600 and full.distance_to(expected) <= 2, "Native board %s, expected %s" % [full, expected])
	var camera_size := board.yard.camera.size
	var control := board.control_position("D", false)
	app._settings()
	await _layout()
	var menu := app.page.find_child("ResolutionScale", true, false) as OptionButton
	menu.select(2)
	menu.item_selected.emit(2)
	app.save = DispatchSave.new(SavePath)
	_check(app.save.state["settings"]["resolution_scale"] == 0.75, "Setting survives a save reload")
	_check(not app.save.setting("resolution_scale", -1.0), "Invalid scaling is rejected")
	app._start(2, false)
	await _layout()
	board = app.shift.board
	var reduced := board.view.size
	_check(reduced.distance_to(Vector2i(Vector2(full) * 0.75)) <= 2, "Reduced board %s" % reduced)
	_check(is_equal_approx(board.yard.camera.size, camera_size)
		and board.control_position("D", false).distance_to(control) < 2
		and board.pick(board.control_position("D", false), true).get("id") == "D",
		"The camera and touch controls retain their position at 75%")
	app._shop(true)
	await _layout()
	var garage := app.page.find_child("WorkshopPreview", true, false) as GaragePreview3D
	var reduced_garage := garage.view.size
	app.save.setting("resolution_scale", 1.0)
	app._shop(true)
	await _layout()
	garage = app.page.find_child("WorkshopPreview", true, false)
	_check(Vector2(garage.view.size).distance_to(Vector2(reduced_garage) / 0.75) < 3.0,
		"Garage restores native resolution from %s to %s" % [reduced_garage, garage.view.size])
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	for extension: String in ["", ".backup", ".tmp"]:
		var path := SavePath + extension
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("RESOLUTION SCALE %d issues" % failures)
	quit(int(failures > 0))


func _layout() -> void:
	for i in 3:
		await process_frame


func _check(result: bool, label: String) -> void:
	if result:
		print("PASS ", label)
	else:
		failures += 1
		printerr("FAIL ", label)
