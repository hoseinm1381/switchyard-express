extends SceneTree

const Driver := preload("res://qa/reference_driver.gd")
const BASELINE := "res://qa/baseline_2d/"
const FIXTURE := "dispatch-v1.save"
const TRACE := "dispatch-traces.json"
const TEMP := "res://.scratch/parity-profile.save"

var capture := false
var test_diorama := false
var expected: Dictionary = {}
var results: Dictionary = {}
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	capture = "--capture-2d" in OS.get_cmdline_user_args()
	test_diorama = not capture and DispatchBoard.use_diorama()
	if capture and FileAccess.file_exists(BASELINE + TRACE):
		printerr("The 2D reference already exists.")
		quit(2)
		return
	if not capture:
		var reference: Variant = JSON.parse_string(FileAccess.get_file_as_string(BASELINE + TRACE))
		if not reference is Dictionary or reference.size() != 66:
			printerr("Missing or incomplete 2D traces")
			quit(2)
			return
		expected = reference
	var progress_save := DispatchSave.new(TEMP)
	var campaign := Operations.new()
	for index in campaign.missions.size():
		var definition := campaign.missions[index]
		if definition.get("record_revision", 1) == 2 and index == 11:
			# Retain the original timetable for its protected reference replay.
			# The active timetable has its own exact arrival and mastery checks in check_fogbrook.
			definition = definition.duplicate(true)
			definition["trains"][2]["at"] = 14.0
			definition.erase("record_revision")
		_play("mission-%02d" % (index + 1), definition, 18000, progress_save, index)
	for index in range(6):
		var festival := index == 5
		var map := Operations.FESTIVAL_MAP if festival else index
		for seed in [42, 901, 290]:
			_play("endless-%d-%d" % [index, seed], Operations.endless_map(map, festival),
				18000 if seed == 42 else 54000, progress_save, map, seed + map)
	_compare_or_capture(progress_save)
	for path in [TEMP, TEMP + ".backup", TEMP + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("DISPATCH TRACES %s · %d scenarios, %d issues" % [
		"3D board attached" if test_diorama else "model only", results.size(), failures])
	quit(int(failures > 0))


func _play(key: String, definition: Dictionary, limit: int, progress_save: DispatchSave,
		index: int, seed := -1) -> void:
	var endless := seed >= 0
	var model := RailDispatch.new(definition, false, endless)
	var board: DispatchDiorama
	if test_diorama:
		board = DispatchDiorama.new()
		root.add_child(board)
		board.size = Vector2(918, 594)
		board.configure(model, {}, false, true)
	var director := EndlessDirector.new(model, seed) if endless else null
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	var commands: Array = []
	var arrivals: Array = []
	var segments: Array = []
	var previous_segments: Dictionary = {}
	var record_arrival := func(train: RailTrain, station: String, final_call: bool) -> void:
		arrivals.append([model.ticks, train.service, station, final_call])
	model.train_arrived.connect(record_arrival)
	var issue := func(action: String, node: String) -> bool:
		if board != null and action in ["point", "signal"]:
			var hit := board.pick(board.control_position(node, action == "signal"), false)
			if hit.get("kind") != action or hit.get("id") != node:
				_fail("%s does not expose %s %s at tick %d" % [key, action, node, model.ticks])
				return false
		var accepted := _execute(model, action, node)
		commands.append([model.ticks, action, node, accepted])
		return accepted
	var scheduled: Array = expected.get(key, {}).get("commands", [])
	var cursor := 0
	for tick in limit:
		if director != null:
			director.prepare()
		if capture or key == "mission-03":
			Driver.drive(model, issue)
		else:
			while cursor < scheduled.size() and int(scheduled[cursor][0]) == tick:
				issue.call(scheduled[cursor][1], scheduled[cursor][2])
				cursor += 1
		model.step()
		if board != null:
			board.sync_tick()
		if model.ticks != tick + 1:
			_fail("%s tick progression diverged" % key)
			break
		var active: Array = []
		for train: RailTrain in model.running:
			var segment := [train.node, train.next]
			if previous_segments.get(train.service) != segment:
				segments.append([model.ticks, train.service, train.node, train.next])
				previous_segments[train.service] = segment
			active.append([train.service, train.node, train.next, train.call_index, train.fraction,
				train.velocity, train.rolled_distance, train.dwell, train.delay, train.waiting])
		var closures: Array = []
		for block: String in model.hazards:
			closures.append([block, model.closure(block)])
		context.update(var_to_bytes([model.ticks, active, model.switches, model.signals, closures,
			_reservations(model.nodes_in_use), _reservations(model.tracks_in_use), model.restored,
			model.switch_locks, model.turntable_started, model.turntable_previous, model.deliveries,
			model.score, model.total_delay, model.repairs, model.emergency_uses, model.finished, model.reason]))
		if model.finished:
			break
	if not endless and not model.won or endless and (model.finished or model.deliveries == 0):
		_fail("%s did not reach its reference outcome" % key)
	model.train_arrived.disconnect(record_arrival)
	if board != null:
		if not endless and model.won and (board.yard.delivery_display == null or not board.yard.delivery_display.visible):
			_fail("%s did not show its designated delivery at the station" % key)
		board.free()
	var reward := progress_save.settle_endless(index, model) if endless else progress_save.settle(index, model)
	results[key] = {"digest": context.finish().hex_encode(), "ticks": model.ticks, "commands": commands,
		"arrivals": arrivals, "segments": segments, "won": model.won, "reason": str(model.reason),
		"failed_service": model.failed_service, "stars": 0 if endless else model.stars(),
		"mastery": false if endless else model.optional_complete(), "score": model.score, "reward": reward}


func _compare_or_capture(progress_save: DispatchSave) -> void:
	if capture and not failures:
		progress_save.setting("lang", "fa")
		progress_save.setting("text_scale", 1.3)
		if progress_save.buy("0_0"):
			progress_save.equip("0_0")
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(TEMP),
				ProjectSettings.globalize_path(BASELINE + FIXTURE)) != OK:
			_fail("Could not retain the version-1 fixture.")
			return
		var file := FileAccess.open(BASELINE + TRACE, FileAccess.WRITE)
		if file == null:
			_fail("Could not write the 2D traces.")
		else:
			file.store_string(JSON.stringify(results, "", true) + "\n")
		return
	for key: String in results:
		# Mission 03 has a new graph and a separate two-strategy runtime test.
		if key == "mission-03":
			continue
		var observed: Dictionary = JSON.parse_string(JSON.stringify(results[key]))
		var reference: Dictionary = expected.get(key, {})
		for field: String in observed:
			if observed[field] != reference.get(field):
				_fail("%s differs from the 2D trace in %s" % [key, field])


func _execute(model: RailDispatch, action: String, node: String) -> bool:
	match action:
		"point": return model.cycle(node)
		"signal": return model.toggle_signal(node)
		"emergency": return model.emergency_stop()
	return false


func _reservations(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: String in source:
		result[key] = source[key].service
	return result


func _fail(message: String) -> void:
	failures += 1
	printerr(message)
