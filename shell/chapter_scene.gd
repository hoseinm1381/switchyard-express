class_name ChapterScene
extends PanelContainer

signal dismissed

const Conversation := preload("res://shell/conversation.gd")

const ARRIVAL_SECONDS := 4.6
const CELEBRATION_SECONDS := 3.0
const CLUE_SECONDS := 1.45
const CLUE_REVEAL_LINES := [1, 1, 0, 1, 1]
const SIGNAL_BEATS := [0.22, 0.73]

var _lines: Array
var _sound: YardAudio
var _settings: Dictionary
var _return_label: String
var chapter: int
var _lead_in: float
var _stage: Control
var _cast: Dictionary[String, TextureRect] = {}
var _conversation: Conversation
var _lead_skip: Button
var _speaker: Label
var _subtitle: Label
var _advance: Button
var _clue: Label
var _age := 0.0
var _line := -1
var _line_remaining := 0.0
var _motion := true
var _closed := false
var _signal_beat := 0


func configure(chapter_index: int, lines: Array, sound: YardAudio, settings: Dictionary, return_label: String) -> void:
	chapter = chapter_index
	_lines = lines
	_sound = sound
	_settings = settings
	_return_label = return_label
	_motion = settings["motion"]
	_lead_in = ARRIVAL_SECONDS if chapter == Operations.FINAL_CHAPTER else CLUE_SECONDS


static func clue_title(index: int) -> String:
	return Strap.ui("chapter.%d.clue_title" % (index + 1))


static func clue_note(index: int) -> String:
	return Strap.ui("chapter.%d.clue_note" % (index + 1))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_stylebox_override("panel", DeskStyle.box(Color("#211b25"), Color.TRANSPARENT, 0, 22, 16))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8 if DeskStyle.compact else 12)
	add_child(content)
	var reunion_scene := chapter == Operations.FINAL_CHAPTER
	var title := Strap.ui("ui.finale_location") if reunion_scene else clue_title(chapter)
	var masthead := HBoxContainer.new()
	masthead.add_child(DeskStyle.mark(34 if DeskStyle.compact else 44))
	var preferred := roundi((28 if DeskStyle.compact else 38) * float(_settings["text_scale"]))
	var heading := DeskStyle.label(title, preferred, DeskStyle.PALE, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	masthead.add_child(heading)
	DeskStyle.fit_line(heading, preferred, roundi(preferred * 0.75))
	_lead_skip = DeskStyle.button(Strap.ui("ui.skip_scene"), _dismiss)
	masthead.add_child(_lead_skip)
	content.add_child(masthead)
	content.add_child(preload("res://shell/railway_rule.gd").new())
	if reunion_scene:
		_stage = ArrivalStage.new()
	else:
		var illustration := ClueStage.new()
		illustration.configure(chapter)
		_stage = illustration
	_stage.custom_minimum_size.y = 142 if DeskStyle.compact else 220
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if reunion_scene else CanvasItem.TEXTURE_FILTER_LINEAR
	var picture := PanelContainer.new()
	picture.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#32262d"), Color("#a78358"), 7, 5, 5))
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.add_child(_stage)
	content.add_child(picture)
	_stage.resized.connect(_stage.queue_redraw)
	_stage.motion = _motion
	_stage.age = 0.0 if _motion else _lead_in
	if not reunion_scene:
		_clue = DeskStyle.wrapped("", 16 if DeskStyle.compact else 18, DeskStyle.BRASS)
		_clue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_clue.hide()
		content.add_child(_clue)
	var layer := CanvasLayer.new()
	add_child(layer)
	visibility_changed.connect(func() -> void: layer.visible = is_visible_in_tree())
	_conversation = Conversation.new()
	_conversation.theme = DeskStyle.create_theme(_settings["text_scale"])
	var characters: Array[String] = []
	if reunion_scene:
		characters.assign(ValleyStory.ORDER)
	else:
		characters = Conversation.participants(_lines)
	_conversation.configure(title, characters, _settings, true, _next_line, _dismiss, Strap.ui("ui.skip_scene"))
	_conversation.hide()
	layer.add_child(_conversation)
	_cast = _conversation.cast
	_speaker = _conversation.speaker
	_subtitle = _conversation.line_label
	_advance = _conversation.advance
	_advance.disabled = _motion
	_lead_skip.grab_focus()
	if not _motion:
		_begin_dialogue()


func _process(delta: float) -> void:
	_age += delta
	var animation_end := _lead_in + (CELEBRATION_SECONDS if chapter == Operations.FINAL_CHAPTER else 0.0)
	if _motion and _stage.age < animation_end:
		_stage.age = minf(_age, animation_end)
		_stage.queue_redraw()
	if _line < 0 and _motion and chapter == 0 and _signal_beat == 0 and _age >= SIGNAL_BEATS[0]:
		_signal_beat = 1
		_sound.effect("distant_whistle")
	if _line < 0 and _motion and chapter == 2 and _signal_beat < SIGNAL_BEATS.size() and _age >= SIGNAL_BEATS[_signal_beat]:
		_signal_beat += 1
		_sound.effect("bell")
	if _line < 0 and _age >= _lead_in:
		_begin_dialogue()
		return
	if _line_remaining > 0.0:
		_line_remaining -= delta
		if _line_remaining <= 0.0 and _line + 1 < _lines.size():
			_next_line()


func _begin_dialogue() -> void:
	if chapter == Operations.FINAL_CHAPTER:
		_sound.effect("arrival")
	_lead_skip.hide()
	_advance.disabled = false
	_next_line()


func _next_line() -> void:
	_line += 1
	if _line >= _lines.size():
		_dismiss()
		return
	var entry: Dictionary = _lines[_line]
	if _clue != null and _line == CLUE_REVEAL_LINES[chapter]:
		_clue.text = clue_note(chapter)
		_clue.show()
	_conversation.show_line(entry, _line + 1, _lines.size(), _return_label)
	var spoken := _sound.say(ValleyStory.voice(entry, _settings["voice_lang"]))
	_line_remaining = maxf(spoken + 0.26, maxf(2.6, _subtitle.text.length() / 21.0))


func _dismiss() -> void:
	if _closed:
		return
	_closed = true
	set_process(false)
	_conversation.hide()
	_sound.hush()
	dismissed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_dismiss()


class ClueStage extends Control:
	const MARKS := {0: Vector2(0.6281, 0.4270), 2: Vector2(0.6505, 0.5194), 4: Vector2(0.8312, 0.2918)}
	var age := 0.0
	var motion := true
	var chapter: int
	var art: Texture2D

	func configure(chapter_index: int) -> void:
		chapter = chapter_index
		art = load("res://art/chapter_%02d.jpg" % (chapter + 1)) as Texture2D

	func _draw() -> void:
		draw_style_box(DeskStyle.box(Color("#241e29"), DeskStyle.EDGE, 12, 0, 0), Rect2(Vector2.ZERO, size))
		if art == null:
			return
		var image_size := art.get_size()
		var fitted := minf(size.x / image_size.x, size.y / image_size.y)
		var extent := image_size * fitted
		var revealed := smoothstep(0.0, 0.55, age) if motion else 1.0
		var origin := (size - extent) * 0.5 + Vector2((1.0 - revealed) * 12.0, 0)
		draw_texture_rect(art, Rect2(origin, extent), false, Color(1.0, 1.0, 1.0, lerpf(0.67, 1.0, revealed)))
		if MARKS.has(chapter):
			var center := origin + extent * (MARKS[chapter] as Vector2)
			var brightness := 0.0
			for beat: float in SIGNAL_BEATS:
				brightness = maxf(brightness, 1.0 - absf(age - (beat + 0.07)) / 0.17)
			if chapter == 4 or not motion:
				brightness = 0.25
			if brightness > 0.0:
				var radius := maxf(5.0, 12.0 * fitted)
				draw_circle(center, radius, Color(DeskStyle.GOLD, brightness * 0.3), true, -1, true)
				draw_circle(center, radius * 0.4, Color(DeskStyle.GOLD, brightness * 0.8), true, -1, true)


class ArrivalStage extends Control:
	var age := 0.0
	var motion := true
	var _backdrop := load("res://art/reunion_platform.jpg") as Texture2D

	func _draw() -> void:
		var image_size := _backdrop.get_size()
		var zoom := maxf(size.x / image_size.x, size.y / image_size.y)
		if zoom <= 0.0:
			return
		var crop := size / zoom
		var source := Rect2((image_size - crop) * Vector2(0.5, 0.64), crop)
		draw_texture_rect_region(_backdrop, Rect2(Vector2.ZERO, size), source)
		var platform := roundf(size.y * 0.88)
		_draw_track(platform)
		var pixel_scale := clampf(size.y / 104.0, 1.8, 3.7)
		var home := size.x * 0.72
		var entry := -36.0 * pixel_scale
		var progress := ease(clampf(age / ARRIVAL_SECONDS, 0.0, 1.0), 0.44)
		var traveled := (home - entry) * progress
		var location := Vector2(entry + traveled, platform)
		var frame := RollingStock.phase(traveled / pixel_scale, motion)
		RollingStock.draw_part(self, location - Vector2(RollingStock.WAGON_GAP * pixel_scale, 0), "festival", frame, true, pixel_scale)
		RollingStock.draw_part(self, location, "festival", frame, false, pixel_scale)
		_draw_welcome(location, pixel_scale)


	func _draw_track(at: float) -> void:
		draw_rect(Rect2(0.0, at - 1.0, size.x, size.y - at + 1.0), Color("#343832e8"))
		draw_rect(Rect2(0.0, at + 8.0, size.x, 11.0), Color("#534d3b"))
		for i in range(0, ceili(size.x / 36.0)):
			var x := 8.0 + i * 36.0
			draw_line(Vector2(x + 6, at + 1), Vector2(x, at + 15), Color("#74644d"), 5)
		draw_line(Vector2(0.0, at + 2.0), Vector2(size.x, at + 2.0), Color("#bda47a"), 3)
		draw_line(Vector2(0.0, at + 12.0), Vector2(size.x, at + 12.0), Color("#8a775e"), 2)


	func _draw_welcome(location: Vector2, pixel_scale: float) -> void:
		if not motion:
			return
		var age_since_arrival := age - ARRIVAL_SECONDS
		if age_since_arrival < 0.0:
			for i in range(4):
				var drift := fposmod(age * 1.7 + float(i) / 4.0, 1.0)
				var puff := location + Vector2((6.0 - drift * 26.0) * pixel_scale, (-17.0 - drift * 12.0) * pixel_scale)
				draw_circle(puff, (2.0 + drift * 4.0) * pixel_scale, Color(DeskStyle.PALE, (1.0 - drift) * 0.41), true, -1.0, true)
		elif age_since_arrival < CELEBRATION_SECONDS:
			var fade := maxf(0.0, 1.0 - age_since_arrival / CELEBRATION_SECONDS)
			for i in range(27):
				var drift := Vector2.from_angle(i * 2.399) * (21.0 + age_since_arrival * (24.0 + (i % 5) * 11.0))
				var ember := location + Vector2(8, -29 * pixel_scale) + drift + Vector2(0, age_since_arrival * 13)
				var hue := Color.html(DeskStyle.ACCENTS[i % DeskStyle.ACCENTS.size()])
				draw_rect(Rect2(ember, Vector2(3, 3)), Color(hue, fade * 0.82))
