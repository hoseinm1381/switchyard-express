class_name RailTrain
extends RefCounted

const SPEEDS: Dictionary[String, float] = {
	"mail": 74.0, "passenger": 67.0, "bakery": 65.0, "freight": 53.0,
	"express": 112.0, "maintenance": 62.0, "rescue": 98.0, "festival": 73.0,
	"snowplow": 61.0, "midnight": 89.0, "runaway": 125.0,
}
const WAGON_GAP := 35.0
const BODY_HALF_LENGTH := 21.0

var service: String
var kind: String
var cargo: String
var used_emergency := false
var route_goal_used := false
var feature_detour_used := false
var calls: PackedStringArray
var call_index := 0
var node: String
var next := ""
var previous_node := ""
var fraction := 0.0
var velocity := 0.0
var rolled_distance := 0.0
var reference_distance := 0.0
var dwell := 0.0
var delay := 0.0
var conflict_time := 0.0
var deadline: float
var bonus_deadline: float
var scheduled: float
var available: float
var waiting: StringName
var intervention := false


func _init(spec: Dictionary) -> void:
	service = str(spec["id"])
	kind = str(spec["kind"])
	cargo = str(spec.get("cargo", ""))
	node = str(spec["from"])
	calls = PackedStringArray(spec["calls"])
	scheduled = float(spec["at"])
	available = scheduled
	deadline = float(spec.get("by", 0.0))
	bonus_deadline = float(spec.get("bonus_by", 0.0))


func destination() -> String:
	return calls[call_index] if call_index < calls.size() else ""


func can_repair() -> bool:
	return kind in ["maintenance", "snowplow"]


func position_on(graph: RailwayGraph) -> Vector2:
	var origin := graph.points[node]
	return origin if next.is_empty() else origin.lerp(graph.points[next], fraction)


func position_behind(graph: RailwayGraph, gap: float) -> Vector2:
	var origin := graph.points[node]
	if not next.is_empty():
		var forward := graph.points[next] - origin
		var covered := forward.length() * fraction
		if gap <= covered or previous_node.is_empty():
			return origin + forward.normalized() * (covered - gap)
		gap -= covered
	if not previous_node.is_empty():
		return origin + (graph.points[previous_node] - origin).normalized() * gap
	var exits := graph.links[node]
	var direction := Vector2.LEFT if exits.is_empty() else (origin - graph.points[exits[0]]).normalized()
	return origin + direction * gap
