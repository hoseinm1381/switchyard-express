extends SceneTree

const Consist := preload("res://shell/yard3d/rail_consist.gd")
const MAIN := preload("res://shell/main.tscn")
const REF := "res://qa/baseline_2d/dispatch-v1.save"
const PROFILE := "res://.scratch/diorama-cosmetics.save"
const Driver := preload("res://qa/reference_driver.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var reference := DispatchSave.new(REF)
	var count := 0
	_check(reference.mission_stars(26) == 3 and reference.state["settings"]["lang"] == "fa"
		and reference.owns("0_0"), "Version-1 fixture contains its original progress")
	_copy(REF, PROFILE + ".backup")
	var corrupt := FileAccess.open(PROFILE, FileAccess.WRITE)
	corrupt.store_string("incomplete save")
	corrupt.close()
	var profile := DispatchSave.new(PROFILE)
	_check(profile.warning and profile.coins() == reference.coins(), "Version-1 backup restores a failed primary read")
	_check(not profile.fit_engine_parts("0_14", 4) and not profile.fit_engine_parts("", 64),
		"Reject unowned engines and masks outside the six compatible slots")
	_check(profile.fit_engine_parts("", 21) and profile.fit_engine_parts("0_0", 63), "Fit starter and owned parts")
	var fitted := DispatchSave.new(PROFILE)
	_check(Consist.part_mask("mail", fitted.appearance()) == 63 and fitted.state["engine_parts"].get("") == 21,
		"Fitted parts round trip without modifying the equipped engine ID")
	var mission: Dictionary = Operations.new().missions[26]
	var consist_script := preload("res://shell/yard3d/rail_consist.gd")
	for kind: String in RailTrain.SPEEDS:
		var engine_path := consist_script.engine_for(kind).resource_path
		_check(not engine_path.is_empty(), "Every service has a locomotive scene: " + kind)
	for group in RailCatalog.ITEM_COUNTS.size():
		for item: Dictionary in RailCatalog.group_items(group):
			_check_cosmetic(profile, mission, item)
			count += 1
	if "--capture" in OS.get_cmdline_user_args() or "--capture-builds" in OS.get_cmdline_user_args():
		await _capture(profile)
	for path in [PROFILE, PROFILE + ".backup", PROFILE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("DIORAMA COSMETICS %d items, %d issues" % [count, failures])
	quit(int(failures > 0))


func _check_cosmetic(profile: DispatchSave, mission: Dictionary, item: Dictionary) -> void:
	var id: String = item["id"]
	var group: int = item["group"]
	var group_key := str(group)
	for language in ["en", "fa"]:
		Strap.use(language)
		_check(Strap.ui(item["name"]) != item["name"], "%s localized in %s" % [id, language])
	if not profile.owns(id):
		_check(profile.buy(id), "Buy " + id)
	if profile.state["equipped"].get(group_key) == id:
		_check(profile.equip(id), "Reset equipped fixture item " + id)
	_check(profile.equip(id), "Equip " + id)
	var reloaded := DispatchSave.new(PROFILE)
	_check(reloaded.owns(id) and reloaded.state["equipped"].get(group_key) == id, "Reload " + id)
	var appearance: Dictionary = reloaded.state["equipped"]
	var preview := GaragePreview3D.new()
	preview.motion = false
	preview.item = item
	preview.equipped = appearance
	root.add_child(preview)
	preview.size = Vector2(516, 344)
	preview.adjust_view(PI * 0.5, 1.1)
	_check(preview.subject != null and preview.camera != null and preview.zoom > 1.0 and preview.stage.rotation.y > 0.0,
		"Rotate and zoom actual model " + id)
	_check(not preview.subject.find_children("*", "MeshInstance3D", true, false).is_empty(),
		"Visible preview model " + id)
	var model := RailDispatch.new(mission)
	var board := DispatchDiorama.new()
	root.add_child(board)
	board.size = Vector2(900, 590)
	board.configure(model, appearance, false, true)
	var tint: Color = item["color"]
	match group:
		0, 1, 4:
			for tick in 170:
				Driver.drive(model)
				model.step()
			board.sync_tick()
			var consist = board.yard.consists.values().front()
			if group == 4:
				_check(not preview.steam.is_empty() and consist.vapor.size() == preview.steam.size()
					and _steam_has_tint(preview.steam[0], tint) and _steam_has_tint(consist.vapor[0], tint), "Whistle effect " + id)
			else:
				var vehicle: Node3D = consist.engine if group == 0 else consist.wagon
				_check(_has_child_albedo(vehicle, tint), "Gameplay paint " + id)
				if group == 0:
					_check(preview.subject.scene_file_path == vehicle.scene_file_path,
						"The named build has the same model in the garage and in dispatch " + id)
					var mask := Consist.part_mask("mail", appearance)
					for slot in Consist.PART_SOCKETS.size():
						var name: String = Consist.PART_SOCKETS[slot]
						var expected := (mask >> slot) & 1
						for option in 2:
							var path := "Socket_%s/%s%d" % [name, name, option]
							var part := vehicle.get_node(path) as Node3D
							var sample := preview.subject.get_node(path) as Node3D
							_check(part.visible == (option == expected) and part.visible == sample.visible,
								"Visible option %s matches the selected preview for %s" % [path, id])
		2:
			_check(_has_child_albedo(preview.subject, tint)
				and _has_child_albedo(board.yard.find_child("Signal_B", false, false), tint), "Signal skin " + id)
		3:
			_check(_has_child_albedo(board.yard.find_child("StationDecoration", false, false), tint), "Station ornament " + id)
		5:
			var socket := board.yard.find_child("HatSocket", true, false)
			_check(socket != null and _has_child_albedo(socket, tint), "Conductor at a live station " + id)
	board.free()
	preview.free()
	_check(profile.equip(id) and not profile.state["equipped"].has(group_key), "Unequip " + id)


func _steam_has_tint(puff: MeshInstance3D, tint: Color) -> bool:
	var material := puff.material_override as StandardMaterial3D
	var expected := tint.lerp(Color.WHITE, 0.35)
	return material != null and material.albedo_color.to_html(false) == expected.to_html(false)


func _has_child_albedo(node: Node, tint: Color) -> bool:
	if node == null:
		return false
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		if _has_albedo(child, tint):
			return true
	return false


func _has_albedo(part: MeshInstance3D, tint: Color) -> bool:
	for index in part.mesh.get_surface_count():
		var material := part.get_active_material(index) as StandardMaterial3D
		if material != null and material.albedo_color.is_equal_approx(tint):
			return true
	return false


func _capture(profile: DispatchSave) -> void:
	profile.setting("lang", "en")
	Strap.use("en")
	var app := MAIN.instantiate()
	root.add_child(app)
	app.save = profile
	var captures := ["0_0", "0_3", "0_8", "0_15", "5_3"]
	if "--capture-builds" in OS.get_cmdline_user_args():
		captures = []
		for i in RailCatalog.ITEM_COUNTS[0]:
			captures.append("0_%d" % i)
	for id in captures:
		app.shop_group = RailCatalog.item(id)["group"]
		app.selection = id
		app._shop(false)
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		_check(frame != null and frame.save_png("res://.scratch/diorama-shop-%s.png" % id) == OK, "Native preview " + id)
	app.queue_free()
	await process_frame


func _copy(source: String, destination: String) -> void:
	_check(DirAccess.copy_absolute(ProjectSettings.globalize_path(source), ProjectSettings.globalize_path(destination)) == OK,
		"Copy QA fixture")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)

