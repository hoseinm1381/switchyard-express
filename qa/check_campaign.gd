extends SceneTree

const Driver := preload("res://qa/reference_driver.gd")

var failures := 0
var cleared := 0
var perfect := 0
var total_time := 0.0


func _initialize() -> void:
	var campaign := Operations.new()
	_check(campaign.missions.size() == 48, "Campaign should contain exactly 48 missions.")
	var seen: Dictionary[String, bool] = {}
	for definition: Dictionary in campaign.missions:
		var signature := _topology(definition["routes"])
		_check(not seen.has(signature), "Repeated topology: %s" % definition["title"])
		seen[signature] = true
		_play(definition)
	print("CAMPAIGN %d cleared, %d mastery, %.1f simulated gameplay minutes, %d issues" \
		% [cleared, perfect, total_time / 60.0, failures])
	_check_turntable(campaign.missions[26])
	for index in range(5):
		_endless(index)
	_endless(Operations.FESTIVAL_MAP, 42, 600, true)
	if "--stress" in OS.get_cmdline_user_args():
		for index in range(5):
			_endless(index, 901, 1800)
			_endless(index, 290, 1800)
		_endless(Operations.FESTIVAL_MAP, 901, 1800, true)
		_endless(Operations.FESTIVAL_MAP, 290, 1800, true)
	quit(1 if failures else 0)


func _topology(routes: PackedStringArray) -> String:
	var edges: Array[String] = []
	for route: String in routes:
		var stops := route.split(" ", false)
		for index in range(stops.size() - 1):
			var edge := stops[index] + ">" + stops[index + 1]
			if edge not in edges:
				edges.append(edge)
	edges.sort()
	return "/".join(edges)


func _play(definition: Dictionary) -> void:
	var model := RailDispatch.new(definition)
	var label: String = "%02d %s" % [int(definition["id"]) + 1, definition["title"]]
	for rule: Dictionary in definition["hazards"]:
		_check(model.graph.crossings.has(rule["track"]), "%s has unknown block %s" % [label, rule["track"]])
	for train: RailTrain in model.pending:
		var node: String = train.node
		for call: String in train.calls:
			_check(model.graph.stations.has(call) and model.graph.reachable(node, call), "%s service %s cannot reach %s from %s" % [label, train.service, call, node])
			node = call
	for tick in range(18000):
		if model.finished:
			break
		Driver.drive(model)
		model.step()
	if model.won:
		cleared += 1
		perfect += int(model.optional_complete())
		total_time += model.time
		print("%s | %.1fs | %d stars | %.1fs holds" % [label, model.time, model.stars(), model.total_delay])
	else:
		var stuck: Array[String] = []
		for train: RailTrain in model.running:
			stuck.append("%s %s>%s to %s (%s)" % [train.service, train.node, train.next, train.destination(), train.waiting])
		_check(false, "%s %.1fs %s %s | %s" % [label, model.time, model.reason, model.failed_service, ", ".join(stuck)])


func _endless(index: int, seed := 42, seconds := 600, festival := false) -> void:
	var model := RailDispatch.new(Operations.endless_map(index, festival), false, true)
	var director := EndlessDirector.new(model, seed + index)
	var label := "FESTIVAL" if festival else "ENDLESS %d" % (index + 1)
	var previous := 0
	var previous_serial := 0
	var previous_departure := 0.0
	var last_arrival := 0.0
	var gaps := 0
	var in_gap := false
	var cargo: Dictionary[String, bool] = {}
	var events: Dictionary[String, bool] = {}
	var initial_interval := director.interval()
	var initial_limit := director.traffic_limit()
	for tick in range(30 * seconds):
		director.prepare()
		if previous_serial != director.serial:
			previous_serial = director.serial
			var service := model.pending.back() as RailTrain
			var within_room := model.running.size() + model.pending.size() <= director.traffic_limit() or director.last_spawn_was_stall_pressure
			_check(service.available - previous_departure >= director.interval() - 0.001 and
				within_room and
				is_finite(service.reference_distance), "%s issues a reachable service with room and time." % label)
			previous_departure = service.available
			cargo[service.kind] = true
			for track: String in model.hazards:
				for hazard: Dictionary in model.hazards[track]:
					events[hazard["type"]] = true
		if director.in_recovery() and not in_gap:
			gaps += 1
		in_gap = director.in_recovery()
		Driver.drive(model)
		model.step()
		if model.finished:
			break
		if model.deliveries != previous:
			previous = model.deliveries
			last_arrival = model.time
		if model.time - last_arrival > 75.0:
			break
	_check(not model.finished and model.deliveries >= seconds / 15 and model.time >= seconds - 0.1,
		"%s (seed %d) stopped at %.1fs after %d trains (%.1fs since arrival)." %
		[label, seed + index, model.time, model.deliveries, model.time - last_arrival])
	_check(director.tier() == 4 and director.interval() < initial_interval and director.traffic_limit() > initial_limit
		and gaps > 0 and cargo.size() >= 4, "%s ramps up traffic, widens the cargo mix, and leaves recovery gaps." % label)
	var expected_events := [["platform"], ["fog"], ["snow"], ["platform"], ["platform", "bridge"]][index] as Array
	_check(events.size() == expected_events.size() and events.has_all(expected_events), "%s runs its own events." % label)
	_check(model.best_streak == model.deliveries and model.efficient_deliveries > 0 and
		(index == 2 or model.timed_deliveries > 0), "%s awards safety, efficient routing, and scheduled express bonuses." % label)
	if index == 2:
		_check(cargo.has("snowplow") and model.repairs > 0, "%s has a plow that reopens a snowbound block before timeout." % label)
	if festival:
		_check(cargo.has("festival") and cargo.has("midnight"), "%s runs both celebration services." % label)
	if model.time < seconds - 0.1:
		for train: RailTrain in model.running:
			print("  %s at %s via %s to %s (%s)" % [train.service, train.node,
				model.active_exit(train.node), train.destination(), train.waiting])
	print("%s | seed %d | %.1fs | %d deliveries | %d points | %d traffic gaps | %d timed | %d efficient | %d reopened" %
		[label, seed + index, model.time, model.deliveries, model.score, gaps, model.timed_deliveries,
		model.efficient_deliveries, model.repairs])
	_check(model.emergency_stop() and model.safe_streak == 0 and model.best_streak == model.deliveries,
		"%s emergency stop resets the current streak and preserves the longest." % label)


func _check_turntable(definition: Dictionary) -> void:
	var exercise := definition.duplicate(true)
	exercise["trains"] = [
		{"id": "01", "kind": "freight", "at": 0.0, "from": "B", "calls": ["M"]},
		{"id": "02", "kind": "mail", "at": 100.0, "from": "A", "calls": ["U"]},
	]
	var model := RailDispatch.new(exercise)
	var freight := model.pending[0]
	var center := model.graph.points["E"]
	var preparation: Array[String] = []
	for exit in model.graph.links["E"]:
		preparation.append(model.active_exit("E"))
		_check(model.cycle("E", false), "All turntable exits can be selected with the clock stopped.")
	_check(preparation == ["G", "H", "I"] and model.turntable_progress("E") == 1.0,
		"The Brassbell bridge has three aligned exits during planning.")
	for tick in range(240):
		if freight.next == "E" and freight.position_on(model.graph).distance_to(center) < RailDispatch.TURN_APPROACH_CLEAR + 4.0:
			break
		model.step()
	_check(model.cycle("E") and model.entry_rule(freight, "E", "H") == &"turntable" and
		model.preview(freight)["status"] == &"turntable" and not model.cycle("E"),
		"An unlocked turntable starts one rotation and reports its own blocked-route status.")
	var paused_at_rim := false
	for tick in range(30):
		if freight.waiting == &"turntable":
			paused_at_rim = true
			_check(is_equal_approx(freight.position_on(model.graph).distance_to(center), RailDispatch.TURN_APPROACH_CLEAR),
				"The train stays precisely at the rim during a rotation.")
			if model.turntable_progress("E") < 1.0:
				var preview := model.preview(freight)
				_check(preview["status"] == &"turntable" and preview["blocked_at"] == RailwayGraph.block(freight.node, freight.next),
					"The preview marks the occupied approach while the train waits at the rim.")
		if model.turntable_progress("E") == 1.0:
			break
		model.step()
	var on_bridge := false
	var wagon_locked := false
	var next_train := model.pending[0]
	for tick in range(450):
		model.step()
		if freight.node == "E" and freight.next == "":
			on_bridge = model.is_locked("E") and not model.cycle("E")
		if freight.node == "E" and freight.next == "H":
			var distance := freight.position_on(model.graph).distance_to(center)
			if distance > RailDispatch.TURN_LIP + RailTrain.WAGON_GAP and distance < RailDispatch.TURN_TAIL_CLEAR:
				wagon_locked = model.is_locked("E") and not model.cycle("E") and \
					model.entry_rule(next_train, "D", "E") == &"conflict"
		if model.deliveries > 0 or model.finished:
			break
	_check(paused_at_rim and on_bridge and wagon_locked and model.deliveries == 1 and model.cycle("E"),
		"The bridge holds an approaching train, locks for its wagon, and unlocks after it delivers to the aligned exit.")
	print("TURNTABLE 3 exits; approaching train held at %.0f; wagon clearance %.0f" %
		[RailDispatch.TURN_APPROACH_CLEAR, RailDispatch.TURN_TAIL_CLEAR])


func _check(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		print("FAIL ", issue)
