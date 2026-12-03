class_name DispatchBoard
extends Control

signal point_pressed(node: String)
signal signal_pressed(node: String)
signal train_selected(train: RailTrain)

enum DestinationMark { NONE, BOOKED, CORRECT, WRONG }

const DuckActivity := preload("res://shell/duck_activity.gd")
const Fogbrook := preload("res://shell/fogbrook_moments.gd")
const Frostpeak := preload("res://shell/frostpeak_moments.gd")
const Stormwatch := preload("res://shell/stormwatch_moments.gd")
const Heartline := preload("res://shell/heartline_moments.gd")
const OpeningMoments := preload("res://shell/whistlewood_moments.gd")

var model: RailDispatch
var selected: RailTrain
var point_keys: Dictionary[String, String] = {}
var signal_keys: Dictionary[String, String] = {}
var equipped: Dictionary = {}
var high_contrast := false
var motion := true
var fogbrook: Fogbrook
var frostpeak: Frostpeak
var stormwatch: Stormwatch
var heartline: Heartline
var yard_scene: StringName
var flares: Array[Vector4] = []
var opening_moments := OpeningMoments.new()
var region := 0
var duck_activity: DuckActivity
var ambient_age := 0.0
var preparation_age := 0.0
var planning := true
var ambient_paused := false
var living_scenery := false


static func use_diorama() -> bool:
	return "--legacy-2d" not in OS.get_cmdline_user_args()


func configure(dispatch: RailDispatch, appearance: Dictionary, contrast: bool, animate: bool) -> void:
	model = dispatch
	equipped = appearance
	high_contrast = contrast
	motion = animate
	region = int(model.data["region"])
	yard_scene = model.data.get("setpiece", &"")
	if yard_scene == &"ducks":
		duck_activity = DuckActivity.new(model)
	living_scenery = duck_activity != null or yard_scene == &"bellflower" or model.data.get("market", false) or model.data.has("shift_feature")
	fogbrook = Fogbrook.new() if region == 1 else null
	frostpeak = Frostpeak.new() if region == 2 else null
	stormwatch = Stormwatch.new(model.data) if region == 4 else null
	heartline = Heartline.new() if region == 5 and String(yard_scene).begins_with("heartline_") else null
	model.train_arrived.connect(_add_flare)
	if frostpeak != null:
		model.track_repaired.connect(_snow_cleared)
		model.switch_thawed.connect(_ice_thawed)
		model.avalanche_warning.connect(_snow_alert)
	resized.connect(queue_redraw)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(motion and living_scenery)
	queue_redraw()


func play_opening_moment(cue: StringName, station: String) -> void:
	opening_moments.play(cue, model.graph.points[station])
	set_process(true)
	queue_redraw()


func play_closing_moment() -> float:
	if heartline != null:
		var seconds := heartline.begin_closing(yard_scene)
		if seconds > 0.0:
			flares.clear()
			set_process(true)
			queue_redraw()
			return seconds
	if stormwatch != null:
		var seconds := stormwatch.begin_closing(yard_scene)
		if seconds > 0.0:
			flares.clear()
			set_process(true)
			queue_redraw()
			return seconds
	var cue: StringName = model.data.get("setpiece", &"")
	var duration: float = OpeningMoments.FINISH_SECONDS.get(cue, 0.0)
	if duration > 0.0:
		flares.clear()
		play_opening_moment(cue, "M" if cue == &"sleepy" else "U")
	return duration


func outcome_frame(_push: float, _framing: float, _cue: StringName, _age: float, _point: Vector2, _special: bool) -> Vector2:
	return size * Vector2(0.37, 0.48)


func _process(delta: float) -> void:
	if motion and not ambient_paused:
		ambient_age += delta
		if planning and is_zero_approx(model.time):
			preparation_age = ambient_age
	var active := opening_moments.advance(delta)
	if stormwatch != null and stormwatch.advance(delta):
		active = true
	if heartline != null and heartline.advance(delta):
		active = true
	set_process(active or (motion and living_scenery))
	queue_redraw()


func flock_preparing() -> bool:
	return planning and is_zero_approx(model.time)


func bank_wander(track_closed: bool) -> Vector2:
	if track_closed:
		return Vector2(1.0 - smoothstep(0.0, DuckActivity.PREP_BLEND_SECONDS, model.time), 0.0)
	return duck_activity.bank_profile(model.time)


func station_mark(node: String, routed_stop: String) -> DestinationMark:
	if selected == null or selected.destination().is_empty():
		return DestinationMark.NONE
	if node == selected.destination():
		return DestinationMark.CORRECT if node == routed_stop else DestinationMark.BOOKED
	if node == routed_stop:
		return DestinationMark.WRONG
	return DestinationMark.NONE


static func destination_color(mark: DestinationMark) -> Color:
	return Color("#ff887f") if mark == DestinationMark.WRONG else Color("#9dffc0")


static func destination_plate(mark: DestinationMark) -> Color:
	return Color("#592b2e") if mark == DestinationMark.WRONG else Color("#174b34")


func _draw_destination_mark(at: Vector2, mark: DestinationMark) -> void:
	var tint := destination_color(mark)
	if mark != DestinationMark.BOOKED:
		for radius: float in [21.0, 18.0, 15.0, 12.5]:
			draw_circle(at, radius, Color(tint, 0.13), true, -1.0, true)
	draw_circle(at + Vector2(0, 1.8), 10.5, Color("#152822"), true, -1.0, true)
	draw_circle(at, 9.5, destination_plate(mark), true, -1.0, true)
	draw_circle(at, 8.8, tint, false, 1.6, true)
	match mark:
		DestinationMark.BOOKED:
			draw_circle(at, 3.0, tint, false, 1.6, true)
		DestinationMark.CORRECT:
			draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-1, 3),
				at + Vector2(4, -3)]), tint, 2.0, true)
		DestinationMark.WRONG:
			draw_line(at + Vector2(-3, -3), at + Vector2(3, 3), tint, 2.0, true)
			draw_line(at + Vector2(-3, 3), at + Vector2(3, -3), tint, 2.0, true)


func _stock_covered(position: Vector2) -> bool:
	return frostpeak != null and frostpeak.covers_stock(position, model)


func _snow_cleared(track: String) -> void:
	frostpeak.cleared_at[track] = model.time


func _ice_thawed(node: String) -> void:
	frostpeak.thawed_at[node] = model.time


func _snow_alert() -> void:
	frostpeak.warning_since = model.time


func _add_flare(train: RailTrain, station: String, final_call: bool) -> void:
	var at := model.graph.points[station]
	if stormwatch != null:
		stormwatch.arrived(yard_scene, train, station, final_call)
	if heartline != null:
		heartline.arrived(yard_scene, train, station, final_call)
	if yard_scene == &"frostpeak_tower" and station == "U":
		frostpeak.tower_deliveries += 1
	var balloons: bool = model.data.get("festival", false) and train.kind == "festival" and final_call
	flares.append(Vector4(at.x, at.y, model.time, float(balloons)))
	if final_call and train.cargo == "sealed_postbag":
		play_opening_moment(&"postbag", station)
	elif final_call and model.data.get("setpiece", &"") == &"bakery" and train.kind == "bakery" and station == "U":
		play_opening_moment(&"bakery", station)
