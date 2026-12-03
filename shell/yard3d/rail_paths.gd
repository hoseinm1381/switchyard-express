extends RefCounted

const SCALE := 0.025
const ORIGIN := Vector2(403.0, 250.0)
const GAUGE := 0.42
const RAIL_TOP := 0.14

var nodes: Dictionary[String, Vector3] = {}
var blocks: Dictionary[String, Curve3D] = {}
var curved: Dictionary[String, bool] = {}
var crossings: PackedVector3Array = []


func _init(graph: RailwayGraph, turntables: PackedStringArray = PackedStringArray(),
		structures: PackedStringArray = PackedStringArray(), authored_turnouts := false) -> void:
	for node: String in graph.points:
		nodes[node] = map_point(graph.points[node])
	for block: String in graph.crossings:
		var ends := block.split("/")
		var centerline := Curve3D.new()
		centerline.add_point(nodes[ends[0]])
		centerline.add_point(nodes[ends[1]])
		blocks[block] = centerline
		for other: String in graph.crossings[block]:
			if other <= block:
				continue
			var pair := other.split("/")
			var intersection: Variant = Geometry2D.segment_intersects_segment(
				graph.points[ends[0]], graph.points[ends[1]], graph.points[pair[0]], graph.points[pair[1]])
			if intersection != null:
				crossings.append(map_point(intersection))
	for block: String in blocks:
		var ends := block.split("/")
		if graph.crossings[block].size() > 1 or block in structures or ends[0] in turntables or ends[1] in turntables:
			continue
		var a := nodes[ends[0]]
		var b := nodes[ends[1]]
		if authored_turnouts:
			# Every approach meets the next block with the same longitudinal tangent.
			var tangent := Vector3(b.x - a.x, 0.0, 0.0) * 0.47
			var centerline := Curve3D.new()
			centerline.bake_interval = 0.075
			centerline.add_point(a, Vector3.ZERO, tangent)
			centerline.add_point(b, -tangent, Vector3.ZERO)
			blocks[block] = centerline
			curved[block] = true
			continue
		var chord := (b - a) / 3.0
		var sideways := Vector3.UP.cross(chord).normalized() * minf(0.42, chord.length() * 0.22)
		var curve := Curve3D.new()
		curve.bake_interval = 0.16
		curve.add_point(a, Vector3.ZERO, chord + sideways)
		curve.add_point(b, -chord + sideways, Vector3.ZERO)
		if _crosses_other_block(ends, curve):
			continue
		blocks[block] = curve
		curved[block] = true


func _crosses_other_block(ends: PackedStringArray, curve: Curve3D) -> bool:
	var vertices := curve.get_baked_points()
	for block: String in blocks:
		var other := block.split("/")
		if other[0] in ends or other[1] in ends:
			continue
		var samples := blocks[block].get_baked_points() if curved.has(block) else PackedVector3Array([nodes[other[0]], nodes[other[1]]])
		for index in range(1, vertices.size()):
			var a := Vector2(vertices[index - 1].x, vertices[index - 1].z)
			var b := Vector2(vertices[index].x, vertices[index].z)
			for step in range(1, samples.size()):
				var c := Vector2(samples[step - 1].x, samples[step - 1].z)
				var d := Vector2(samples[step].x, samples[step].z)
				if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
					return true
	return false


static func map_point(point: Vector2) -> Vector3:
	var ground := (point - ORIGIN) * SCALE
	return Vector3(ground.x, RAIL_TOP, ground.y)


func length(from: String, to: String) -> float:
	return blocks[RailwayGraph.block(from, to)].get_baked_length()


func sample(from: String, to: String, distance: float) -> Transform3D:
	var curve := blocks[RailwayGraph.block(from, to)]
	var span := curve.get_baked_length()
	var along := clampf(distance, 0.0, span)
	var forward := from < to
	var offset := along if forward else span - along
	var point := curve.sample_baked(offset)
	var tangent := curve.sample_baked(minf(span, offset + 0.04)) - curve.sample_baked(maxf(0.0, offset - 0.04))
	if not forward:
		tangent = -tangent
	point += tangent.normalized() * (distance - along)
	return Transform3D(Basis.looking_at(tangent, Vector3.UP, true), point)
