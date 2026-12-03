extends RefCounted

const ATLAS := preload("res://art/frostpeak_moments.png")
const CELL := Vector2(56, 56)
const TUNNEL := "E/G"
const VIADUCT := "E/H"
const TUNNEL_MOUTHS := [0.22, 0.72]
const SNOW := Color("#d9e4df")
const ICE := Color("#a8d7e0")
const SHALE := Color("#526978")

var thawed_at: Dictionary[String, float] = {}
var cleared_at: Dictionary[String, float] = {}
var tower_deliveries := 0
var warning_since := -INF


func terrain(target: CanvasItem, scene: StringName, night: bool) -> void:
	for ridge in range(3):
		var x := 65.0 + 291.0 * ridge
		var peak := 44.0 + 14 * (ridge % 2)
		var slope := PackedVector2Array([Vector2(x - 49, 118), Vector2(x + 3, peak), Vector2(x + 46, 78),
			Vector2(x + 72, 60), Vector2(x + 119, 115)])
		target.draw_colored_polygon(slope, Color("#495e71") if night else Color("#647f90"))
		var cap := PackedVector2Array([Vector2(x - 14, peak + 24), Vector2(x + 3, peak), Vector2(x + 31, peak + 24),
			Vector2(x + 18, peak + 23), Vector2(x + 13, peak + 19), Vector2(x + 5, peak + 27)])
		target.draw_colored_polygon(cap, Color("#91b6be") if night else SNOW)
	for n in range(10):
		var at := Vector2(40 + fposmod(n * 211.0, 700), 158 + fposmod(n * 73.0, 300))
		target.draw_polyline(PackedVector2Array([at, at + Vector2(24, -3), at + Vector2(44, 4)]),
			Color("#d8edeb28"), 9.0, true)
	if scene == &"viaduct":
		_gorge(target)


func _gorge(target: CanvasItem) -> void:
	var rim := PackedVector2Array([Vector2(273, 67), Vector2(375, 120), Vector2(378, 168), Vector2(451, 244),
		Vector2(429, 309), Vector2(481, 390), Vector2(476, 471), Vector2(369, 418),
		Vector2(370, 345), Vector2(295, 291), Vector2(318, 236), Vector2(285, 185)])
	target.draw_colored_polygon(rim, Color("#657c8c"))
	var floor := PackedVector2Array([Vector2(291, 102), Vector2(356, 138), Vector2(361, 188), Vector2(410, 235),
		Vector2(400, 312), Vector2(447, 407), Vector2(437, 458), Vector2(392, 410),
		Vector2(390, 348), Vector2(326, 285), Vector2(343, 238), Vector2(312, 183)])
	target.draw_colored_polygon(floor, Color("#3e586d"))
	target.draw_polyline(PackedVector2Array([Vector2(317, 142), Vector2(341, 196), Vector2(375, 260),
		Vector2(365, 286), Vector2(403, 346), Vector2(413, 415)]), Color("#86b6c1"), 14, true)
	target.draw_polyline(rim.slice(0, 7), Color("#c9e1dd"), 7, true)


func structure(target: CanvasItem, a: Vector2, b: Vector2, track: String, scene: StringName) -> void:
	if scene != &"viaduct" or track != VIADUCT:
		return
	for i in range(6):
		var pier := a.lerp(b, 0.19 + i * 0.128)
		var height := 15 + mini(i, 5 - i) * 11
		target.draw_line(pier + Vector2(0, 3), pier + Vector2(0, height), Color("#465262"), 12, true)
		target.draw_line(pier + Vector2(-2, 4), pier + Vector2(-2, height), Color("#82969d"), 5, true)
		if i < 5:
			target.draw_line(pier + Vector2(0, height - 5), a.lerp(b, 0.19 + (i + 1) * 0.128) + Vector2(0, 9),
				Color("#5a646c"), 4, true)
	var deck_a := a.lerp(b, 0.12)
	var deck_b := a.lerp(b, 0.89)
	target.draw_line(deck_a + Vector2(0, 5), deck_b + Vector2(0, 5), Color("#3e4e5c"), 27, true)
	target.draw_line(deck_a + Vector2(0, 15), deck_b + Vector2(0, 15), Color("#c2bb9b"), 2, true)


func props(target: CanvasItem, model: RailDispatch, scene: StringName, motion: bool) -> void:
	match scene:
		&"twin_tunnels":
			var from := model.graph.points["E"]
			var to := model.graph.points["G"]
			for link in TUNNEL_MOUTHS:
				_sprite(target, from.lerp(to, link) + Vector2(0, 10), 0, 1.29)
		&"avalanche":
			var at := model.graph.points["G"] + Vector2(-47, 7)
			_sprite(target, at, 2, 1.30)
			var active := model.closure("D/G") == &"snow" or model.closure("E/G") == &"snow"
			var warning := model.time - warning_since < 10.0
			_lamp(target, at + Vector2(-1, -54), active or warning, true)
		&"snowplow":
			if not model.restored.has("D/G"):
				_drift(target, model.graph.points["D"].lerp(model.graph.points["G"], 0.51))
		&"frostpeak_tower":
			var at := model.graph.points["U"] + Vector2(51, -7)
			_sprite(target, at, 1, 1.45)
			var lit := tower_panels(model)
			for lamp_index in range(3):
				_lamp(target, at + Vector2(-6 + lamp_index * 8.7, -32), lit > lamp_index, false)
	for track: String in cleared_at:
		var age := model.time - cleared_at[track]
		if age < 1.0:
			var ends := track.split("/")
			_chips(target, model.graph.points[ends[0]].lerp(model.graph.points[ends[1]], 0.75), age, motion)
	for node: String in thawed_at:
		var age := (model.time - thawed_at[node]) / 0.72
		if age < 1.0:
			_chips(target, model.graph.points[node], age, motion)


func tower_panels(model: RailDispatch) -> int:
	var panels := int(model.restored.has("G/U")) + int(model.restored.has("H/U"))
	return mini(panels + int(tower_deliveries >= 2 and panels == 2), 3)


func covers_stock(position: Vector2, model: RailDispatch) -> bool:
	if model.data.get("setpiece") != &"twin_tunnels":
		return false
	var from := model.graph.points["E"]
	var to := model.graph.points["G"]
	for link in TUNNEL_MOUTHS:
		if position.distance_to(from.lerp(to, link)) < 26.0:
			return true
	return false


func _drift(target: CanvasItem, at: Vector2) -> void:
	for i in range(5):
		var puff := at + Vector2(i * 15 - 28, sin(float(i) * 0.8) * 17 - 9)
		target.draw_circle(puff + Vector2(2, 4), 14, ICE, true, -1, true)
		target.draw_circle(puff, 13, SNOW, true, -1, true)


func _lamp(target: CanvasItem, at: Vector2, lit: bool, warning: bool) -> void:
	if lit:
		target.draw_circle(at, 8, Color("#eeb36d66"), true, -1, true)
	target.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color("#fbe5ad") if lit else SHALE)
	if lit and warning:
		target.draw_line(at + Vector2(-10, 0), at + Vector2(-16, -5), Color("#ffd88d"), 2, true)
		target.draw_line(at + Vector2(10, 0), at + Vector2(16, -5), Color("#ffd88d"), 2, true)


func _chips(target: CanvasItem, at: Vector2, age: float, motion: bool) -> void:
	var spread := age if motion else 0.37
	for i in range(8):
		var ray := Vector2.from_angle(-PI * (0.15 + i * 0.10))
		var point := at + ray * (12 + spread * (27 + i * 2))
		var tint := Color(SNOW if i % 2 == 0 else ICE, (1.0 - age) * 0.94)
		target.draw_line(point, point + ray * 8.0, tint, 3, true)


func _sprite(target: CanvasItem, at: Vector2, frame: int, size_multiplier: float) -> void:
	var extent := CELL * size_multiplier
	target.draw_texture_rect_region(ATLAS, Rect2(at - extent * Vector2(0.5, 0.93), extent),
		Rect2(Vector2(frame * CELL.x, 0), CELL))
