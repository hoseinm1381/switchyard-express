class_name RailDispatch
extends RefCounted

signal train_arrived(train: RailTrain, station: String, final_call: bool)
signal track_repaired(track: String)
signal switch_thawed(node: String)
signal avalanche_warning
signal congestion_changed(level: float, warning: bool)
signal ended(success: bool, reason: StringName, service: String)

const STEP := 1.0 / 30.0
const STOP_SECONDS := 3.0
const RUNAWAY_BRAKE_MARK := 0.23
const TURN_SECONDS := 0.6
const TURN_LIP := 29.0
const TURN_APPROACH_CLEAR := TURN_LIP + RailTrain.BODY_HALF_LENGTH
const TURN_TAIL_CLEAR := TURN_APPROACH_CLEAR + RailTrain.WAGON_GAP
const TIMETABLE_POINTS := 55
const EFFICIENCY_POINTS := 15
const CLEARANCE_POINTS := 40
const CONGESTION_WARNING_LEVEL := 0.55
const CONGESTION_CONFLICT_RATE := 0.016
const CONGESTION_BACKUP_RATE := 0.028
const CONGESTION_RECOVERY_RATE := 0.055
const CONGESTION_DELIVERY_RELIEF := 0.12
const DUCK_COUNT := 4
const DUCK_SPACING := 17.0
const DUCK_CURB := 16.0
const DUCK_CROSSING_HALF_WIDTH := 6.0

var graph: RailwayGraph
var data: Dictionary
var pending: Array[RailTrain] = []
var running: Array[RailTrain] = []
var switches: Dictionary[String, int] = {}
var signals: Dictionary[String, bool] = {}
var nodes_in_use: Dictionary[String, RailTrain] = {}
var tracks_in_use: Dictionary[String, RailTrain] = {}
var restored: Dictionary[String, bool] = {}
var hazards: Dictionary[String, Array] = {}
var switch_locks: Dictionary[String, float] = {}
var avalanche_warnings: Array[float] = []
var turntables: PackedStringArray
var turntable_started: Dictionary[String, float] = {}
var turntable_previous: Dictionary[String, String] = {}
var time := 0.0
var ticks := 0
var deliveries := 0
var total := 0
var on_time := 0
var repairs := 0
var score := 0
var safe_streak := 0
var best_streak := 0
var timed_deliveries := 0
var efficient_deliveries := 0
var stop_until := 0.0
var next_stop := 0.0
var emergency_uses := 0
var total_delay := 0.0
var conflict_holds := 0.0
var signal_holds := 0.0
var congestion := 0.0
var congestion_warning := false
var fragile_delivery_safe := false
var route_goals_met: Dictionary[String, bool] = {}
var feature_visits: Dictionary[String, float] = {}
var feature_detour_complete := false
var _feature_calls: Array = []
var _feature_detour: Dictionary = {}
var archive_revealed := false
var finished := false
var won := false
var reason: StringName
var failed_service := ""
var failed_stop := ""
var expected_stop := ""
var failure_point := Vector2.INF
var endless := false
var relaxed := false


func _init(definition: Dictionary, easier := false, continuous := false) -> void:
	data = definition.duplicate(true)
	graph = RailwayGraph.new(data)
	relaxed = easier
	endless = continuous
	var feature: Dictionary = {} if endless else data.get("shift_feature", {})
	_feature_calls = feature.get("calls", [])
	_feature_detour = feature.get("detour", {})
	turntables = PackedStringArray(data.get("turn", []))
	signals = graph.signals.duplicate()
	for node: String in graph.links:
		if graph.links[node].size() > 1:
			switches[node] = int(data.get("defaults", {}).get(node, 0))
	for hazard: Dictionary in data.get("hazards", []):
		add_hazard(hazard)
	if data.get("setpiece") == &"avalanche":
		var snow_starts: Array[float] = []
		for hazard: Dictionary in data.get("hazards", []):
			if hazard["type"] == "snow":
				snow_starts.append(float(hazard["start"]))
		snow_starts.sort()
		for start: float in snow_starts:
			var warning := maxf(STEP, start - 9.0)
			if avalanche_warnings.is_empty() or warning - avalanche_warnings.back() > 4.0:
				avalanche_warnings.append(warning)
	for spec: Dictionary in data["trains"]:
		enqueue(spec)


func add_hazard(hazard: Dictionary) -> void:
	var copy: Dictionary = hazard.duplicate(true)
	var track: String = copy["track"]
	if not hazards.has(track):
		hazards[track] = []
	hazards[track].append(copy)


func enqueue(spec: Dictionary) -> void:
	var train := RailTrain.new(spec)
	if endless:
		train.reference_distance = graph.service_distance(train.node, train.calls)
	pending.append(train)
	_sort_pending()
	total += 1


func cycle(node: String, rotate := true) -> bool:
	if finished or not switches.has(node) or is_locked(node):
		return false
	if node in turntables and rotate:
		turntable_previous[node] = active_exit(node)
		turntable_started[node] = time
	switches[node] = (switches[node] + 1) % graph.links[node].size()
	return true


func toggle_signal(node: String) -> bool:
	if finished or not signals.has(node):
		return false
	signals[node] = not signals[node]
	return true


func active_exit(node: String) -> String:
	var choices := graph.links[node]
	return "" if choices.is_empty() else choices[switches.get(node, 0)]


func is_locked(node: String) -> bool:
	if ice_remaining(node) > 0.0:
		return true
	if node in turntables:
		return turntable_progress(node) < 1.0 or _turntable_has_train(node)
	for train: RailTrain in running:
		if train.node == node and train.next != "" and train.fraction < 0.22:
			return true
		if train.next == node and train.fraction > 0.84:
			return true
	return false


func ice_remaining(node: String) -> float:
	return maxf(0.0, switch_locks.get(node, 0.0) - time)


func turntable_progress(node: String) -> float:
	if not turntable_started.has(node):
		return 1.0
	var start := turntable_started[node]
	return 1.0 if time >= start + TURN_SECONDS else (time - start) / TURN_SECONDS


func _turntable_has_train(node: String, ignored_train: RailTrain = null) -> bool:
	var center := graph.points[node]
	for train: RailTrain in running:
		if train == ignored_train:
			continue
		if train.node == node and (train.next == "" or train.position_on(graph).distance_to(center) < TURN_TAIL_CLEAR):
			return true
		# A train waiting at the rim leaves the bridge free. Only crossing the rim locks it.
		if train.next == node and train.position_on(graph).distance_to(center) < TURN_APPROACH_CLEAR - 0.01:
			return true
	return false


func emergency_stop() -> bool:
	if finished or time < next_stop:
		return false
	emergency_uses += 1
	safe_streak = 0
	stop_until = time + STOP_SECONDS
	next_stop = time + (8.0 if relaxed else 14.0)
	for train: RailTrain in running:
		if not train.next.is_empty():
			train.used_emergency = true
		if runaway_in_brake_zone(train):
			train.intervention = true
	return true


func runaway_in_brake_zone(train: RailTrain) -> bool:
	return train.kind == "runaway" and not train.intervention and not train.next.is_empty() \
		and train.fraction >= RUNAWAY_BRAKE_MARK and RailwayGraph.block(train.node, train.next) == data.get("siding", "")


func closure(track: String, kind := "", blocking_only := false) -> StringName:
	for hazard: Dictionary in hazards.get(track, []):
		var type: StringName = StringName(hazard["type"])
		if blocking_only and type == &"ducks":
			continue
		if type == &"repair":
			if not restored.has(track) and kind not in ["maintenance", "snowplow"]:
				return type
			continue
		if reopening_in(hazard) > 0.0 and kind != hazard.get("cleared_by", &"any"):
			return type
	return &""


func reopening_in(hazard: Dictionary) -> float:
	if hazard["type"] == "repair":
		return 0.0
	var age := time - float(hazard["start"])
	if age < 0.0:
		return 0.0
	var period := float(hazard.get("cycle", 0))
	if period > 0.0:
		age = fposmod(age, period)
	return maxf(0.0, float(hazard["duration"]) - age)


# Progress along the crossing and direction of the current or last parade.
func duck_parade(track: String) -> Vector2:
	var passage := Vector2(0.0, 1.0)
	var direction := 1.0
	for hazard: Dictionary in hazards.get(track, []):
		if hazard["type"] != "ducks" or time < float(hazard["start"]):
			continue
		var progress := 1.0 - reopening_in(hazard) / float(hazard["duration"])
		passage = Vector2(progress if direction > 0 else 1.0 - progress, direction)
		direction = -direction
	return passage


static func duck_offset(index: int, progress: float) -> float:
	var from := -DUCK_CURB - index * DUCK_SPACING
	var to := DUCK_CURB + (DUCK_COUNT - 1 - index) * DUCK_SPACING
	return lerpf(from, to, progress)


func closure_starts_in(hazard: Dictionary) -> float:
	if hazard["type"] == "repair":
		return INF
	var until := float(hazard["start"]) - time
	if until >= 0.0:
		return until
	var cycle := float(hazard.get("cycle", 0.0))
	return cycle - fposmod(-until, cycle) if cycle > 0.0 else INF


func preview(train: RailTrain) -> Dictionary:
	var path := PackedStringArray([train.node])
	var node := train.node
	var status: StringName = &"clear"
	var blocked_at := ""
	var station := ""
	if train.next != "":
		node = train.next
		path.append(node)
		if train.waiting == &"turntable" and turntable_progress(node) < 1.0:
			status = &"turntable"
			blocked_at = RailwayGraph.block(train.node, train.next)
	for i in range(graph.points.size()):
		if graph.stations.has(node) and node != train.node:
			station = node
			if status == &"clear" and node != train.destination():
				status = &"wrong_station"
			break
		var to := active_exit(node)
		if to.is_empty() or path.has(to):
			status = &"wrong_station" if status == &"clear" else status
			break
		if status == &"clear":
			var block := RailwayGraph.block(node, to)
			status = entry_rule(train, node, to)
			if status == &"clear" and closure(block) == &"ducks":
				status = &"ducks"
			if status != &"clear":
				blocked_at = block
		path.append(to)
		node = to
	return {"path": path, "status": status, "blocked_at": blocked_at, "station": station}


func step() -> void:
	if finished:
		return
	ticks += 1
	time = ticks * STEP
	if not switch_locks.is_empty():
		for node: String in switch_locks.keys():
			if ice_remaining(node) <= 0.0:
				switch_locks.erase(node)
				switch_thawed.emit(node)
	if not avalanche_warnings.is_empty() and time >= avalanche_warnings[0]:
		avalanche_warnings.pop_front()
		avalanche_warning.emit()
	if endless and ticks % 30 == 0:
		_prune_temporary_closures()
	var backed_up := 0
	while not pending.is_empty() and pending[0].available <= time:
		var train: RailTrain = pending.pop_front()
		if occupied(train.node):
			backed_up += 1
			train.available = time + STEP
			pending.append(train)
			_sort_pending()
			continue
		train.delay = time - train.scheduled
		running.append(train)
		nodes_in_use[train.node] = train
	for train: RailTrain in running.duplicate():
		if train.deadline > 0.0 and time > train.deadline + (28.0 if relaxed else 0.0):
			_finish(false, &"deadline", train.service)
			return
		if time < stop_until and (train.kind != "runaway" or train.intervention):
			if _check_duck_collision(train, 0.0):
				return
			continue
		_advance(train)
		if finished:
			return
	_update_congestion(backed_up)


func occupied(node: String) -> bool:
	return nodes_in_use.has(node)


func signal_faulted(node: String) -> bool:
	return node in data.get("fault", []) and time < float(data.get("fault_until", INF))


func _prune_temporary_closures() -> void:
	for track: String in hazards.keys():
		var rules: Array = hazards[track]
		for index in range(rules.size() - 1, -1, -1):
			var hazard: Dictionary = rules[index]
			if hazard["type"] != "repair" and float(hazard.get("cycle", 0)) <= 0 \
					and time >= float(hazard["start"]) + float(hazard["duration"]):
				rules.remove_at(index)
		if rules.is_empty():
			hazards.erase(track)


func stars() -> int:
	if not won:
		return 0
	if optional_complete():
		return 3
	return 2 if total_delay <= float(data.get("par", 22.0)) else 1


func optional_complete() -> bool:
	if time > float(data.get("mastery_clock", INF)):
		return false
	match String(data.get("challenge", "clean")):
		"swift":
			return time <= float(data["target"])
		"delay":
			return total_delay <= float(data["target"])
		"repair":
			return repairs >= int(data["target"]) and emergency_uses == 0
		"fragile":
			return fragile_delivery_safe
		"route_pair":
			return route_goals_met.size() >= int(data["target"])
		"rescue":
			return emergency_uses == 1
		_:
			return emergency_uses == 0 and total_delay <= float(data.get("target", 15.0))


func entry_rule(train: RailTrain, from: String, to: String) -> StringName:
	if not signals.get(from, true):
		return &"hold"
	if turntable_progress(from) < 1.0:
		return &"turntable"
	var track := RailwayGraph.block(from, to)
	var rule := closure(track, train.kind, true)
	if rule != &"":
		return rule
	for other: String in graph.crossings[track]:
		if tracks_in_use.has(other) and tracks_in_use[other] != train:
			return &"conflict"
	if occupied(to) and nodes_in_use[to] != train:
		return &"conflict"
	if to in turntables and _turntable_has_train(to, train):
		return &"conflict"
	var single: PackedStringArray = data.get("single", PackedStringArray())
	if to in single and from not in single and single_section_occupant(train) != null:
		return &"conflict"
	return &"clear"


func single_section_occupant(exclude: RailTrain = null) -> RailTrain:
	var section: PackedStringArray = data.get("single", PackedStringArray())
	for train: RailTrain in running:
		if train != exclude and (train.node in section or train.next in section):
			return train
	return null


func _advance(train: RailTrain) -> void:
	if train.dwell > 0.0:
		train.dwell -= STEP
		return
	if train.next.is_empty():
		var to := active_exit(train.node)
		if to.is_empty():
			_finish(false, &"dead_end", train.service)
			return
		train.waiting = entry_rule(train, train.node, to)
		if train.waiting != &"clear":
			if train.waiting == &"conflict" and signal_faulted(train.node) and not relaxed:
				_finish(false, &"collision", train.service)
				return
			if train.waiting == &"conflict":
				train.conflict_time += STEP
				conflict_holds += STEP
			elif train.waiting == &"hold":
				signal_holds += STEP
			train.delay += STEP
			return
		train.conflict_time = maxf(0.0, train.conflict_time - STEP * 2.0)
		train.next = to
		tracks_in_use[RailwayGraph.block(train.node, to)] = train
		nodes_in_use[to] = train
	var track := RailwayGraph.block(train.node, train.next)
	var distance := graph.points[train.node].distance_to(graph.points[train.next])
	var speed := RailTrain.SPEEDS[train.kind] * float(data.get("slow", {}).get(track, 1.0))
	if train.intervention:
		speed = minf(speed, 46.0)
	if graph.stations.has(train.next) and train.kind != "runaway":
		speed = minf(speed, maxf(22.0, sqrt(210.0 * distance * (1.0 - train.fraction))))
	train.velocity = move_toward(train.velocity, speed, 108.0 * STEP)
	var step_distance := train.velocity * STEP
	if turntable_progress(train.next) < 1.0 and (1.0 - train.fraction) * distance - step_distance <= TURN_APPROACH_CLEAR:
		step_distance = maxf(0.0, (1.0 - train.fraction) * distance - TURN_APPROACH_CLEAR)
		train.velocity = 0.0
		train.waiting = &"turntable"
		train.delay += STEP
	elif train.waiting == &"turntable":
		train.waiting = &"clear"
	if hazards.has(track) and _check_duck_collision(train, step_distance):
		return
	train.rolled_distance += minf(step_distance, (1.0 - train.fraction) * distance)
	train.fraction += step_distance / distance
	if train.fraction >= 0.25 and nodes_in_use.get(train.node) == train:
		nodes_in_use.erase(train.node)
	if train.fraction < 1.0:
		return
	tracks_in_use.erase(track)
	train.previous_node = train.node
	train.node = train.next
	train.next = ""
	train.fraction = 0.0
	_on_track_exit(train, track)
	if graph.stations.has(train.node):
		_on_station(train)


func _check_duck_collision(train: RailTrain, advance: float) -> bool:
	if train.next.is_empty() or closure(RailwayGraph.block(train.node, train.next)) != &"ducks":
		return false
	var origin := graph.points[train.node]
	var destination := graph.points[train.next]
	var length := origin.distance_to(destination)
	var along := train.fraction * length
	var crossing := length * 0.5
	var nose := along + advance + RailTrain.BODY_HALF_LENGTH
	var tail := along - RailTrain.WAGON_GAP - RailTrain.BODY_HALF_LENGTH
	if nose < crossing - DUCK_CROSSING_HALF_WIDTH or tail > crossing + DUCK_CROSSING_HALF_WIDTH:
		return false
	_finish(false, &"duck_collision", train.service, origin.lerp(destination, 0.5))
	return true


func _on_track_exit(train: RailTrain, track: String) -> void:
	var route_goal: Dictionary = data.get("route_goals", {}).get(train.service, {})
	if not route_goal.is_empty() and track == route_goal["track"]:
		train.route_goal_used = true
	if train.service == _feature_detour.get("service", "") and track == _feature_detour.get("track", ""):
		train.feature_detour_used = true
	for hazard: Dictionary in hazards.get(track, []):
		if hazard["type"] == "repair" and train.can_repair() and not restored.has(track):
			restored[track] = true
			repairs += 1
			track_repaired.emit(track)
		elif train.kind == hazard.get("cleared_by", &"any") and reopening_in(hazard) > 0.0:
			hazard["duration"] = 0.0
			repairs += 1
			score += CLEARANCE_POINTS
			track_repaired.emit(track)
	if data.get("spring", []).has(train.node):
		signals[train.node] = false
	if switches.has(train.node) and data.get("ice", []).has(train.node):
		switch_locks[train.node] = time + 1.45


func _on_station(train: RailTrain) -> void:
	if train.kind == "runaway" and not train.intervention:
		_finish(false, &"runaway", train.service)
		return
	if train.node != train.destination():
		failed_stop = train.node
		expected_stop = train.destination()
		_finish(false, &"wrong_station", train.service)
		return
	var station := train.node
	train.call_index += 1
	var final_call := train.call_index == train.calls.size()
	if data.get("setpiece") == &"brassbell_archive" and station == "U" and not final_call:
		archive_revealed = true
	if final_call:
		nodes_in_use.erase(station)
		running.erase(train)
		deliveries += 1
		total_delay += train.delay
		if data.get("challenge") == "fragile" and train.cargo == "fragile_peaches":
			fragile_delivery_safe = not train.used_emergency and train.delay < float(data["target"])
		if train.route_goal_used and time <= float(data["route_goals"][train.service]["by"]):
			route_goals_met[train.service] = true
		var punctual := train.delay < 5.0
		on_time += int(punctual)
		score += 100 + (30 if punctual else 0)
		safe_streak += 1
		best_streak = maxi(best_streak, safe_streak)
		if congestion > 0.0:
			_set_congestion(congestion - CONGESTION_DELIVERY_RELIEF)
		if endless:
			_score_endless_arrival(train)
		else:
			score += mini(40, deliveries * 4)
	else:
		train.velocity = 0.0
		train.dwell = 1.7
	if not _feature_calls.is_empty():
		var call_id := train.service + "/" + station
		if call_id in _feature_calls:
			feature_visits[call_id] = time
			feature_detour_complete = feature_detour_complete or train.feature_detour_used
	train_arrived.emit(train, station, final_call)
	if not endless and deliveries == total:
		_finish(true, &"clear", "")


func _score_endless_arrival(train: RailTrain) -> void:
	score += mini(40, safe_streak * 4)
	if train.bonus_deadline > 0.0 and time <= train.bonus_deadline:
		timed_deliveries += 1
		score += TIMETABLE_POINTS
	if is_finite(train.reference_distance) and train.rolled_distance <= train.reference_distance * 1.12:
		efficient_deliveries += 1
		score += EFFICIENCY_POINTS


func _update_congestion(backed_up: int) -> void:
	var conflicted := 0
	var worst_service := ""
	var worst_wait := -1.0
	for train: RailTrain in running:
		if train.waiting == &"conflict":
			conflicted += 1
			if train.conflict_time > worst_wait:
				worst_wait = train.conflict_time
				worst_service = train.service
	var scale := 0.6 if relaxed else 1.0
	if not data.get("single", PackedStringArray()).is_empty():
		scale *= 0.65
	if conflicted > 0 or backed_up > 0:
		var delta := (conflicted * CONGESTION_CONFLICT_RATE + backed_up * CONGESTION_BACKUP_RATE) * STEP * scale
		_set_congestion(congestion + delta)
		if endless and congestion >= 1.0:
			if worst_service.is_empty() and not pending.is_empty():
				worst_service = pending[0].service
			_finish(false, &"congestion", worst_service)
	elif congestion > 0.0:
		_set_congestion(congestion - CONGESTION_RECOVERY_RATE * STEP)


func _set_congestion(next_level: float) -> void:
	var clamped := clampf(next_level, 0.0, 1.0)
	var next_warning := clamped >= CONGESTION_WARNING_LEVEL
	if is_equal_approx(clamped, congestion) and next_warning == congestion_warning:
		return
	congestion = clamped
	congestion_warning = next_warning
	congestion_changed.emit(congestion, congestion_warning)


func _sort_pending() -> void:
	pending.sort_custom(func(a: RailTrain, b: RailTrain) -> bool:
		return a.available < b.available or (a.available == b.available and a.service < b.service))


func _finish(success: bool, outcome: StringName, service: String, point := Vector2.INF) -> void:
	finished = true
	won = success
	reason = outcome
	failed_service = service
	failure_point = point
	if not success and not failure_point.is_finite():
		for train: RailTrain in running:
			if train.service == service:
				failure_point = train.position_on(graph)
				break
	ended.emit(success, outcome, service)
