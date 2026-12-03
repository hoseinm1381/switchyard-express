extends RefCounted

const Props := preload("res://shell/yard3d/cosmetic_models.gd")
const Walk := preload("res://shell/platform_walk.gd")
const Paths := preload("res://shell/yard3d/rail_paths.gd")
const COATS := ["#8a4c52", "#3b6373", "#9d6834", "#587247", "#6e5679"]
const CAPS := ["#c18a64", "#b8aa78", "#5a394a", "#854e3d", "#8c774c"]
const SKIN := ["#c88560", "#d9a270", "#ae7256", "#e7b58b"]

var visitors: Array[Visitor] = []


func place(parent: Node3D, model: RailDispatch, stations: Dictionary[String, Node3D],
		paths: Paths, occupied: Array[Vector3]) -> void:
	var market: bool = model.data.get("market", false)
	if not market and model.data.get("setpiece") != &"bellflower":
		return
	var stone := Props.finish(Color("#8d745e" if market else "#bd9b73"))
	var trim := Props.finish(Color("#e49b5b" if market else "#f0ca82"), market)
	for station: String in (["U", "M"] if market else ["U"]):
		var depot := stations[station]
		var at := court_location(depot, paths, occupied)
		if not at.is_finite():
			continue
		occupied.append(at)
		var court := Node3D.new()
		court.name = "MarketPromenade" if market else "FestivalPromenade"
		parent.add_child(court)
		court.position = at
		court.rotation.y = depot.rotation.y
		Props.box(court, Vector3(0, 0.045, 0), Vector3(1.86, 0.09, 1.26), stone)
		for foot in [-1, 1]:
			Props.box(court, Vector3(foot * 0.81, 0.095, -0.51), Vector3(0.13, 0.09, 0.16), trim)
		for slot in (2 if market else 3):
			var index := visitors.size()
			var person := Props.conductor(court, {"color": Color(CAPS[index]), "mark": (index + 2) % 5},
				Color(COATS[index]), false, Color(SKIN[index % SKIN.size()]))
			person.scale = Vector3.ONE * (0.53 if index % 3 == 2 else 0.68)
			person.position.y = 0.09
			var arc := Vector2(0.65 - slot * 0.12, 0.37 - (slot % 2) * 0.19)
			visitors.append(Visitor.new(person, station, index, arc, false))


func court_location(depot: Node3D, paths: Paths, occupied: Array[Vector3]) -> Vector3:
	var across := depot.basis.x.normalized()
	var front := depot.basis.z.normalized()
	var candidates: Array[Vector2] = []
	for radius: float in [1.85, 2.25, 2.75, 3.25, 3.80]:
		for sector in 16:
			candidates.append(Vector2.from_angle(PI + sector * TAU / 16.0) * radius)
	for offset in candidates:
		var at := depot.position + across * offset.x + front * offset.y
		if absf(at.x) > 9.2 or absf(at.z) > 4.7:
			continue
		if occupied.any(func(prop: Vector3) -> bool: return prop.distance_to(at) < 1.56):
			continue
		if paths.blocks.values().any(func(track: Curve3D) -> bool: return track.get_closest_point(at).distance_to(at) < 1.30):
			continue
		return at
	return Vector3.INF


func greet(person: Node3D, station: String, wave: bool) -> void:
	visitors.append(Visitor.new(person, station, visitors.size(), Vector2.ZERO, wave))


func present(age: float, motion: bool, model: RailDispatch, arrivals: Dictionary[String, float]) -> void:
	for visitor in visitors:
		var arrival: float = arrivals.get(visitor.station, -20.0)
		var receiving := model.time - arrival < 2.8
		visitor.present(age, motion, receiving)


class Visitor extends RefCounted:
	var person: Node3D
	var station: String
	var index: int
	var span: Vector2
	var can_wave: bool
	var home: Vector3
	var initial_yaw: float
	var legs: Array[Node3D]
	var arms: Array[Node3D]

	func _init(body: Node3D, platform: String, visitor_index: int, walk_span: Vector2, wave: bool) -> void:
		person = body
		station = platform
		index = visitor_index
		span = walk_span
		can_wave = wave
		home = person.position
		initial_yaw = person.rotation.y
		legs.assign(body.get_meta("walking_legs"))
		arms.assign(body.get_meta("walking_arms"))
		present(0.0, false, false)

	func present(age: float, motion: bool, receiving: bool) -> void:
		var clock := age if motion else 0.0
		var point := Walk.offset(clock, index, span)
		var travel := Walk.pace(clock, index, span)
		var stride := minf(1.0, travel.length() * 1.8) if motion else 0.0
		var cycle := clock * TAU * (1.34 + index * 0.027) + index * 1.43
		var breathe := sin(clock * 2.2 + index) * 0.024 if motion else 0.0
		var wave := sin(clock * 9.2 + index) * 0.27 if motion and can_wave and receiving else 0.0
		person.position = home + Vector3(point.x, absf(sin(cycle)) * stride * 0.038, point.y)
		person.rotation.y = atan2(travel.x, travel.y) if not span.is_zero_approx() else initial_yaw + breathe
		person.rotation.z = breathe
		for side in 2:
			var step := sin(cycle + side * PI) * stride
			legs[side].rotation.x = step * 0.48
			arms[side].rotation.x = -step * 0.49
		arms[1].rotation.z = wave
