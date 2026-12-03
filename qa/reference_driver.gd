extends RefCounted


static func drive(model: RailDispatch, command := Callable()) -> void:
	for train: RailTrain in model.running:
		if train.kind == "runaway" and train.next != "" and train.fraction >= 0.34 \
				and not train.intervention and RailwayGraph.block(train.node, train.next) == model.data["siding"]:
			_execute(model, command, "emergency", "")
		if train.next.is_empty():
			_plan(model, train, train.node, true, command)
		elif train.next in model.turntables or (train.fraction > 0.56 and train.next in model.data.get("ice", [])):
			_plan(model, train, train.next, false, command)


static func _plan(model: RailDispatch, train: RailTrain, node: String, at_node: bool, command: Callable) -> void:
	var options := model.graph.links[node]
	var exit := ""
	var fastest := INF
	for other: String in options:
		var via := RailwayGraph.block(node, other)
		var fee := _edge_fee(model, train, via)
		var cost := fee + _remaining(model, train, other, [node])
		if cost < fastest:
			fastest = cost
			exit = other
	if not exit.is_empty() and model.switches.has(node) and not model.is_locked(node):
		for i in range(options.size()):
			if model.active_exit(node) == exit or not _execute(model, command, "point", node):
				break
	if at_node and model.signals.has(node):
		var to := model.active_exit(node)
		if to.is_empty():
			return
		var track := RailwayGraph.block(node, to)
		if duck_signal_should_hold(model, track):
			if model.signals[node]:
				_execute(model, command, "signal", node)
			return
		var was_open := model.signals[node]
		if not was_open:
			_execute(model, command, "signal", node)
		if model.entry_rule(train, node, to) == &"conflict" and model.signal_faulted(node):
			_execute(model, command, "signal", node)


static func duck_signal_should_hold(model: RailDispatch, track: String) -> bool:
	for hazard: Dictionary in model.hazards.get(track, []):
		if hazard["type"] == "ducks" and (model.reopening_in(hazard) > 0.0 or model.closure_starts_in(hazard) <= 4.0):
			return true
	return false


static func _execute(model: RailDispatch, command: Callable, action: String, node: String) -> bool:
	if command.is_valid():
		return command.call(action, node)
	match action:
		"point": return model.cycle(node)
		"signal": return model.toggle_signal(node)
		"emergency": return model.emergency_stop()
	return false


static func _remaining(model: RailDispatch, train: RailTrain, node: String, visited: Array[String]) -> float:
	if model.graph.stations.has(node):
		return 0.0 if node == train.destination() else INF
	if node in visited:
		return INF
	var seen := visited.duplicate()
	seen.append(node)
	var shortest := INF
	for other: String in model.graph.links[node]:
		var via := RailwayGraph.block(node, other)
		shortest = minf(shortest, _edge_fee(model, train, via) + _remaining(model, train, other, seen))
	return shortest


static func _edge_fee(model: RailDispatch, train: RailTrain, track: String) -> float:
	var ends := track.split("/")
	var cost := model.graph.points[ends[0]].distance_to(model.graph.points[ends[1]]) / RailTrain.SPEEDS[train.kind]
	if model.closure(track, train.kind) != &"":
		cost += 18.0
	return cost
