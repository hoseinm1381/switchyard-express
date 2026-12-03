extends Control

const Icons := preload("res://shell/rail_icons.gd")
const Style := preload("res://shell/mission_style.gd")
const PROFILES := {
	&"win_1": ["medal", Color("#ffcc86"), 2.65, 1.56],
	&"win_2": ["pennant", Color("#aee3c7"), 3.12, 1.67],
	&"win_3": ["trophy", Color("#ffda83"), 3.78, 1.86],
	&"wrong_station": ["route", Color("#f4b195"), 3.24, 1.78],
	&"deadline": ["clock", Color("#f3c78c"), 3.34, 1.61],
	&"collision": ["impact", Color("#ffac89"), 3.55, 1.76],
	&"duck_collision": ["duck", Color("#f5cda2"), 3.55, 1.81],
	&"runaway": ["runaway", Color("#ffb58e"), 3.40, 1.72],
	&"congestion": ["signal", Color("#f3c78c"), 3.14, 1.66],
	&"dead_end": ["dead_end", Color("#e9b4a7"), 3.14, 1.66],
}

var cue: StringName
var accent: Color
var duration: float
var age := 0.0
var animated := true
var rating: int
var shot: Callable
var focus_point := Vector2.ZERO
var framing: float
var special: bool
var card: PanelContainer
var emblem: TextureRect
var medals: Array[TextureRect] = []


func configure(outcome: StringName, stars: int, heading: String, board_shot: Callable,
		motion: bool, story_shot: bool, text_scale: float) -> void:
	name = "ShiftOutcome"
	cue = outcome
	rating = stars
	shot = board_shot
	animated = motion
	special = story_shot
	var profile: Array = PROFILES.get(cue, PROFILES[&"dead_end"])
	accent = profile[1]
	duration = profile[2] if motion else 1.55
	framing = profile[3]
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var enamel := Style.surface(Color("#fff2d7"), accent.darkened(0.24), 18, 15, 10, 5)
	enamel.border_width_bottom = 4
	card.add_theme_stylebox_override("panel", enamel)
	add_child(card)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	card.add_child(content)
	emblem = Icons.stamp(profile[0], 46 if DeskStyle.compact else 66)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(emblem)
	var title := DeskStyle.label(heading, roundi((19 if DeskStyle.compact else 26) * text_scale), Style.INK, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(title)
	if rating > 0:
		var awards := HBoxContainer.new()
		awards.mouse_filter = Control.MOUSE_FILTER_IGNORE
		awards.alignment = BoxContainer.ALIGNMENT_CENTER
		awards.add_theme_constant_override("separation", 5)
		awards.accessibility_name = Strap.ui("ui.d_of_3_stars") % [Strap.number(rating), Strap.number(3)]
		content.add_child(awards)
		for index in 3:
			var medal := Icons.stamp("medal", 24 if DeskStyle.compact else 34)
			medal.modulate = Color("#b2a597") if index >= rating else Color.WHITE
			awards.add_child(medal)
			medals.append(medal)
	resized.connect(_place_card)
	_place_card()
	_process(0.0)


func _place_card() -> void:
	var width := minf(size.x - 16.0, clampf(size.x * 0.34, 175.0, 370.0))
	card.size = Vector2(maxf(0.0, width), 0.0)
	card.position.x = clampf(size.x * (0.72 if special else 0.76) - width * 0.5, 8.0, maxf(8.0, size.x - width - 8.0))


func _process(delta: float) -> void:
	age += delta
	var push := smoothstep(0.0, 1.32, age) if animated else 0.0
	focus_point = shot.call(push, framing, cue, age if animated else -1.0)
	if card.size.y > card.get_combined_minimum_size().y + 0.5:
		_place_card()
	var reveal := smoothstep(0.24 if not special else 0.62, 0.82 if not special else 1.27, age) if animated else 1.0
	card.modulate.a = reveal
	card.position.y = clampf((size.y - card.size.y) * (0.69 if special else 0.54), 0.0, maxf(0.0, size.y - card.size.y)) + (1.0 - reveal) * 19.0
	if animated:
		for index in rating:
			var landed := age - (0.78 + 0.25 * index)
			var medal := medals[index]
			medal.modulate.a = smoothstep(-0.06, 0.12, landed)
			medal.pivot_offset = medal.size * 0.5
			medal.scale = Vector2.ONE * (1.0 + 0.28 * sin(clampf(landed * 4.0, 0.0, 1.0) * PI))
	queue_redraw()


func _draw() -> void:
	if card == null:
		return
	var entry := smoothstep(0.0, 0.42, age) if animated else 1.0
	var band := minf(29.0, size.y * 0.115) * entry
	var bounds := Rect2(Vector2.ZERO, size)
	var edge := Color("#142e2e" if rating > 0 else "#352034")
	draw_rect(bounds, Color(edge, (0.07 if rating > 0 else 0.24) * entry))
	for index in 12:
		draw_rect(bounds.grow(-index * 2.2), Color(edge, 0.068 * entry), false, 3.5, true)
	draw_rect(Rect2(0, 0, size.x, band), Color("#131e25"))
	draw_rect(Rect2(0, size.y - band, size.x, band), Color("#131e25"))
	for y in [band - 1.0, size.y - band]:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(accent, 0.60 * entry), 1.0, true)
	if not focus_point.is_finite() or not animated:
		return
	match cue:
		&"win_1":
			_steam(9, 0.12)
			_sparks(11, 0.36, 0.0, 49.0, false)
		&"win_2":
			_bunting()
			_sparks(23, 0.33, 0.0, 85.0, false)
		&"win_3":
			_sparks(28, 0.28, -0.7, 122.0, false)
			_sparks(30, 0.80, 2.4, 103.0, false)
			_sparks(36, 1.31, 1.1, 134.0, false)
			_firework(0.64, Vector2(-110, -94), Color("#ffd987"))
			_firework(1.07, Vector2(108, -125), Color("#ffcdbb"))
			_firework(1.46, Vector2(6, -168), Color("#abedd4"))
		&"collision":
			_ring(0.65, 2.0)
			_sparks(26, 0.06, 1.3, 106.0, true)
			_steam(16, 0.12)
		&"duck_collision":
			_sparks(14, 0.11, 0.4, 78.0, false, true)
			_ring(0.80, 0.0)
		&"runaway":
			_sparks(24, 0.19, 0.9, 130.0, true)
			_steam(21, 0.07)
		&"deadline":
			_ring(0.66, 12.0)
			_ring(1.36, 12.0)
		&"wrong_station":
			_diverging_route()
			_sparks(9, 0.37, 1.25, 38.0, false)
		&"congestion", &"dead_end":
			_ring(0.48, 4.0)
			_steam(8, 0.32)


func _firework(start: float, offset: Vector2, tint: Color) -> void:
	var seconds := age - start
	if seconds < 0.0 or seconds > 1.28:
		return
	var extent := minf(size.y / 420.0, 1.0)
	var at := focus_point + offset * extent
	var reach := smoothstep(0.0, 1.20, seconds) * 52.0 * extent
	var paint := Color(tint, (1.0 - seconds / 1.28) * 0.92)
	for index in 17:
		var ray := Vector2.from_angle(index * TAU / 17 + start)
		var drift := Vector2.DOWN * seconds * seconds * 11.0
		var spark := at + ray * reach * (1.0 if index % 2 == 0 else 0.74) + drift
		draw_line(spark, spark - ray * 6.0, paint, 2.7, true)
		draw_circle(spark, 2.2, paint, true, -1.0, true)


func _bunting() -> void:
	var visible_count := clampi(floori((age - 0.30) * 28.0), 0, 16)
	var colors := [Color("#f3a998"), Color("#b8dcae"), Color("#ffdb8a"), Color("#a6d7ea")]
	var span := minf(size.x * 0.48, 465.0)
	for index in visible_count:
		var fraction := float(index) / 16.0
		var flutter := sin(age * 9.0 + index * 1.72)
		var at := focus_point + Vector2((fraction - 0.50) * span,
			-minf(size.y * 0.30, 115.0) + sin(fraction * PI) * 19.0)
		var adjacent := at + Vector2(span / 16.0, cos(fraction * PI) * 4.0)
		draw_line(at, adjacent, Color("#4c3a33"), 2.0, true)
		draw_colored_polygon(PackedVector2Array([at, adjacent, (at + adjacent) * 0.5 + Vector2(flutter * 3.4, 14.0)]),
			colors[index % colors.size()])


func _diverging_route() -> void:
	var reveal := smoothstep(0.12, 0.87, age)
	var points := PackedVector2Array([focus_point + Vector2(-96, 36), focus_point + Vector2(-47, 16), focus_point])
	for index in range(1, points.size()):
		var start := points[index - 1]
		var end := start.lerp(points[index], reveal)
		draw_dashed_line(start, end, Color("#643d44"), 6.0, 5.0, true, true)
		draw_dashed_line(start, end, accent, 3.0, 5.0, true, true)
	var cross := Color(accent, reveal)
	draw_line(focus_point - Vector2(10, 10), focus_point + Vector2(10, 10), cross, 4.0, true)
	draw_line(focus_point - Vector2(10, -10), focus_point + Vector2(10, -10), cross, 4.0, true)


func _ring(seconds: float, ticks: float) -> void:
	var phase := fposmod(age, seconds) / seconds
	var radius := 16.0 + phase * 44.0
	draw_arc(focus_point, radius, -PI * 0.8, PI * 1.19, 48, Color(accent, 0.8 * (1.0 - phase)), 2.5, true)
	for index in int(ticks):
		var arm := Vector2.from_angle(index * TAU / ticks)
		draw_line(focus_point + arm * radius, focus_point + arm * (radius + 7.0),
			Color(accent, 0.7 * (1.0 - phase)), 2.0, true)


func _sparks(count: int, start: float, rotation: float, reach: float, hot: bool, feather := false) -> void:
	for index in count:
		var seconds := age - start - fposmod(index * 0.042, 0.37)
		if seconds < 0.0 or seconds > 1.62:
			continue
		var heading := Vector2.from_angle(rotation + index * 2.39996)
		var velocity := heading * (reach * (0.44 + index % 7 * 0.082))
		var at := focus_point + velocity * seconds + Vector2(0, (seconds * seconds) * 55.0 - seconds * 65.0)
		var hue := accent.lerp(Color("#fff2cf") if index % 3 == 0 else Color("#de8a7d"), 0.32)
		hue.a = smoothstep(1.62, 0.72, seconds)
		if hot:
			draw_line(at, at - velocity.normalized() * 10.0, hue, 2.7, true)
		elif feather:
			draw_set_transform(at, rotation + seconds * 2.8 + index, Vector2(2.5, 6.0))
			draw_circle(Vector2.ZERO, 1.0, hue, true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
		else:
			var scale_factor := 2.7 + index % 4
			var corner := Vector2.from_angle(seconds * 2.7 + index) * scale_factor
			draw_colored_polygon(PackedVector2Array([at - corner, at + corner.orthogonal() * 0.6,
				at + corner, at - corner.orthogonal() * 0.6]), hue)


func _steam(count: int, start: float) -> void:
	for index in count:
		var seconds := age - start - index * 0.065
		if seconds < 0.0 or seconds > 1.42:
			continue
		var drift := (index % 7 - 3) * 15.0
		var at := focus_point + Vector2(drift * seconds, -seconds * (38.0 + index % 4 * 12.0))
		draw_circle(at, 7.0 + seconds * 17.0, Color("#e9d6cd", (1.0 - seconds / 1.42) * 0.39), true, -1.0, true)
