extends RefCounted

const DEFAULT_SIGNAL := Color("#384c43")
const DEFAULT_HAT := Color("#39566b")
const LIVERY_MATERIAL := "Livery"


static func enable_vertex_palette(model: Node3D) -> void:
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		for index in part.mesh.get_surface_count():
			var paint := part.mesh.surface_get_material(index) as StandardMaterial3D
			if paint != null and paint.resource_name.ends_with(" palette"):
				paint.vertex_color_use_as_albedo = true


static func paint_vehicle(vehicle: Node3D, tint: Color) -> void:
	for child: Node in vehicle.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		for index in part.mesh.get_surface_count():
			var base := part.mesh.surface_get_material(index) as StandardMaterial3D
			if base != null and base.resource_name == LIVERY_MATERIAL:
				var paint := base.duplicate() as StandardMaterial3D
				paint.albedo_color = tint
				part.set_surface_override_material(index, paint)


static func signal_post(parent: Node3D, item: Dictionary, lamp: Material) -> MeshInstance3D:
	var tint: Color = item.get("color", DEFAULT_SIGNAL)
	var mark: int = item.get("mark", -1)
	var casing := finish(tint)
	var base := finish(tint.darkened(0.40))
	var badge := finish(tint.lightened(0.45))
	box(parent, Vector3(0, 0.075, 0), Vector3(0.26, 0.15, 0.26), base)
	cylinder(parent, Vector3(0, 0.49, 0), 0.043, 0.88, casing, 10)
	if mark in [3, 4, 7, 9]:
		sphere(parent, Vector3(0, 0.92, 0), Vector3(0.133, 0.131, 0.133), casing)
	else:
		box(parent, Vector3(0, 0.901, 0), Vector3(0.22, 0.23, 0.22), casing)
	if mark >= 0:
		var at := Vector3(0, 0.70 + (mark % 4) * 0.020, 0)
		cylinder(parent, at, 0.088, 0.036, badge, 12)
	if mark in [1, 4, 8]:
		cylinder(parent, Vector3(0.15 if mark == 8 else 0.0, 0.83, 0.092), 0.061, 0.056, badge, 8)
	return cylinder(parent, Vector3(0, 1.032, 0), 0.081, 0.095, lamp, 12)


static func station_decoration(parent: Node3D, item: Dictionary) -> Node3D:
	var display := Node3D.new()
	display.name = "StationDecoration"
	parent.add_child(display)
	if item.is_empty():
		return display
	var tint: Color = item["color"]
	var paint := finish(tint)
	var light := finish(tint.lightened(0.38))
	var wood := finish(Color("#77543e"))
	match int(item["mark"]):
		0, 4:
			box(display, Vector3(0, 0.14, 0), Vector3(0.60, 0.27, 0.25), wood)
			for i in range(5):
				var at := Vector3(-0.23 + i * 0.115, 0.32 + 0.040 * (i % 3), 0)
				sphere(display, at, Vector3(0.084, 0.097, 0.091), paint if i % 2 == 0 else light)
		1:
			for side in [-1, 1]:
				cylinder(display, Vector3(side * 0.24, 0.39, 0), 0.023, 0.78, wood, 8)
				sphere(display, Vector3(side * 0.24, 0.64, 0.075), Vector3(0.11, 0.13, 0.11), paint)
		2:
			for side in [-1, 1]:
				cylinder(display, Vector3(side * 0.31, 0.39, 0), 0.023, 0.78, wood, 8)
			box(display, Vector3(0, 0.73, 0), Vector3(0.66, 0.024, 0.022), wood)
			for index in 5:
				var flag := box(display, Vector3(-0.24 + index * 0.12, 0.67, 0), Vector3(0.087, 0.105, 0.028),
					paint if index % 2 == 0 else light)
				flag.rotation.z = 0.25 - (index * 0.10)
		3, 6:
			box(display, Vector3(0, 0.23, 0), Vector3(0.16, 0.46, 0.16), wood)
			var rim := cylinder(display, Vector3(0, 0.48, 0), 0.22, 0.16, paint, 20)
			rim.rotation.x = PI * 0.5
			var face := cylinder(display, Vector3(0, 0.48, 0.095), 0.175, 0.05, light, 20)
			face.rotation.x = PI * 0.5
			box(display, Vector3(0, 0.53, 0.126), Vector3(0.026, 0.14, 0.025), wood)
			box(display, Vector3(0.051, 0.48, 0.126), Vector3(0.10, 0.021, 0.023), wood)
		5:
			var snow := finish(Color("#ebf5ef"))
			sphere(display, Vector3(0, 0.20, 0), Vector3(0.24, 0.22, 0.24), snow)
			sphere(display, Vector3(0, 0.49, 0), Vector3(0.16, 0.16, 0.16), snow)
			cylinder(display, Vector3(0, 0.65, 0), 0.142, 0.10, paint, 10)
			sphere(display, Vector3(0, 0.49, 0.143), Vector3(0.047, 0.050, 0.072), wood)
		7, 8:
			var orchard: bool = item["mark"] == 8
			for slot in 2:
				var pot := Vector3(-0.19 + slot * 0.38, 0.22 - slot * 0.045, 0)
				cylinder(display, pot, 0.177, pot.y * 2.0, wood if orchard else paint, 12)
				cylinder(display, pot * Vector3(1, 1.83, 1), 0.19, 0.053, paint if orchard else light, 12)
		9:
			for side in [-1, 1]:
				box(display, Vector3(side * 0.28, 0.35, 0), Vector3(0.13, 0.7, 0.14), wood)
			box(display, Vector3(0, 0.75, 0), Vector3(0.74, 0.13, 0.19), paint)
			for index in 3:
				sphere(display, Vector3(-0.18 + index * 0.18, 0.84, 0.03), Vector3(0.098, 0.065, 0.083), light)
	return display


static func conductor(parent: Node3D, item: Dictionary, coat := Color("#36565e"),
		hand_up := false, complexion := Color("#d8a074")) -> Node3D:
	var person := Node3D.new()
	person.name = "Conductor"
	parent.add_child(person)
	var jacket := finish(coat)
	var brass := finish(Color("#dcb56e"))
	var skin := finish(complexion)
	var boot := finish(Color("#344037"))
	var legs: Array[Node3D] = []
	var arms: Array[Node3D] = []
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.114, 0.24, 0.01)
		person.add_child(leg)
		legs.append(leg)
		box(leg, Vector3(0, -0.163, 0.024), Vector3(0.149, 0.154, 0.249), boot)
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * 0.22, 0.51, 0.02)
		person.add_child(shoulder)
		arms.append(shoulder)
		if hand_up and side > 0:
			var arm := sphere(shoulder, Vector3(0.05, 0.07, 0.04), Vector3(0.074, 0.172, 0.087), jacket)
			arm.rotation.z = -0.46
			sphere(shoulder, Vector3(0.11, 0.21, 0.051), Vector3(0.064, 0.071, 0.060), skin)
		else:
			sphere(shoulder, Vector3(0, -0.102, -0.011), Vector3(0.075, 0.172, 0.090), jacket)
			sphere(shoulder, Vector3(0, -0.243, 0.013), Vector3(0.064, 0.067, 0.068), skin)
	person.set_meta("walking_legs", legs)
	person.set_meta("walking_arms", arms)
	sphere(person, Vector3(0, 0.379, 0), Vector3(0.205, 0.245, 0.144), jacket)
	sphere(person, Vector3(0, 0.693, 0), Vector3(0.189, 0.204, 0.165), skin)
	for side in [-1, 1]:
		sphere(person, Vector3(side * 0.172, 0.689, 0.013), Vector3(0.047, 0.061, 0.060), skin)
		sphere(person, Vector3(side * 0.069, 0.711, 0.148), Vector3.ONE * 0.023, boot)
	for button in 3:
		sphere(person, Vector3(0, 0.31 + button * 0.071, 0.14), Vector3.ONE * 0.025, brass)
	sphere(person, Vector3(0, 0.679, 0.157), Vector3(0.040, 0.035, 0.045), skin)
	var anchor := Node3D.new()
	anchor.name = "HatSocket"
	anchor.position.y = 0.828
	person.add_child(anchor)
	_hat(anchor, item, brass)
	return person


static func _hat(parent: Node3D, item: Dictionary, brass: Material) -> void:
	var tint: Color = item.get("color", DEFAULT_HAT)
	var mark: int = item.get("mark", 0)
	var paint := finish(tint)
	var ribbon := finish(tint.darkened(0.30))
	var width := [0.205, 0.217, 0.248, 0.181, 0.203, 0.229, 0.227, 0.207][mark] as float
	var height := [0.137, 0.093, 0.10, 0.150, 0.18, 0.18, 0.233, 0.160][mark] as float
	cylinder(parent, Vector3(0.0, 0.012, 0.020), width * 1.06, 0.044, ribbon, 18)
	if mark in [1, 4, 5]:
		sphere(parent, Vector3(0, height * 0.48, -0.016), Vector3(width, height * 0.80, width * 0.93), paint)
	else:
		cylinder(parent, Vector3(0, height * 0.52, -0.021), width * 0.86, height, paint, 18)
	if mark == 3:
		for index in 5:
			var point := Vector2.from_angle(index * TAU / 5.0) * width * 0.70
			cylinder(parent, Vector3(point.x, height, point.y), 0.043, 0.10, brass, 7)
	elif mark == 2:
		sphere(parent, Vector3(-width * 0.68, 0.061, width * 0.57), Vector3.ONE * 0.070, brass)
	else:
		sphere(parent, Vector3(0, height * 0.44, width * 0.81), Vector3(0.045, 0.045, 0.030), brass)


static func finish(color: Color, luminous := false) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.77
	if luminous:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint


static func box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return part(parent, mesh, at, material)


static func cylinder(parent: Node3D, at: Vector3, radius: float, height: float,
		material: Material, sides: int) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return part(parent, mesh, at, material)


static func sphere(parent: Node3D, at: Vector3, radii: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	var instance := part(parent, mesh, at, material)
	instance.scale = radii
	return instance


static func part(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = mesh
	result.position = at
	result.material_override = material
	parent.add_child(result)
	return result
