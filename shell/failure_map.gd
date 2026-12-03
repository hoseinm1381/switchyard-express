extends Control

var graph: RailwayGraph
var point: Vector2
var bounds: Rect2


func _init(network: RailwayGraph, location: Vector2) -> void:
	graph = network
	point = location
	var nodes := graph.points.values()
	bounds = Rect2(nodes.front(), Vector2.ZERO)
	for position: Vector2 in nodes:
		bounds = bounds.expand(position)
	custom_minimum_size.y = 54
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var span := bounds.size.max(Vector2.ONE)
	var inset := Vector2(8, 8)
	var scale_fit := minf((size.x - inset.x * 2.0) / span.x, (size.y - inset.y * 2.0) / span.y)
	var offset := (size - span * scale_fit) * 0.5 - bounds.position * scale_fit
	for from: String in graph.links:
		var start: Vector2 = offset + graph.points[from] * scale_fit
		for to: String in graph.links[from]:
			var finish: Vector2 = offset + graph.points[to] * scale_fit
			draw_line(start, finish, DeskStyle.BRASS, 2, true)
	var marker := offset + point * scale_fit
	draw_circle(marker, 8, DeskStyle.INK, true, -1, true)
	draw_arc(marker, 7, 0, TAU, 20, DeskStyle.DANGER, 2, true)
	draw_line(marker - Vector2(3.5, 0), marker + Vector2(3.5, 0), DeskStyle.DANGER, 2, true)
