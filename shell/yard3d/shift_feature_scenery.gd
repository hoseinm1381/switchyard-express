extends Node3D

const Props := preload("res://shell/yard3d/cosmetic_models.gd")
const Paths := preload("res://shell/yard3d/rail_paths.gd")
const LOCAL_COLORS := [Color("#da7460"), Color("#5d9ba4"), Color("#daa45d")]

var _model: RailDispatch
var _callbacks: Dictionary[String, Callable] = {}
var _timber := Props.finish(Color("#704638"))
var _paper := Props.finish(Color("#fff0c1"))
var _mint := Props.finish(Color("#83bfad"))
var _brass := Props.finish(Color("#f4bc64"), true)
var _dim := Props.finish(Color("#726879"))


func build(model: RailDispatch, stations: Dictionary[String, Node3D], paths: Paths, occupied: Array[Vector3]) -> void:
	_model = model
	var feature: Dictionary = model.data["shift_feature"]
	for index in feature["calls"].size():
		var call: String = feature["calls"][index]
		var site: String = feature.get("sites", [])[index] if feature.has("sites") else call.get_slice("/", 1)
		var depot := stations[site]
		var base := Node3D.new()
		base.name = "%s_%s" % [feature["scene"], call.replace("/", "_")]
		base.position = _site(depot, paths, occupied)
		base.rotation.y = 0.18
		base.scale = Vector3.ONE * 1.14
		add_child(base)
		occupied.append(base.position)
		_callbacks[call] = _furnish(base, feature["scene"], index)
	present(0.0, false)


func present(ambient: float, motion: bool) -> void:
	for call in _callbacks:
		var revealed_at: float = _model.feature_visits.get(call, INF)
		var revealed := is_finite(revealed_at)
		var elapsed := maxf(0.0, _model.time - revealed_at)
		var reveal := smoothstep(0.0, 0.55, elapsed + 0.12) if revealed else 0.0
		_callbacks[call].call(ambient if motion else 0.0, elapsed if motion else 3.0,
			reveal if motion else float(revealed), revealed, _model.feature_detour_complete)


func _site(depot: Node3D, paths: Paths, taken: Array[Vector3]) -> Vector3:
	var across := depot.basis.x.normalized()
	var front := depot.basis.z.normalized()
	var best := Vector3.INF
	var best_score := -INF
	for distance: float in [1.64, 1.97, 2.26, 2.48]:
		for side: float in [-1.0, 1.0]:
			for depth: float in [0.20, -0.48, -0.88, 0.60]:
				var place := depot.position + across * distance * side + front * depth
				if absf(place.x) > 9.83 or absf(place.z) > 5.37:
					continue
				if taken.any(func(p: Vector3) -> bool: return p.distance_to(place) < 0.97):
					continue
				if paths.blocks.values().any(func(track: Curve3D) -> bool: return track.get_closest_point(place).distance_to(place) < 0.79):
					continue
				var toward_camera := place - depot.position
				var score := toward_camera.dot(Vector3(0.31, 0, 0.95)) * 0.56 - distance * 0.23
				if score > best_score:
					best_score = score
					best = place
	return best if best.is_finite() else depot.position + Vector3.UP * 1.18


func _furnish(base: Node3D, scene: StringName, index: int) -> Callable:
	match scene:
		&"keeper": return _keeper(base)
		&"sorting": return _sorting_hatch(base, index)
		&"ghost": return _ghost_signal(base)
		&"silver_pier": return _boats(base)
		&"night_mail": return _parcel_lamp(base, index)
		&"pigeon": return _pigeon(base)
		&"bakery": return _bakery(base)
		&"clinic": return _clinic(base)
		&"school": return _school(base, index)
		&"inspection": return _inspection(base, index)
	return Callable()


func _keeper(base: Node3D) -> Callable:
	Props.box(base, Vector3(0, 0.19, 0), Vector3(0.90, 0.11, 0.46), _timber)
	var keeper := Props.conductor(base, {"color": Color("#a65948"), "mark": 4}, Color("#4c6b7b"))
	keeper.scale = Vector3.ONE * 1.12
	var tag := Props.box(base, Vector3(-0.49, 0.35, 0.23), Vector3(0.17, 0.17, 0.15), _dim)
	return func(t: float, age: float, open: float, active: bool, _extra: bool) -> void:
		keeper.position = Vector3(0, lerpf(-0.12, 0.02, open), lerpf(-0.05, 0.28, open))
		keeper.rotation.x = lerpf(0.36 + sin(t * 2.0) * 0.08, -0.03, open)
		var arms: Array = keeper.get_meta("walking_arms")
		arms[1].rotation.x = -0.82 * open * (1.0 - smoothstep(1.3, 2.2, age))
		tag.material_override = _brass if active else _dim


func _sorting_hatch(base: Node3D, index: int) -> Callable:
	var paint := Props.finish(LOCAL_COLORS[index])
	Props.box(base, Vector3(0, 0.40, -0.13), Vector3(0.89, 0.80, 0.30), _timber)
	Props.box(base, Vector3(0, 0.81, -0.04), Vector3(1.01, 0.13, 0.67), paint)
	var shutter := Props.box(base, Vector3(0, 0.42, 0.028), Vector3(0.72, 0.54, 0.09), paint)
	var cargo := Node3D.new()
	base.add_child(cargo)
	cargo.position = Vector3(0, 0.24, 0.37)
	if index == 0:
		for i in 3:
			Props.box(cargo, Vector3((i - 1) * 0.20, 0, 0), Vector3(0.17, 0.24, 0.19), _paper)
	elif index == 1:
		for i in 2:
			Props.box(cargo, Vector3((i - 0.5) * 0.32, 0, 0), Vector3(0.27, 0.28, 0.18), paint)
			Props.box(cargo, Vector3((i - 0.5) * 0.32, 0.17, 0), Vector3(0.13, 0.07, 0.06), _brass)
	else:
		Props.box(cargo, Vector3(0, -0.04, 0), Vector3(0.63, 0.37, 0.43), paint)
		for slat in [-0.19, 0.0, 0.19]:
			Props.box(cargo, Vector3(slat, -0.04, 0.23), Vector3(0.04, 0.37, 0.025), _timber)
	return func(_t: float, _age: float, open: float, active: bool, _extra: bool) -> void:
		shutter.position.y = 0.42 + open * 0.53
		cargo.visible = active
		cargo.scale = Vector3.ONE * lerpf(0.55, 1.0, open)
		cargo.position.z = 0.21 + 0.20 * open


func _ghost_signal(base: Node3D) -> Callable:
	var violet := Props.finish(Color("#eac5ff"), true)
	Props.cylinder(base, Vector3(0, 0.42, 0), 0.072, 0.85, _timber, 10)
	Props.box(base, Vector3(0, 0.88, 0), Vector3(0.44, 0.36, 0.25), _timber)
	var pane := Props.sphere(base, Vector3(0, 0.89, 0.154), Vector3(0.14, 0.13, 0.042), _dim)
	var marker := Props.box(base, Vector3(0, 0.66, 0.14), Vector3(0.27, 0.045, 0.025), _paper)
	return func(_t: float, age: float, _open: float, active: bool, _extra: bool) -> void:
		var beat := fposmod(age, 2.10)
		var flashed := age >= 2.10 or beat < 0.28 or (beat >= 0.55 and beat < 0.83)
		pane.material_override = violet if active and flashed else _dim
		marker.material_override = violet if active else _paper


func _boats(base: Node3D) -> Callable:
	var water := Props.finish(Color("#5aabae"))
	var basin := Props.cylinder(base, Vector3(0, 0.07, 0), 0.63, 0.14, _timber, 20)
	basin.scale.z = 0.72
	Props.cylinder(base, Vector3(0, 0.15, 0), 0.57, 0.035, water, 20).scale.z = 0.72
	var boats: Array[Node3D] = []
	for index in 3:
		var boat := Node3D.new()
		base.add_child(boat)
		Props.box(boat, Vector3.ZERO, Vector3(0.24, 0.073, 0.13), Props.finish(LOCAL_COLORS[index]))
		Props.cylinder(boat, Vector3(0, 0.17, 0), 0.016, 0.30, _timber, 6)
		var sail := Props.box(boat, Vector3(0.07, 0.19, 0), Vector3(0.15, 0.19, 0.036), _paper)
		sail.rotation.z = 0.21
		boats.append(boat)
	return func(t: float, _age: float, open: float, active: bool, _extra: bool) -> void:
		for index in boats.size():
			var angle := index * TAU / boats.size() + t * 1.35
			var boat := boats[index]
			boat.visible = active
			boat.position = Vector3(cos(angle) * 0.37, 0.19 + sin(t * 2.3 + index) * 0.018, sin(angle) * 0.21)
			boat.rotation.y = -angle
			boat.scale = Vector3.ONE * lerpf(0.55, 1.0, open)


func _parcel_lamp(base: Node3D, index: int) -> Callable:
	var frame := Props.finish(LOCAL_COLORS[index])
	Props.box(base, Vector3(0, 0.24, 0), Vector3(0.55, 0.48, 0.44), _timber)
	var packet := Props.box(base, Vector3(0, 0.58, 0.06), Vector3(0.38, 0.27, 0.24), _paper)
	packet.rotation.z = 0.17 * (1 - 2 * index)
	Props.box(base, Vector3(0, 0.48, 0.26), Vector3(0.39, 0.38, 0.10), frame)
	var lamp := Props.box(base, Vector3(0, 0.51, 0.32), Vector3(0.19, 0.17, 0.045), _dim)
	return func(_t: float, _age: float, open: float, active: bool, _extra: bool) -> void:
		lamp.material_override = _brass if active else _dim
		packet.position.y = 0.36 + open * 0.31
		packet.visible = active


func _pigeon(base: Node3D) -> Callable:
	var slate := Props.finish(Color("#8498a9"))
	var plume := Props.finish(Color("#535d78"))
	Props.cylinder(base, Vector3(0, 0.29, 0), 0.17, 0.58, _timber, 10)
	Props.box(base, Vector3(0, 0.58, 0), Vector3(0.53, 0.11, 0.42), _paper)
	var bird := Node3D.new()
	base.add_child(bird)
	Props.sphere(bird, Vector3(0, 0.15, 0), Vector3(0.15, 0.13, 0.20), slate)
	Props.sphere(bird, Vector3(0, 0.28, 0.135), Vector3.ONE * 0.095, slate)
	Props.box(bird, Vector3(0, 0.27, 0.23), Vector3(0.046, 0.031, 0.10), _brass)
	var wings: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(side * 0.093, 0.17, 0)
		bird.add_child(wing)
		Props.sphere(wing, Vector3(side * 0.11, 0, -0.04), Vector3(0.20, 0.038, 0.15), plume)
		wings.append(wing)
	var flag := Props.box(base, Vector3(0.32, 0.32, 0.08), Vector3(0.26, 0.25, 0.045), _mint)
	var map := Props.box(bird, Vector3(0, 0.21, 0.29), Vector3(0.16, 0.025, 0.14), _paper)
	map.rotation.x = 0.42
	return func(t: float, age: float, _open: float, active: bool, _extra: bool) -> void:
		var flight := clampf(age / 2.45, 0.0, 1.0) if active else 0.0
		var amount := sin(flight * PI)
		bird.position = Vector3(sin(flight * TAU) * 0.71, 0.64 + amount * 0.97, amount * 0.32)
		bird.rotation.y = flight * TAU + sin(t * 1.2) * 0.28
		for i in wings.size():
			wings[i].rotation.z = (i * 2 - 1) * (0.52 + amount * (sin(t * 25.0) - 0.75))
		flag.visible = active
		map.visible = active and flight < 0.87


func _bakery(base: Node3D) -> Callable:
	var paint := Props.finish(Color("#bd6653"))
	Props.box(base, Vector3(0, 0.20, 0), Vector3(0.95, 0.40, 0.57), _timber)
	var oven := Props.box(base, Vector3(-0.22, 0.50, -0.13), Vector3(0.49, 0.41, 0.53), paint)
	var mouth := Props.box(oven, Vector3(0, -0.01, 0.27), Vector3(0.34, 0.20, 0.055), _dim)
	for i in 6:
		Props.box(base, Vector3((i - 2.5) * 0.15, 0.85, 0.07), Vector3(0.15, 0.055, 0.58),
			paint if i % 2 else _paper).rotation.x = 0.19
	var tray := Node3D.new()
	base.add_child(tray)
	tray.position = Vector3(0.18, 0.42, 0.31)
	for i in 3:
		Props.sphere(tray, Vector3(i * 0.18 - 0.18, 0.08, 0.05), Vector3(0.088, 0.065, 0.108), _brass)
	var steam := Props.sphere(tray, Vector3(0, 0.41, 0.04), Vector3(0.12, 0.18, 0.085), _paper)
	return func(t: float, _age: float, open: float, active: bool, extra: bool) -> void:
		mouth.material_override = _brass if active else _dim
		tray.visible = active
		tray.position.z = 0.13 + open * 0.30
		steam.position.y = 0.40 + sin(t * 2.1) * 0.11
		steam.visible = extra


func _clinic(base: Node3D) -> Callable:
	Props.box(base, Vector3(0, 0.48, 0), Vector3(0.88, 0.94, 0.48), _paper)
	Props.box(base, Vector3(0, 0.96, 0), Vector3(1.05, 0.13, 0.61), _mint)
	var window := Props.box(base, Vector3(0, 0.61, 0.248), Vector3(0.53, 0.32, 0.023), _dim)
	Props.box(base, Vector3(0, 0.45, 0.31), Vector3(0.18, 0.05, 0.055), _mint)
	Props.box(base, Vector3(0, 0.45, 0.31), Vector3(0.055, 0.17, 0.055), _mint)
	var curtains: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		curtains.append(Props.box(base, Vector3(side * 0.13, 0.62, 0.273), Vector3(0.26, 0.31, 0.038), _mint))
	var case := Props.box(base, Vector3(0, 0.09, 0.38), Vector3(0.46, 0.25, 0.25), _mint)
	return func(_t: float, _age: float, open: float, active: bool, _extra: bool) -> void:
		window.material_override = _brass if active else _dim
		case.visible = active
		for i in curtains.size():
			curtains[i].position.x = (i * 2 - 1) * lerpf(0.13, 0.33, open)
			curtains[i].scale.x = lerpf(1.0, 0.40, open)


func _school(base: Node3D, index: int) -> Callable:
	Props.cylinder(base, Vector3(0, 0.49, 0), 0.07, 0.98, _timber, 8)
	Props.box(base, Vector3(0, 0.91, 0.13), Vector3(0.51, 0.09, 0.29), _timber)
	var bell := Node3D.new()
	bell.position = Vector3(0, 0.88, 0.21)
	base.add_child(bell)
	Props.cylinder(bell, Vector3(0, -0.17, 0), 0.15, 0.22, _brass, 12).scale.x = 0.88
	var flag := Props.box(base, Vector3(0.27, 0.66, 0.04), Vector3(0.36, 0.24, 0.045),
		Props.finish(LOCAL_COLORS[index]))
	return func(t: float, age: float, _open: float, active: bool, _extra: bool) -> void:
		bell.rotation.z = sin(t * 13.0) * 0.65 * (1.0 - smoothstep(0.0, 2.0, age)) if active else 0.0
		flag.visible = active
		flag.rotation.y = sin(t * 3.0) * 0.29 if active else 0.0


func _inspection(base: Node3D, index: int) -> Callable:
	Props.cylinder(base, Vector3(0, 0.29, 0), 0.07, 0.58, _timber, 8)
	Props.box(base, Vector3(0, 0.64, 0.02), Vector3(0.68, 0.55, 0.18), _timber)
	var plate := Props.box(base, Vector3(0, 0.64, 0.13), Vector3(0.55, 0.43, 0.042), _paper)
	var stamp := Props.sphere(base, Vector3(0, 0.64, 0.17), Vector3(0.14, 0.14, 0.035), _dim)
	var stamp_size := stamp.scale
	var ribbon := Props.box(base, Vector3(0.39, 0.73, 0.13), Vector3(0.17, 0.42, 0.054), _brass)
	var seal := Props.finish(LOCAL_COLORS[index], true)
	return func(_t: float, _age: float, open: float, active: bool, extra: bool) -> void:
		plate.rotation.z = 0.12 * (1.0 - open)
		stamp.material_override = seal if active else _dim
		stamp.scale = stamp_size * lerpf(0.72, 1.0, open)
		ribbon.visible = extra and index == 0
