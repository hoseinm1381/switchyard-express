class_name RailwayGraph
extends RefCounted

var points: Dictionary[String, Vector2] = {}
var links: Dictionary[String, PackedStringArray] = {}
var stations: Dictionary[String, String] = {}
var signals: Dictionary[String, bool] = {}
var crossings: Dictionary[String, PackedStringArray] = {}
var _run_distances: Dictionary[String, float] = {}


func _init(data: Dictionary) -> void:
	for node: String in data["points"]:
		var xy: Array = data["points"][node]
		points[node] = Vector2(float(xy[0]), float(xy[1]))
		links[node] = PackedStringArray()
	for route: String in data["routes"]:
		var path := route.split(" ", false)
		for i in range(path.size() - 1):
			var exits := links[path[i]]
			if not exits.has(path[i + 1]):
				exits.append(path[i + 1])
				links[path[i]] = exits
	for node: String in data["stations"]:
		stations[node] = data["stations"][node]
	for node: String in data.get("signals", {}):
		signals[node] = data["signals"][node]
	_index_crossings()


static func block(from: String, to: String) -> String:
	return from + "/" + to if from < to else to + "/" + from


func reachable(from: String, to: String) -> bool:
	if not points.has(from) or not points.has(to):
		return false
	var pending: Array[String] = [from]
	var visited: Dictionary[String, bool] = {}
	while not pending.is_empty():
		var node: String = pending.pop_back()
		if node == to:
			return true
		if visited.has(node):
			continue
		visited[node] = true
		pending.append_array(links[node])
	return false


func service_distance(origin: String, calls: PackedStringArray) -> float:
	var route_length := 0.0
	for station: String in calls:
		var key := origin + ">" + station
		if not _run_distances.has(key):
			_run_distances[key] = _distance_to_call(origin, station)
		route_length += _run_distances[key]
		origin = station
	return route_length


func _distance_to_call(origin: String, station: String) -> float:
	if not links.has(origin) or not stations.has(station):
		return INF
	var remaining: Dictionary[String, float] = {origin: 0.0}
	var completed: Dictionary[String, bool] = {}
	while not remaining.is_empty():
		var next := ""
		var best := INF
		for candidate: String in remaining:
			if remaining[candidate] < best:
				next = candidate
				best = remaining[candidate]
		if next == station:
			return best
		remaining.erase(next)
		completed[next] = true
		# A service must call at any platform it enters. Only its starting platform may be traversed here.
		if next != origin and stations.has(next):
			continue
		for other: String in links[next]:
			if not completed.has(other):
				remaining[other] = minf(remaining.get(other, INF), best + points[next].distance_to(points[other]))
	return INF


func _index_crossings() -> void:
	var edges: Dictionary[String, PackedStringArray] = {}
	for from: String in links:
		for to: String in links[from]:
			var key := block(from, to)
			edges[key] = PackedStringArray([from, to])
			crossings[key] = PackedStringArray([key])
	var keys := edges.keys()
	for i in range(keys.size()):
		var a := edges[keys[i]]
		for j in range(i):
			var b := edges[keys[j]]
			if a[0] in b or a[1] in b:
				continue
			var crossing: Variant = Geometry2D.segment_intersects_segment(
				points[a[0]], points[a[1]], points[b[0]], points[b[1]])
			if crossing != null:
				var first := crossings[keys[i]]
				first.append(keys[j])
				crossings[keys[i]] = first
				var second := crossings[keys[j]]
				second.append(keys[i])
				crossings[keys[j]] = second
