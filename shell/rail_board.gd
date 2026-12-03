class_name RailBoard
extends DispatchBoard

const WORLD := Vector2(806, 500)
const TERRAIN := ["#769866", "#547f79", "#7d9aab", "#8f806a", "#557876", "#748c62"]
const CANOPY := ["#527d4e", "#315f59", "#557989", "#5c7360", "#3a635b", "#52694c"]
const LIGHT := ["#a2b56f", "#87aa9b", "#c2d5d7", "#b5a286", "#82a698", "#aab77c"]
const CARGO := {
	"mail": "#e78b72", "passenger": "#aacae5", "bakery": "#edbb63", "freight": "#a6ba87",
	"express": "#e9d28d", "maintenance": "#d3ad76", "snowplow": "#c2e2e6", "rescue": "#ef8b76",
	"festival": "#e6a9cc", "midnight": "#b8addd", "runaway": "#ffab7d",
}
const FeatureMarks := preload("res://shell/shift_feature_marks.gd")
const Market := preload("res://shell/night_market.gd")
const Brassbell := preload("res://shell/brassbell_moments.gd")
const DEPOTS := [
	preload("res://art/depot_whistlewood.png"), preload("res://art/depot_fogbrook.png"),
	preload("res://art/depot_frostpeak.png"), preload("res://art/depot_brassbell.png"),
	preload("res://art/depot_stormwatch.png"), preload("res://art/depot_heartline.png"),
]

var focus_regions: Array[Dictionary] = []
var visible_tracks: Array[PackedStringArray] = []
var scenery: Array[Vector3] = []
var scale_factor := 1.0
var offset := Vector2.ZERO
var locomotive_livery: Dictionary
var wagon_livery: Dictionary
var whistle_livery: Dictionary


func configure(dispatch: RailDispatch, appearance: Dictionary, contrast: bool, animate: bool) -> void:
	super.configure(dispatch, appearance, contrast, animate)
	locomotive_livery = RailCatalog.item(equipped.get("0", ""))
	wagon_livery = RailCatalog.item(equipped.get("1", ""))
	whistle_livery = RailCatalog.item(equipped.get("4", ""))
	focus_regions.clear()
	visible_tracks.clear()
	scenery.clear()
	var drawn: Dictionary[String, bool] = {}
	for from: String in model.graph.links:
		for to: String in model.graph.links[from]:
			var track := RailwayGraph.block(from, to)
			if not drawn.has(track):
				drawn[track] = true
				visible_tracks.append(PackedStringArray([from, to]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 423 + int(model.data["id"]) * 71
	for index in range(92):
		var point := Vector2(rng.randf_range(14, 790), rng.randf_range(28, 475))
		if _scenery_fits(point):
			scenery.append(Vector3(point.x, point.y, rng.randf_range(0.5, 1.4)))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _gui_input(event: InputEvent) -> void:
	if not model or model.finished:
		return
	if event is InputEventMouseMotion:
		var mouse := event as InputEventMouseMotion
		var train := _stock_at(_world(mouse.position), 18.0)
		if train != null:
			selected = train
			train_selected.emit(train)
		return
	var position_in_control: Vector2
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		position_in_control = event.position
	elif event is InputEventScreenTouch and event.pressed:
		position_in_control = event.position
	else:
		return
	var world := _world(position_in_control)
	var nearest: Dictionary = {}
	var hit_radius := maxf(22.0, (29.0 if DeskStyle.compact else 18.0) / scale_factor)
	var distance := INF
	for target: Dictionary in focus_regions:
		var center: Vector2 = target["position"]
		var gap := world.distance_to(center)
		if gap <= minf(distance, maxf(hit_radius, target.get("radius", 0.0))):
			distance = gap
			nearest = target
	if not nearest.is_empty():
		if nearest["signal"]:
			signal_pressed.emit(nearest["node"])
		else:
			point_pressed.emit(nearest["node"])
		accept_event()
		return
	selected = null
	var train := _stock_at(world, 29.0)
	if train != null:
		selected = train
		accept_event()
	train_selected.emit(selected)


func _stock_at(point: Vector2, radius: float) -> RailTrain:
	var nearest: RailTrain
	var best := radius
	var rail_level := point + Vector2(0, 8)
	for train: RailTrain in model.running:
		var engine := train.position_on(model.graph)
		var wagon := train.position_behind(model.graph, RollingStock.WAGON_GAP)
		var engine_distance := engine.distance_to(rail_level) if not _stock_covered(engine) else INF
		var wagon_distance := wagon.distance_to(rail_level) if not _stock_covered(wagon) else INF
		var distance := minf(engine_distance, wagon_distance)
		if distance < best:
			nearest = train
			best = distance
	return nearest


func outcome_frame(_push: float, _framing: float, _cue: StringName, _age: float, point: Vector2, _special: bool) -> Vector2:
	return offset + point * scale_factor if point.is_finite() else size * Vector2(0.37, 0.48)


func _world(point: Vector2) -> Vector2:
	return (point - offset) / scale_factor


func _draw() -> void:
	if not model:
		return
	scale_factor = maxf(0.1, minf(size.x / WORLD.x, size.y / WORLD.y))
	offset = (size - WORLD * scale_factor) * 0.5
	draw_set_transform(offset, 0, Vector2.ONE * scale_factor)
	_land()
	for endpoints: PackedStringArray in visible_tracks:
		_rail(endpoints[0], endpoints[1])
	_draw_yard_activity()
	var preview := model.preview(selected) if model.running.has(selected) or model.pending.has(selected) else {}
	if not preview.is_empty():
		_draw_preview(selected, preview)
	_draw_stations(preview.get("station", ""))
	opening_moments.draw(self, model, motion)
	if fogbrook != null:
		fogbrook.props(self, model, motion)
	if frostpeak != null:
		frostpeak.props(self, model, yard_scene, motion)
	if region == 3:
		Brassbell.props(self, model, yard_scene, motion)
	if stormwatch != null:
		stormwatch.props(self, model, yard_scene, motion)
	if heartline != null:
		heartline.props(self, model, yard_scene, motion)
	_draw_track_notices()
	_draw_controls()
	if model.data.get("setpiece") == &"fogbrook_mist":
		var caption_size := maxi(15, roundi(13.0 / scale_factor)) if DeskStyle.compact else 15
		_chip(Vector2(134, 459), Strap.ui("ui.occupied_blocks").format(
			{"count": Strap.number(model.tracks_in_use.size())}), DeskStyle.INK, DeskStyle.GOLD, caption_size)
	for train: RailTrain in model.running:
		_engine(train)
	if frostpeak != null:
		_draw_mountain_notices()
	if region == 3:
		_draw_city_notice()
	if stormwatch != null:
		var legend := stormwatch.status(model, yard_scene)
		if not legend.is_empty():
			var caption_size := maxi(15, roundi(13.0 / scale_factor)) if DeskStyle.compact else 15
			_chip(Vector2(464, 49), legend, DeskStyle.INK, DeskStyle.GOLD, caption_size)
	if heartline != null:
		var legend := heartline.status(model, yard_scene)
		if not legend.is_empty():
			var caption_size := maxi(15, roundi(13.0 / scale_factor)) if DeskStyle.compact else 15
			_chip(Vector2(464, 49), legend, DeskStyle.INK, DeskStyle.GOLD, caption_size)
	_draw_arrivals()
	draw_set_transform(Vector2.ZERO)


func _land() -> void:
	var land := Color.html(TERRAIN[region])
	if stormwatch != null:
		land = land.darkened(0.11)
		if yard_scene == &"storm_blackout" and model.closure("H/M") == &"power":
			land = land.darkened(0.23)
	if model.data.get("night", false):
		land = land.darkened(0.25)
	draw_style_box(DeskStyle.box(land, land.lightened(0.21), 22), Rect2(Vector2.ZERO, WORLD))
	var bright := Color.html(LIGHT[region])
	for stripe in range(6):
		var alpha := 0.047 if stripe % 2 == 0 else 0.025
		var y := 62.0 + stripe * 69
		draw_polyline(PackedVector2Array([Vector2(11, y), Vector2(205, y - 17),
			Vector2(404, y + 9), Vector2(595, y - 14), Vector2(793, y + 4)]), Color(bright, alpha), 30, true)
	if fogbrook != null:
		fogbrook.terrain(self, model, motion)
	if frostpeak != null:
		frostpeak.terrain(self, yard_scene, model.data.get("night", false))
	if region == 3:
		Brassbell.terrain(self)
	if stormwatch != null:
		stormwatch.terrain(self, model, yard_scene, motion)
	if heartline != null:
		heartline.terrain(self, model, yard_scene)
	for sample: Vector3 in scenery:
		_tree(Vector2(sample.x, sample.y), sample.z, bright)
	if model.data.get("rain", false):
		var streak := Vector2(5, 12) if stormwatch != null else Vector2(3, 8)
		var rain_tint := Color("#c4d7e23d") if stormwatch != null else Color("#c4d7e228")
		for index in range(50 if stormwatch != null else 26):
			var shift := model.time * 84.0 if motion else 0.0
			var cloud := Vector2(18 + fposmod(index * 163 + shift * 0.3, 770),
				18 + fposmod(index * 89 + shift, 450))
			draw_line(cloud, cloud + streak, rain_tint, 1.3, true)
	if model.data.get("fog", false):
		if fogbrook != null:
			fogbrook.mist(self, model.time, motion, high_contrast)
		else:
			for index in range(5):
				draw_circle(Vector2(83 + index * 155, 31 + (index % 2) * 20), 24 + index * 3, Color("#abaeaa24"), true, -1.0, true)
	var heading := (Strap.ui("ui.s_rail_district") % Strap.ui("region.%d.place" % (region + 1))).to_upper()
	_text(Vector2(24, 31), heading, 14, Color("#fcf1cf"), 0)
	_text(Vector2(765, 472), Strap.ui("ui.compass_north"), 13, Color("#fff2c6"), -1)
	_chevron(Vector2(777, 460), Vector2.UP, Color("#fff2c6"))
	draw_line(Vector2(24, 44), Vector2(183, 44), Color("#fff2c650"), 1)


func _scenery_fits(point: Vector2) -> bool:
	if point.x < 205 and point.y < 54:
		return false
	if region == 3 and Brassbell.occupies(point):
		return false
	if model.data.get("setpiece") == &"opening_bridge" and point.x >= 540.0 and point.x < 690.0:
		return false
	if fogbrook != null and Geometry2D.is_point_in_polygon(point, PackedVector2Array(Fogbrook.LAKE)):
		return false
	if model.data.get("market", false) and Market.occupies(point):
		return false
	for node: String in model.graph.points:
		if point.distance_to(model.graph.points[node]) < 57.0:
			return false
	for endpoints: PackedStringArray in visible_tracks:
		var nearest := Geometry2D.get_closest_point_to_segment(point, model.graph.points[endpoints[0]], model.graph.points[endpoints[1]])
		if point.distance_to(nearest) < 23.0:
			return false
	return true


func _tree(at: Vector2, size_multiplier: float, light: Color) -> void:
	var shade := Color.html(CANOPY[region])
	var s := size_multiplier
	if region == 3:
		draw_colored_polygon(PackedVector2Array([at + Vector2(-11, 1) * s, at + Vector2(-11, -14) * s,
			at + Vector2(9, -14) * s, at + Vector2(13, 2) * s]), shade.darkened(0.12))
		draw_rect(Rect2(at + Vector2(-8, -12) * s, Vector2(15, 9) * s), Color("#c5ab72"))
		draw_line(at + Vector2(-12, -14) * s, at + Vector2(9, -14) * s, Color("#714942"), 4 * s, true)
	elif region in [1, 2, 4]:
		draw_circle(at + Vector2(5, 3) * s, 7 * s, Color(shade.darkened(0.3), 0.4))
		draw_line(at, at - Vector2(0, 9) * s, shade.darkened(0.44), 4 * s, true)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -5) * s, at + Vector2(0, -26) * s,
			at + Vector2(9, -5) * s]), shade)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -15) * s, at + Vector2(0, -26) * s,
			at + Vector2(5, -15) * s]), light.lightened(0.12))
	else:
		draw_circle(at + Vector2(5, 3) * s, 9 * s, Color(shade, 0.36), true, -1, true)
		draw_line(at, at - Vector2(0, 10) * s, shade.darkened(0.38), 4 * s, true)
		draw_circle(at - Vector2(0, 12) * s, 10 * s, shade, true, -1, true)
		draw_circle(at - Vector2(3, 16) * s, 6 * s, light, true, -1, true)


func _rail(from: String, to: String) -> void:
	var a := model.graph.points[from]
	var b := model.graph.points[to]
	var track := RailwayGraph.block(from, to)
	var closure := model.closure(track)
	var busy := model.tracks_in_use.has(track)
	var base := Color("#6a6551") if closure == &"" else Color("#74494a")
	if high_contrast:
		base = Color("#24302f") if closure == &"" else Color("#743b46")
	var metal := Color("#e2e5ce") if high_contrast else Color("#c2bea3")
	if frostpeak != null:
		frostpeak.structure(self, a, b, track, yard_scene)
	if yard_scene == &"storm_crossing" and track == Stormwatch.SPAN:
		stormwatch.structure(self, a, b, closure == &"bridge")
	if model.data.get("setpiece") == &"opening_bridge" and track == Fogbrook.BRIDGE:
		_lifting_rail(a, b, base, metal, closure == &"bridge" and not busy)
	else:
		_rail_bed(a, b, base, metal)
	if busy:
		draw_line(a, b, Color("#f9df9f") if high_contrast else Color("#e8c783"), 3.3 if fogbrook else 2.1, true)
	if yard_scene == &"storm_runaway" and track == model.data.get("siding"):
		stormwatch.brake_zone(self, model)
	elif yard_scene == &"storm_blackout" and track in ["D/H", "F/H", "H/M"]:
		var lamp := a.lerp(b, 0.77) + Vector2(0, 10)
		draw_circle(lamp, 6, DeskStyle.INK, true, -1, true)
		if busy:
			draw_rect(Rect2(lamp - Vector2(2, 2), Vector2(4, 4)), Color("#ffd49a"))
		else:
			draw_circle(lamp, 2.2, Color("#a8e0c2"), false, 1.2, true)
	if closure == &"" and not model.graph.links[to].has(from):
		_chevron(a.lerp(b, 0.57), (b - a).normalized(), Color("#f6e8bdbb"))


func _rail_bed(a: Vector2, b: Vector2, base: Color, metal: Color) -> void:
	var perpendicular := (b - a).normalized().orthogonal()
	draw_line(a + Vector2(0, 3), b + Vector2(0, 3), Color("#34382d88"), 20, true)
	draw_line(a, b, base, 17, true)
	var ties := ceili(a.distance_to(b) / 12.0)
	for i in range(1, ties):
		var cross := a.lerp(b, float(i) / float(ties))
		draw_line(cross - perpendicular * 8, cross + perpendicular * 8, Color("#443e36"), 2.8, true)
	for side in [-1.0, 1.0]:
		draw_line(a + perpendicular * 4.4 * side, b + perpendicular * 4.4 * side, metal, 1.9, true)


func _lifting_rail(a: Vector2, b: Vector2, base: Color, metal: Color, raised: bool) -> void:
	var west := a.lerp(b, 0.36)
	var east := a.lerp(b, 0.72)
	for pier: Vector2 in [west, east]:
		draw_line(pier, pier + Vector2(0, 16), Color("#665553"), 13, true)
		draw_line(pier, pier + Vector2(0, 13), Color("#aa9072"), 6, true)
	if not raised:
		_rail_bed(a, b, base, metal)
		return
	_rail_bed(a, west, base, metal)
	_rail_bed(east, b, base, metal)
	var hazard: Dictionary = model.hazards[Fogbrook.BRIDGE][0]
	var remaining := model.reopening_in(hazard)
	var span: float = hazard["duration"]
	var angle := 0.80 * smoothstep(0.0, 1.0, minf(remaining, span - remaining)) if motion else 0.80
	var leaf := (east - west) * 0.55
	_rail_bed(west, west + leaf.rotated(-angle), Color("#926e4e"), metal)
	_rail_bed(east, east - leaf.rotated(angle), Color("#926e4e"), metal)


func _draw_track_notices() -> void:
	for endpoints: PackedStringArray in visible_tracks:
		var track := RailwayGraph.block(endpoints[0], endpoints[1])
		if not model.hazards.has(track):
			continue
		var a := model.graph.points[endpoints[0]]
		var b := model.graph.points[endpoints[1]]
		var closure := model.closure(track)
		if closure == &"":
			_warn_block(a, b, track)
		else:
			_closed_block(a, b, track, closure)


func _closed_block(a: Vector2, b: Vector2, track: String, kind: StringName) -> void:
	var midpoint := (a + b) * 0.5
	var lifting: bool = kind == &"bridge" and model.data.get("setpiece") == &"opening_bridge"
	for index in range(5):
		var section := a.lerp(b, 0.18 + 0.15 * index)
		if not lifting or index in [0, 4]:
			draw_line(section - Vector2(4, 5), section + Vector2(4, 5), DeskStyle.DANGER, 2, true)
	var remaining := 0.0
	for hazard: Dictionary in model.hazards[track]:
		remaining = maxf(remaining, model.reopening_in(hazard))
	var caption := "%s %s" % [Strap.ui("hazard." + String(kind)).to_upper(),
		Strap.ui("ui.short_seconds") % Strap.number(ceili(remaining))] if remaining > 0.0 else Strap.ui("ui.repair")
	if kind == &"repair" and yard_scene == &"snowplow":
		caption = Strap.ui("ui.snowdrift")
	var rise := 43 if lifting else 14
	if kind == &"repair" and model.data.get("setpiece") == &"ivy":
		rise = 28
	_chip(midpoint - Vector2(0, rise), caption, Color("#5d333c"), Color("#ffded2"), 12)


func _warn_block(a: Vector2, b: Vector2, track: String) -> void:
	for hazard: Dictionary in model.hazards[track]:
		if hazard["type"] != "repair":
			var in_seconds := float(hazard["start"]) - model.time
			var periodic := float(hazard.get("cycle", 0.0))
			if in_seconds < 0 and periodic > 0.0:
				in_seconds = periodic - fposmod(-in_seconds, periodic)
			var planned_outage: bool = yard_scene == &"brassbell_clock" and hazard["type"] == "power"
			if in_seconds >= 0 and in_seconds < (24.0 if planned_outage else 12.0):
				var clock := Strap.ui("ui.short_seconds") % Strap.number(ceili(in_seconds))
				var label := Strap.ui("ui.snow_in").format({"time": clock}) if yard_scene == &"avalanche" and hazard["type"] == "snow" else "! " + clock
				if planned_outage:
					label = Strap.ui("ui.power_in").format({"time": clock})
				elif model.data.get("rain", false) and hazard["type"] == "flood":
					label = Strap.ui("ui.flood_in").format({"time": clock})
				_chip((a + b) / 2 - Vector2(0, 14), label, Color("#735330"), DeskStyle.GOLD, 12)


func _draw_preview(train: RailTrain, preview: Dictionary) -> void:
	var path: PackedStringArray = preview["path"]
	var tint := DeskStyle.GOLD
	match preview["status"]:
		&"clear":
			tint = Color("#f5f1a0") if high_contrast else Color("#cde9a3")
		&"wrong_station", &"conflict":
			tint = DeskStyle.DANGER
	for i in range(path.size() - 1):
		var a := model.graph.points[path[i]]
		var b := model.graph.points[path[i + 1]]
		if i == 0 and train.next != "":
			a = train.position_on(model.graph)
		draw_line(a, b, Color("#152926"), 8, true)
		draw_line(a, b, tint, 4, true)
		_chevron(a.lerp(b, 0.64), (b - a).normalized(), tint.lightened(0.22))


func _draw_stations(routed_stop: String) -> void:
	for node: String in model.graph.stations:
		var at := model.graph.points[node]
		var tint := Color.html(DeskStyle.ACCENTS[region])
		var decor_id: String = equipped.get("3", "")
		if not decor_id.is_empty():
			var decor := RailCatalog.item(decor_id)
			tint = decor.get("color", tint)
		var building := Rect2(at + Vector2(-49, -72), Vector2(98, 74))
		var mark := station_mark(node, routed_stop)
		var unknown := yard_scene == &"brassbell_archive" and node == "M" and not model.archive_revealed
		var station_tint := Color.WHITE if decor_id.is_empty() else Color.WHITE.lerp(tint, 0.20)
		if unknown:
			station_tint *= Color("#b4bbc4")
		if yard_scene == &"storm_blackout" and node == "M" and model.closure("H/M") == &"power":
			station_tint *= Color("#798d94")
		if yard_scene == &"heartline_power" and not heartline.powered.has(node):
			station_tint *= Color("#86949e")
		if mark != DestinationMark.NONE:
			var glow := destination_color(mark)
			var spread := 5.0 if mark == DestinationMark.BOOKED else 11.0
			for layer: float in [1.0, 0.66, 0.33]:
				draw_style_box(DeskStyle.box(Color(glow, 0.11), Color.TRANSPARENT, 18, 0, 0),
					building.grow(spread * layer))
			station_tint = station_tint.lerp(glow, 0.32)
		draw_texture_rect(DEPOTS[region], building, false, station_tint)
		if not decor_id.is_empty():
			DepotTrim.decorate(self, at - Vector2(0, 18), RailCatalog.item(decor_id)["mark"], tint, 0.70)
		elif model.data.get("festival", false) or (model.data.get("setpiece", &"") == &"bellflower" and node == "U"):
			DepotTrim.decorate(self, at - Vector2(0, 18), 2, RailCatalog.color(3, 2), 0.70)
		draw_circle(at, 10, DeskStyle.INK, true, -1, true)
		draw_circle(at, 7, DeskStyle.GOLD, false, 2, true)
		if mark != DestinationMark.NONE:
			_draw_destination_mark(at - Vector2(0, 72), mark)
		var station_size := maxi(13, roundi(12.0 / scale_factor)) if DeskStyle.compact else 13
		var name := Strap.ui("ui.archive_unlisted") if unknown else Strap.station(model.data, node)
		var label_drop := 59 if model.signals.has(node) else 27
		_chip(at + Vector2(0, label_drop), name, DeskStyle.INK, DeskStyle.PALE, station_size)


func _draw_controls() -> void:
	focus_regions.clear()
	for node: String in model.switches:
		var at := model.graph.points[node]
		var to := model.active_exit(node)
		if node in model.turntables:
			_draw_turntable(node, at, to)
			focus_regions.append({"position": at, "node": node, "signal": false, "radius": RailDispatch.TURN_LIP})
			_draw_key(point_keys.get(node, ""), at - Vector2(34, 23))
			continue
		var direction := (model.graph.points[to] - at).normalized()
		var locked := model.is_locked(node)
		var tint := DeskStyle.DANGER if locked else DeskStyle.GOLD
		var size_radius := 16
		draw_circle(at, size_radius + 2, Color("#192f2c"), true, -1, true)
		draw_circle(at, size_radius - 1, tint, false, 2, true)
		if locked:
			draw_rect(Rect2(at - Vector2(5, 1), Vector2(10, 8)), tint)
			draw_arc(at - Vector2(0, 1), 3.4, PI, TAU, 10, tint, 1.6, true)
		else:
			draw_line(at - direction * 7, at + direction * 8, tint, 3, true)
			_chevron(at + direction * 9, direction, tint)
		draw_line(at + direction * (size_radius + 3), at + direction * (size_radius + 15), tint, 3, true)
		focus_regions.append({"position": at, "node": node, "signal": false})
		_draw_key(point_keys.get(node, ""), at - Vector2(24, 17))
	for node: String in model.signals:
		var at := model.graph.points[node] + Vector2(0, 32)
		var open := model.signals[node]
		var light := Color("#cdecaa") if open else Color("#ffad99")
		var skin_id: String = equipped.get("2", "")
		var skin := RailCatalog.item(skin_id)
		draw_circle(at, 15, skin.get("color", DeskStyle.INK), true, -1, true)
		draw_circle(at, 12, DeskStyle.INK, true, -1, true)
		draw_circle(at, 11, light, false, 1.6, true)
		if open:
			_chevron(at + Vector2(2, 0), Vector2.RIGHT, light)
		else:
			draw_line(at + Vector2(-5, 0), at + Vector2(5, 0), light, 3.2, true)
		if model.data.get("setpiece") == &"fogbrook_fault" and node in model.data.get("fault", []):
			var faulted := model.signal_faulted(node)
			var clock := Strap.ui("ui.short_seconds") % Strap.number(ceili(maxf(0.0, model.data["fault_until"] - model.time)))
			var legend := Strap.ui("ui.manual_signal_for").format({"time": clock}) if faulted else Strap.ui("ui.interlock_restored")
			var caption_size := maxi(15, roundi(13.0 / scale_factor)) if DeskStyle.compact else 15
			_chip(at + Vector2(0, 28), legend, DeskStyle.INK, DeskStyle.GOLD if faulted else light, caption_size)
		focus_regions.push_front({"position": at, "node": node, "signal": true})
		_draw_key(signal_keys.get(node, ""), at + Vector2(24, -1))


func _draw_key(label: String, at: Vector2) -> void:
	if not label.is_empty():
		var caption_size := maxi(13, roundi(11.0 / scale_factor)) if DeskStyle.compact else 13
		_chip(at, label, DeskStyle.INK, DeskStyle.PALE, caption_size)


func _draw_turntable(node: String, at: Vector2, to: String) -> void:
	var progress := model.turntable_progress(node)
	var turning := progress < 1.0
	var locked := model.is_locked(node)
	var tint := DeskStyle.BRASS if turning else DeskStyle.DANGER if locked else DeskStyle.GOLD
	var radius := RailDispatch.TURN_LIP - 2.0
	draw_circle(at + Vector2(0, 3), radius + 2, Color("#302923"), true, -1, true)
	draw_circle(at, radius, DeskStyle.INK, true, -1, true)
	draw_circle(at, radius - 1, tint, false, 2.0, true)
	for exit: String in model.graph.links[node]:
		var direction := (model.graph.points[exit] - at).normalized()
		var rim := at + direction * (radius + 3.0)
		var active := exit == to and not turning
		draw_line(rim - direction * 4, rim + direction * 7, tint if active else Color("#999883"),
			4.0 if active else 2.5, true)
		if active:
			_chevron(rim + direction * 9, direction, tint)
	var angle := (model.graph.points[to] - at).angle()
	if turning and motion:
		var start := (model.graph.points[model.turntable_previous[node]] - at).angle()
		angle = lerp_angle(start, angle, smoothstep(0.0, 1.0, progress))
	var rail := Vector2.from_angle(angle)
	var across := rail.orthogonal()
	draw_line(at - rail * 22, at + rail * 22, Color("#846343"), 15, true)
	for tie: int in [-15, -7, 0, 7, 15]:
		var sleeper := at + rail * tie
		draw_line(sleeper - across * 7, sleeper + across * 7, Color("#49372e"), 2.4, true)
	for side: float in [-1.0, 1.0]:
		var edge := at + across * 4.5 * side
		draw_line(edge - rail * 22, edge + rail * 22, DeskStyle.PALE, 2.0, true)
	draw_circle(at, 3.2, tint, true, -1, true)
	if locked:
		var indicator := at - Vector2(0, 27)
		draw_circle(indicator, 9, DeskStyle.INK, true, -1, true)
		if turning:
			draw_arc(indicator, 5, -PI * 0.75, PI * 0.75, 12, tint, 1.8, true)
			_chevron(indicator + Vector2(-4, -3), Vector2.DOWN, tint)
		else:
			draw_rect(Rect2(indicator - Vector2(4, 0), Vector2(8, 5)), tint)
			draw_arc(indicator, 3, PI, TAU, 10, tint, 1.6, true)


func _engine(train: RailTrain) -> void:
	var position := train.position_on(model.graph)
	var reverse := position.x < train.position_behind(model.graph, 3).x
	var tail := train.position_behind(model.graph, RollingStock.WAGON_GAP)
	var reverse_tail := tail.x < train.position_behind(model.graph, RollingStock.WAGON_GAP + 3).x
	var frame := RollingStock.phase(train.rolled_distance, motion)
	if not _stock_covered(tail):
		_stock_part(tail, train.kind, frame, true, reverse_tail, RollingStock.livery(wagon_livery))
	if _stock_covered(position):
		return
	_stock_part(position, train.kind, frame, false, reverse, RollingStock.livery(locomotive_livery))
	if motion and train.next != "" and train.fraction > 0.15 and (train.kind not in ["express", "rescue"] or not whistle_livery.is_empty()):
		var steam: Color = whistle_livery.get("color", Color("#fdf0cf"))
		for i in range(3):
			var hue := fposmod(model.time * 1.35 + i / 3.0, 1.0)
			var exhaust_x := (7.0 - hue * 15.0) * (-1.0 if reverse else 1.0)
			draw_circle(position + Vector2(exhaust_x, -18 - hue * 12), 1.8 + hue * 4,
				Color(steam, (1.0 - hue) * 0.72), true, -1, true)
	if selected == train:
		draw_arc(position - Vector2(0, 9), 22, 0, TAU, 32, DeskStyle.PALE, 1.5, true)
	var wait := train.waiting == &"turntable" or (train.next.is_empty() and train.waiting not in [&"", &"clear"])
	var color: Color = locomotive_livery.get("color", Color.html(CARGO[train.kind]))
	var tag := Strap.number(int(train.service), 2) + " > " + train.destination()
	_chip(position - Vector2(0, 32), ("II " if wait else "") + tag, DeskStyle.INK, color.lightened(0.25), 11)


func _draw_mountain_notices() -> void:
	var caption_size := maxi(15, roundi(13.0 / scale_factor)) if DeskStyle.compact else 15
	match yard_scene:
		&"twin_tunnels", &"viaduct":
			var title := Strap.ui("ui.tunnel_section" if yard_scene == &"twin_tunnels" else "ui.viaduct_section")
			var occupant := model.single_section_occupant()
			var status := Strap.ui("ui.single_section_clear") if occupant == null else Strap.ui(
				"ui.single_section_busy").format({"service": Strap.number(int(occupant.service), 2)})
			_chip(Vector2(474, 48), title + " · " + status, DeskStyle.INK,
				Color("#d6edd0") if occupant == null else DeskStyle.GOLD, caption_size)
		&"mountain_grade":
			var pace := Strap.number(roundi(float(model.data["slow"]["F/I"]) * 100.0))
			var grade := Strap.ui("ui.track_grade").format({"pace": pace})
			var point := model.graph.points["F"].lerp(model.graph.points["I"], 0.5)
			_chip(point + Vector2(0, 30), grade, DeskStyle.INK, DeskStyle.GOLD, caption_size)
		&"icy_points":
			for node: String in model.switch_locks:
				var ticks := maxi(1, ceili(model.ice_remaining(node)))
				var clock := Strap.ui("ui.short_seconds") % Strap.number(ticks)
				var caption := Strap.ui("ui.points_ice_countdown").format({"time": clock})
				_chip(model.graph.points[node] + Vector2(-7, 37), caption, DeskStyle.INK, Color("#d4edf4"), caption_size)
		&"frostpeak_tower":
			var lit := Strap.number(frostpeak.tower_panels(model))
			var caption := Strap.ui("ui.tower_panels_lit").format({"lit": lit, "total": Strap.number(3)})
			_chip(Vector2(474, 48), caption, DeskStyle.INK, DeskStyle.GOLD, caption_size)


func _draw_city_notice() -> void:
	var legend := ""
	var tint := DeskStyle.GOLD
	match yard_scene:
		&"brassbell_arrival":
			legend = Strap.ui("ui.throat_occupied").format({"count": Strap.number(Brassbell.occupied_approaches(model))})
		&"brassbell_priority":
			var train := Brassbell.express(model)
			if train != null:
				var seconds := ceili(maxf(0.0, train.deadline - model.time + (28.0 if model.relaxed else 0.0)))
				var clock := Strap.ui("ui.short_seconds") % Strap.number(seconds)
				legend = Strap.ui("ui.express_priority").format({"service": Strap.number(int(train.service), 2), "time": clock})
				if seconds <= 5:
					tint = DeskStyle.DANGER
		&"brassbell_clock":
			var seconds := ceili(maxf(0.0, float(model.data["mastery_clock"]) - model.time))
			var clock := "%s:%s" % [Strap.number(seconds / 60, 2), Strap.number(seconds % 60, 2)]
			legend = Strap.ui("ui.mastery_clock_left").format({"time": clock})
			if model.time > float(model.data["mastery_clock"]):
				legend = Strap.ui("ui.mastery_clock_expired")
			if seconds <= 20:
				tint = DeskStyle.DANGER
		&"slate_inspection":
			legend = Strap.ui("ui.inspection_manual")
		&"slate_challenge":
			var platform := "ui.window_open" if model.closure("H/M") == &"" else "ui.window_closed"
			var crew := "ui.window_open" if model.closure("E/I") == &"" else "ui.window_closed"
			legend = Strap.ui("ui.slate_windows").format({"platform": Strap.ui(platform), "crew": Strap.ui(crew)})
		&"brassbell_archive":
			legend = Strap.ui("ui.archive_route_open" if model.archive_revealed else "ui.archive_route_pending")
	if not legend.is_empty():
		var caption_size := maxi(15, roundi(13.0 / scale_factor)) if DeskStyle.compact else 15
		_chip(Vector2(457, 49), legend, DeskStyle.INK, tint, caption_size)


func _stock_part(at: Vector2, kind: String, frame: int, wagon: bool, reverse: bool, tint: Color) -> void:
	if reverse:
		draw_set_transform(offset + Vector2(at.x * scale_factor * 2, 0), 0, Vector2(-scale_factor, scale_factor))
	RollingStock.draw_part(self, at, kind, frame, wagon, 1.0, tint)
	if reverse:
		draw_set_transform(offset, 0, Vector2.ONE * scale_factor)


func _draw_arrivals() -> void:
	for index in range(flares.size() - 1, -1, -1):
		var flare := flares[index]
		var age := model.time - flare.z
		if age > 1.6:
			flares.remove_at(index)
		elif motion:
			for petal in range(8):
				var point := Vector2(flare.x, flare.y) + Vector2.from_angle(petal * TAU / 8) * (10.0 + age * 28)
				draw_circle(point, 3.0 - age, Color(DeskStyle.GOLD, 1.0 - age / 1.6), true, -1, true)
			if flare.w > 0.0:
				for index_balloon in range(5):
					var balloon := Vector2(flare.x - 29 + index_balloon * 13 + sin(age * 4 + index_balloon) * 4,
						flare.y - 20 - age * (22 + 4 * index_balloon))
					var fill := RailCatalog.color(3, index_balloon)
					draw_line(balloon, balloon + Vector2(1, 11), DeskStyle.PALE, 1.2)
					draw_circle(balloon, 5.4, fill, true, -1, true)


func _draw_yard_activity() -> void:
	if model.endless:
		return
	if model.data.get("market", false):
		Market.draw(self, ambient_age, motion)
	FeatureMarks.draw(self, model, motion, ambient_age)


func _chevron(at: Vector2, direction: Vector2, tint: Color) -> void:
	var side := direction.orthogonal()
	draw_polyline(PackedVector2Array([at - direction * 6 + side * 4, at,
		at - direction * 6 - side * 4]), tint, 2.4, true)


func _chip(at: Vector2, value: String, background: Color, tint: Color, font_size: int) -> void:
	var font := get_theme_default_font()
	var measured := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var height := font_size + 8
	var half_width := measured * 0.5 + 6
	var center := Vector2(clampf(at.x, half_width + 3, WORLD.x - half_width - 3), at.y)
	draw_style_box(DeskStyle.box(background, Color.TRANSPARENT, 6, 0, 0),
		Rect2(center - Vector2(half_width, height / 2.0), Vector2(half_width * 2, height)))
	_text(center + Vector2(0, font_size * 0.32), value, font_size, tint, 1)


func _text(at: Vector2, value: String, font_size: int, tint: Color, alignment: int) -> void:
	var font := get_theme_default_font()
	var position := at
	if alignment:
		var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		position.x -= width / (2.0 if alignment > 0 else 1.0)
	draw_string(font, position, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
