extends Control

const Icons := preload("res://shell/rail_icons.gd")
const PAPER := Color("#fff1d5")
const INK := Color("#33241f")
const PAPER_EDGE := Color("#b98859")
const NIGHT := Color("#211b25")
const METAL := Color("#b48258")

var cast: Dictionary[String, TextureRect] = {}
var portrait: TextureRect
var speaker: Label
var line_label: Label
var scroller: ScrollContainer
var advance: Button
var skip: Button
var card: PanelContainer

var _speaker_frames: Dictionary[String, PanelContainer] = {}
var _participants: Array[String] = []
var _settings: Dictionary
var _title: String
var _position_label: Label
var _tail: SpeechTail
var _portraits: HBoxContainer
var _progress := ProgressBar.new()
var _motion: Tween
var _blocking := false
var manual_advance := false


func configure(title: String, characters: Array[String], settings: Dictionary, blocking: bool,
		next: Callable, dismiss: Callable, skip_caption: String, always_text := false) -> void:
	_title = title
	_participants = characters
	_settings = settings
	_blocking = blocking
	manual_advance = always_text
	advance = DeskStyle.button(Strap.ui("ui.next"), next, true)
	skip = DeskStyle.button(skip_caption, dismiss)


static func participants(lines: Array) -> Array[String]:
	var characters: Array[String] = []
	for entry: Dictionary in lines:
		var character: String = entry["speaker"]
		if character not in characters:
			characters.append(character)
	return characters


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP if _blocking else Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	card = PanelContainer.new()
	card.name = "ConversationCard"
	card.add_theme_stylebox_override("panel", DeskStyle.fitting(NIGHT, METAL, 17, 12, 12))
	center.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 0)
	card.add_child(content)

	var banner := HBoxContainer.new()
	banner.add_child(Icons.stamp("signal", 22))
	var title := DeskStyle.label(_title, _points(16), DeskStyle.GOLD, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = _title
	banner.add_child(title)
	DeskStyle.fit_line(title, _points(16), _points(12))
	_position_label = DeskStyle.label("", _points(14), Color("#efceaf"))
	_position_label.text_direction = Control.TEXT_DIRECTION_LTR
	banner.add_child(_position_label)
	content.add_child(banner)
	var lamps := preload("res://shell/railway_rule.gd").new()
	lamps.tint = METAL
	content.add_child(lamps)

	var bubble := PanelContainer.new()
	bubble.name = "SpeechBubble"
	bubble.add_theme_stylebox_override("panel", DeskStyle.box(PAPER, PAPER_EDGE, 14, 14, 6))
	content.add_child(bubble)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 0)
	bubble.add_child(copy)
	speaker = DeskStyle.label("", _points(17), INK, true)
	copy.add_child(speaker)
	scroller = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.focus_mode = Control.FOCUS_ALL
	scroller.follow_focus = true
	scroller.accessibility_name = _title
	copy.add_child(scroller)
	line_label = DeskStyle.wrapped("", _points(20), INK)
	line_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_label.add_theme_constant_override("line_spacing", 2)
	scroller.add_child(line_label)
	line_label.minimum_size_changed.connect(_fit_subtitles.call_deferred)

	_tail = SpeechTail.new()
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.custom_minimum_size.y = 14
	content.add_child(_tail)
	_portraits = PortraitPlatform.new()
	_portraits.custom_minimum_size.y = 56
	_portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	_portraits.add_theme_constant_override("separation", 8)
	content.add_child(_portraits)
	for character in _participants:
		_add_character(character)
	_portraits.sort_children.connect(_tail.queue_redraw)
	_portraits.resized.connect(_portraits.queue_redraw)
	_tail.resized.connect(_tail.queue_redraw)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	content.add_child(bottom)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.custom_minimum_size.y = 4
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background", DeskStyle.box(Color("#624953"), Color.TRANSPARENT, 2, 0, 0))
	_progress.add_theme_stylebox_override("fill", DeskStyle.box(DeskStyle.BRASS, Color.TRANSPARENT, 2, 0, 0))
	bottom.add_child(_progress)
	bottom.add_child(skip)
	bottom.add_child(advance)
	if _blocking:
		advance.focus_neighbor_right = advance.get_path_to(skip)
		advance.focus_neighbor_left = advance.get_path_to(skip)
		skip.focus_neighbor_right = skip.get_path_to(advance)
		skip.focus_neighbor_left = skip.get_path_to(advance)
	resized.connect(refresh_layout)
	refresh_layout()


func _add_character(character: String) -> void:
	var frame := PanelContainer.new()
	frame.clip_contents = true
	_portraits.add_child(frame)
	var face := ValleyStory.portrait_view(48)
	face.texture = ValleyStory.portrait(character)
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	face.tooltip_text = ValleyStory.speaker_name(character)
	face.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.add_child(face)
	_speaker_frames[character] = frame
	cast[character] = face


func refresh_layout() -> void:
	var narrow := DeskStyle.compact or size.x < 740.0
	card.custom_minimum_size.x = clampf(size.x - 42.0, 310.0, 592.0 if narrow else 678.0)
	_fit_subtitles.call_deferred()
	for face: TextureRect in cast.values():
		var extent := minf(62.0 if narrow else 92.0,
			(card.custom_minimum_size.x - 82.0) / maxi(_participants.size(), 1))
		face.custom_minimum_size = Vector2.ONE * maxf(34.0, extent)
	line_label.add_theme_font_size_override("font_size", _points(19 if narrow else 20))
	skip.custom_minimum_size.y = 42
	advance.custom_minimum_size.y = 42
	queue_redraw()


func show_line(entry: Dictionary, step: int, total: int, final_caption := "") -> void:
	var character: String = entry["speaker"]
	speaker.text = ValleyStory.speaker_name(character)
	speaker.add_theme_color_override("font_color", Color(ValleyStory.COLORS[character]).darkened(0.66))
	var subtitles := manual_advance or bool(_settings["subtitles"])
	line_label.text = ValleyStory.subtitle(entry) if subtitles else ""
	scroller.visible = subtitles
	scroller.set_deferred("scroll_vertical", 0)
	_position_label.text = "%s / %s" % [Strap.number(step), Strap.number(total)]
	_progress.max_value = total
	_progress.value = step
	advance.text = final_caption if step == total and not final_caption.is_empty() else Strap.ui("ui.next")
	portrait = cast[character]
	_tail.target = portrait
	_tail.queue_redraw()
	for other in cast:
		var selected := other == character
		var tint := Color(ValleyStory.COLORS[other])
		_speaker_frames[other].add_theme_stylebox_override("panel", DeskStyle.fitting(
			Color("#352932"), tint if selected else Color("#67545d"), 9, 3, 3))
		cast[other].modulate = Color.WHITE if selected else Color("#a49b9b")
	var opening := not visible
	show()
	_fit_subtitles.call_deferred()
	if _blocking and opening:
		advance.grab_focus()
	if _settings["motion"]:
		if _motion != null:
			_motion.kill()
		card.modulate.a = 0.53 if opening else 0.80
		_motion = create_tween()
		_motion.tween_property(card, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	else:
		card.modulate.a = 1.0


func _fit_subtitles() -> void:
	if not is_visible_in_tree() or not scroller.visible:
		return
	var maximum := clampf(size.y * 0.29, 100.0, 190.0)
	scroller.custom_minimum_size.y = clampf(line_label.get_combined_minimum_size().y + 3.0, 42.0, maximum)


func _points(value: int) -> int:
	return roundi(value * float(_settings["text_scale"]))


func _draw() -> void:
	if _blocking:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#18132278"))


class PortraitPlatform extends HBoxContainer:
	func _draw() -> void:
		var y := size.y * 0.63
		var length := size.x - 36.0
		draw_line(Vector2(18, y - 3), Vector2(length + 18.0, y - 3), Color(METAL, 0.36), 1.0, true)
		draw_line(Vector2(18, y + 3), Vector2(length + 18.0, y + 3), Color(METAL, 0.36), 1.0, true)
		for x in [18.0, length + 18.0]:
			draw_circle(Vector2(x, y), 6.0, NIGHT, true, -1.0, true)
			draw_arc(Vector2(x, y), 5.0, 0, TAU, 18, METAL, 1.0, true)
			draw_circle(Vector2(x, y), 2.0, METAL, true, -1.0, true)


class SpeechTail extends Control:
	var target: TextureRect

	func _draw() -> void:
		if not is_instance_valid(target):
			return
		var x := clampf(target.get_global_rect().get_center().x - get_global_rect().position.x, 22.0, size.x - 22.0)
		var points := PackedVector2Array([Vector2(x - 15, -1), Vector2(x, size.y - 2), Vector2(x + 15, -1)])
		draw_colored_polygon(points, PAPER)
		draw_polyline(points, PAPER_EDGE, 1, true)
