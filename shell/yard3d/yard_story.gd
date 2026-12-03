extends Node3D

const Heartline := preload("res://shell/heartline_moments.gd")
const YardPeople := preload("res://shell/yard3d/yard_people.gd")
const Props := preload("res://shell/yard3d/cosmetic_models.gd")
const FINISH := ["#ffc85f", "#f08772", "#acf0bd", "#a9d9f1"]
const PAPER_COUNT := 48

var people := YardPeople.new()
var model: RailDispatch
var scene: StringName
var windows: Dictionary[String, Array] = {}
var arrival_at: Dictionary[String, float] = {}
var dim: StandardMaterial3D
var welcome: StandardMaterial3D
var paper: MultiMeshInstance3D
var paper_origin := Vector3.ZERO
var station_origins: Dictionary[String, Vector3] = {}
var last_festival_arrival := -10.0


func build(dispatch: RailDispatch, stations: Dictionary[String, Node3D]) -> void:
	model = dispatch
	scene = StringName(model.data.get("setpiece", ""))
	dim = StandardMaterial3D.new()
	dim.albedo_color = Color("#38424a")
	dim.roughness = 0.84
	welcome = StandardMaterial3D.new()
	welcome.albedo_color = Color("#ffe6a0")
	welcome.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for station: String in stations:
		var depot := stations[station]
		station_origins[station] = depot.position
		for node: Node in depot.find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			for surface in part.mesh.get_surface_count():
				var finish := part.mesh.surface_get_material(surface)
				if finish != null and finish.resource_name.begins_with("Warm window light"):
					windows.get_or_add(station, []).append([part, surface])
		if scene in [&"heartline_power", &"heartline_midnight"]:
			_set_windows(station, dim)
	if scene == &"heartline_finale" or model.data.get("festival", false):
		var terminal: Node3D = stations.get("U", stations.values()[0])
		_build_paper(terminal.position)
	model.train_arrived.connect(_arrival)


func present(heartline: Heartline, motion: bool, ambient: float) -> void:
	people.present(ambient, motion, model, arrival_at)
	for station: String in windows:
		var available := true
		if scene == &"heartline_power":
			available = heartline != null and heartline.powered.has(station)
		elif scene == &"heartline_midnight":
			available = heartline != null and station in heartline.midnight_calls
		var received: bool = model.time - arrival_at.get(station, -10.0) < 1.1
		var finish: Material = dim
		if available:
			finish = welcome if received and motion else null
		_set_windows(station, finish)
	if paper == null:
		return
	var age: float = heartline.finish_age if heartline != null and heartline.finish_age >= 0.0 else model.time - last_festival_arrival
	paper.visible = motion and age >= 0.0 and age < 2.35
	if paper.visible:
		_scatter(age)


func open_forecourt(depot: Node3D, station: String) -> void:
	var gate := Node3D.new()
	gate.name = "ArrivalLanterns"
	depot.add_child(gate)
	Props.box(gate, Vector3(0, 0.021, 0.705), Vector3(4.5, 0.10, 0.46), Props.finish(Color("#85725b")))
	Props.box(gate, Vector3(0, 0.074, 0.913), Vector3(4.53, 0.049, 0.13), Props.finish(Color("#d2b783")))
	_greeting_party(gate, station)
	var iron := Props.finish(Color("#584738"))
	var wood := Props.finish(Color("#84513e"))
	for side: float in [-1.0, 1.0]:
		var x := side * 1.40
		Props.box(gate, Vector3(x, 0.13, 0.72), Vector3(0.21, 0.26, 0.22), wood)
		Props.cylinder(gate, Vector3(x, 0.85, 0.72), 0.034, 1.57, iron, 8)
		Props.box(gate, Vector3(x, 1.42, 0.78), Vector3(0.15, 0.21, 0.16), welcome)
		Props.box(gate, Vector3(x, 1.55, 0.78), Vector3(0.21, 0.06, 0.215), iron)
		Props.box(gate, Vector3(x, 1.55, 0.844), Vector3(0.045, 0.045, 0.25), iron)
	var bunting := SurfaceTool.new()
	bunting.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 10:
		var x := -1.40 + index * 0.28
		var a := Vector3(x, 1.36 + absf(x) * 0.136, 0.96)
		var b := Vector3(x + 0.28, 1.36 + absf(x + 0.28) * 0.136, 0.96)
		var cord_width := Vector3.UP * 0.022
		bunting.set_color(Color("#584738"))
		for point: Vector3 in [a, b, a - cord_width, b, b - cord_width, a - cord_width]:
			bunting.add_vertex(point)
		bunting.set_color(Color(FINISH[index % FINISH.size()]))
		bunting.add_vertex(a.lerp(b, 0.12))
		bunting.add_vertex(a.lerp(b, 0.88))
		bunting.add_vertex(a.lerp(b, 0.60) + Vector3(0, -0.18, 0.035))
	var flags := MeshInstance3D.new()
	flags.mesh = bunting.commit()
	var cloth := Props.finish(Color.WHITE, true)
	cloth.vertex_color_use_as_albedo = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	flags.material_override = cloth
	gate.add_child(flags)


func _greeting_party(parent: Node3D, station: String) -> void:
	var company := Node3D.new()
	company.name = "PlatformGreetingParty"
	parent.add_child(company)
	for outfit: Array in [
		[Vector3(-2.05, 0.09, 0.62), 0.69, -0.49, "#7a4b48", "#593b39", "#bb8061", 4, false],
		[Vector3(-1.48, 0.09, 0.84), 0.74, -0.22, "#335865", "#365f70", "#dfaa7d", 0, true],
		[Vector3(1.09, 0.09, 0.88), 0.72, 0.27, "#a16933", "#836038", "#d5956e", 3, true],
		[Vector3(1.75, 0.09, 0.60), 0.59, 0.42, "#64724d", "#685389", "#e3b985", 1, false],
	]:
		var visitor := Props.conductor(company, {"color": Color(outfit[4]), "mark": outfit[6]},
			Color(outfit[3]), outfit[7], Color(outfit[5]))
		visitor.position = outfit[0]
		visitor.scale = Vector3.ONE * float(outfit[1])
		visitor.rotation.y = outfit[2]
		people.greet(visitor, station, outfit[7])


func _arrival(train: RailTrain, station: String, final_call: bool) -> void:
	arrival_at[station] = model.time
	if paper != null and final_call and station_origins.has(station):
		if scene == &"heartline_finale":
			paper_origin = station_origins[station]
		elif train.kind == "festival" and model.data.get("festival", false):
			paper_origin = station_origins[station]
			last_festival_arrival = model.time


func _set_windows(station: String, finish: Material) -> void:
	for slot: Array in windows.get(station, []):
		var part: MeshInstance3D = slot[0]
		var surface: int = slot[1]
		if part.get_surface_override_material(surface) != finish:
			part.set_surface_override_material(surface, finish)


func _build_paper(at: Vector3) -> void:
	paper_origin = at
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var faces := BoxMesh.new()
	faces.size = Vector3(0.055, 0.015, 0.094)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = faces
	batch.instance_count = PAPER_COUNT
	for index in PAPER_COUNT:
		batch.set_instance_color(index, Color(FINISH[index % FINISH.size()]))
	paper = MultiMeshInstance3D.new()
	paper.name = "FestivalConfetti"
	paper.multimesh = batch
	paper.material_override = finish
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.visible = false
	add_child(paper)


func _scatter(age: float) -> void:
	for index in PAPER_COUNT:
		var angle := index * 2.399963
		var launch := Vector3(cos(angle), 0.0, sin(angle))
		var drift := launch * (0.44 + float(index % 6) * 0.15)
		var height := 0.82 + (1.9 + float(index % 4) * 0.30) * age - 1.16 * age * age
		var position := paper_origin + launch * 0.45 + drift * age + Vector3.UP * maxf(height, 0.05)
		var facing := Basis(Vector3(1.0, 0.7, 0.2).normalized(), angle + age * 4.0)
		paper.multimesh.set_instance_transform(index, Transform3D(facing, position))
