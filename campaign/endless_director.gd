class_name EndlessDirector
extends RefCounted

const PROFILES := [
	{"spacing": Vector2(12.6, 6.4), "trains": Vector2i(2, 4), "recovery": 10,
		"cargo": ["mail", "passenger", "bakery", "freight", "express"], "event_every": 10, "event": "platform"},
	{"spacing": Vector2(12.2, 5.8), "trains": Vector2i(2, 5), "recovery": 12,
		"cargo": ["passenger", "mail", "freight", "bakery", "express"], "event_every": 8, "event": "fog"},
	{"spacing": Vector2(13.6, 7.0), "trains": Vector2i(2, 3), "recovery": 11,
		"cargo": ["mail", "passenger", "freight", "snowplow", "maintenance"], "event_every": 9, "event": "snow"},
	{"spacing": Vector2(10.6, 5.4), "trains": Vector2i(3, 5), "recovery": 15,
		"cargo": ["passenger", "freight", "mail", "express", "maintenance", "festival"], "event_every": 7, "event": "platform"},
	{"spacing": Vector2(12.0, 6.0), "trains": Vector2i(3, 5), "recovery": 14,
		"cargo": ["mail", "passenger", "freight", "express", "midnight", "festival"], "event_every": 7, "event": "platform"},
]
const STALL_PRESSURE_SECONDS := 24.0

var dispatch: RailDispatch
var random := RandomNumberGenerator.new()
var serial := 0
var _profile: Dictionary
var _routes: Array[String] = []
var _single_stop_routes: Array[String] = []
var _rotating_blocks: Array
var _previous := ""
var _previous_origin := ""
var _last_departure := 0.0
var _recovery_from := 0.0
var _recovery_until := 0.0
var _full_since := -1.0
var last_spawn_was_stall_pressure := false


func _init(model: RailDispatch, seed_value: int) -> void:
	dispatch = model
	random.seed = seed_value
	_profile = PROFILES[dispatch.data["id"]]
	_rotating_blocks = dispatch.data["rotating"]
	for route: String in dispatch.data["seeds"]:
		var parts := route.split("/")
		if parts.size() != 2:
			continue
		var calls := parts[1].split("+")
		if not is_finite(dispatch.graph.service_distance(parts[0], calls)):
			continue
		_routes.append(route)
		if calls.size() == 1:
			_single_stop_routes.append(route)


func prepare() -> void:
	if dispatch.finished or dispatch.pending.size() >= 2:
		return
	var at_capacity := dispatch.pending.size() + dispatch.running.size() >= traffic_limit()
	last_spawn_was_stall_pressure = false
	if at_capacity:
		if _full_since < 0.0:
			_full_since = dispatch.time
		# Prevent indefinite survival by continuing approaching demand if the yard stays full too long.
		if dispatch.time - _full_since < STALL_PRESSURE_SECONDS:
			return
		_full_since = dispatch.time
		last_spawn_was_stall_pressure = true
	else:
		_full_since = -1.0
	var spacing := interval()
	var start := maxf(dispatch.time + spacing, _last_departure + spacing)
	if serial > 0 and serial % int(_profile["recovery"]) == 0:
		_recovery_from = _last_departure + spacing
		_recovery_until = maxf(start, _recovery_from + 7.0)
		start = _recovery_until
	_last_departure = start
	serial += 1
	var event := _event_for(start)
	var route := _select_route(event.has("cleared_by"))
	var kind := _select_cargo(event)
	var calls := route[1].split("+")
	var service := {"id": "%02d" % serial, "at": start, "kind": kind, "from": route[0], "calls": calls}
	var route_seconds := dispatch.graph.service_distance(route[0], calls) / RailTrain.SPEEDS[kind]
	var dwell_seconds := (calls.size() - 1) * 2.7
	if (kind == "express" or kind == "midnight") and tier() >= 2:
		service["bonus_by"] = start + ceilf(route_seconds + dwell_seconds + 10.0)
	if (kind == "express" or kind == "midnight") and tier() >= 3 and not event.has("cleared_by"):
		# Fair hard deadline with generous safety margin above physical minimum transit time.
		var margin := (42.0 if dispatch.data["id"] == 2 else 36.0) + (calls.size() - 1) * 14.0
		service["by"] = start + ceilf(route_seconds + dwell_seconds + margin)
	dispatch.enqueue(service)
	if not event.is_empty():
		dispatch.add_hazard(event)


func tier() -> int:
	return mini(4, 1 + dispatch.deliveries / 12)


func interval() -> float:
	var spacing: Vector2 = _profile["spacing"]
	return lerpf(spacing.x, spacing.y, clampf(dispatch.deliveries / 48.0, 0.0, 1.0))


func traffic_limit() -> int:
	var limits: Vector2i = _profile["trains"]
	return limits.x + roundi((limits.y - limits.x) * (tier() - 1) / 3.0)


func in_recovery() -> bool:
	return dispatch.time >= _recovery_from and dispatch.time < _recovery_until


func recovery_remaining() -> float:
	return _recovery_until - dispatch.time if in_recovery() else 0.0


func _select_route(plow: bool) -> PackedStringArray:
	if plow:
		_previous = "A/U"
		_previous_origin = "A"
		return PackedStringArray(["A", "U"])
	var routes := _routes if tier() >= 2 else _single_stop_routes
	var best_score := INF
	var candidates: Array[String] = []
	for route: String in routes:
		var score := _route_pressure(route)
		if score < best_score - 0.01:
			best_score = score
			candidates = [route]
		elif absf(score - best_score) <= 0.75:
			candidates.append(route)
	var selected := candidates[random.randi_range(0, candidates.size() - 1)]
	_previous = selected
	_previous_origin = selected.split("/")[0]
	return selected.split("/")


func _route_pressure(route: String) -> float:
	var parts := route.split("/")
	var origin := parts[0]
	var calls := parts[1].split("+")
	var score := 0.0
	if route == _previous:
		score += 4.0
	if origin == _previous_origin:
		score += 2.0
	if dispatch.occupied(origin):
		score += 5.0
	for pending_train: RailTrain in dispatch.pending:
		if pending_train.node == origin:
			score += 3.5
		if pending_train.calls[0] == calls[0]:
			score += 1.0
	for running_train: RailTrain in dispatch.running:
		if running_train.node == origin:
			score += 2.5
		if running_train.destination() == calls[0]:
			score += 1.2
		if not running_train.next.is_empty():
			var block := RailwayGraph.block(running_train.node, running_train.next)
			if origin in block.split("/"):
				score += 1.5
	for track: String in dispatch.hazards:
		if dispatch.closure(track, "", true) != &"":
			if calls[0] in track.split("/"):
				score += 2.2
	return score


func _select_cargo(event: Dictionary) -> String:
	if event.has("cleared_by"):
		return "snowplow"
	if dispatch.data.get("festival", false) and serial % 3 == 0:
		return "festival" if serial % 6 == 0 else "midnight"
	var cargo: Array = _profile["cargo"]
	return cargo[random.randi_range(0, mini(cargo.size() - 1, 1 + tier()))]


func _event_for(start: float) -> Dictionary:
	var period: int = _profile["event_every"]
	if period == 0 or serial < period or serial % period != 0:
		return {}
	var track: String = _rotating_blocks[(serial / period - 1) % _rotating_blocks.size()]
	var kind: String = _profile["event"]
	var event := {"type": kind, "track": track, "start": start + 4.0, "duration": 4.0 + tier()}
	if kind == "snow":
		event["duration"] = 32.0
		event["cleared_by"] = "snowplow"
	elif dispatch.data["id"] == 4 and serial % (period * 2) == 0:
		event["type"] = "bridge"
	return event
