class_name ShiftScreen
extends VBoxContainer

const Conversation := preload("res://shell/conversation.gd")
const ShiftFeatures := preload("res://campaign/shift_features.gd")
const Style := preload("res://shell/mission_style.gd")
const PARADE_PIN := preload("res://art/ui/duck_parade_pin.png")
const Outcome := preload("res://shell/shift_outcome.gd")
const Icons := preload("res://shell/rail_icons.gd")
const Coin := preload("res://shell/rail_coins.gd")
const Heartline := preload("res://shell/heartline_moments.gd")
const ServiceTicket := preload("res://shell/service_ticket.gd")
const Consist := preload("res://shell/yard3d/rail_consist.gd")
const ENDLESS_BRIEFS := ["ui.endless_whistlewood", "ui.endless_fogbrook", "ui.endless_frostpeak",
	"ui.endless_brassbell", "ui.endless_heartline"]

signal return_requested
signal restart_requested
signal completed(model: RailDispatch)
signal dispatch_active(active: bool)
signal closing_moment_finished

var sound: YardAudio
var rules: Dictionary
var story: Array
var story_outro: Array
var model: RailDispatch
var director: EndlessDirector
var board: DispatchBoard
var _shortcut_points: Array
var _shortcut_signals: Array
var schedule: VBoxContainer
var departure_panel: PanelContainer
var fit_button: Button
var brief_button: Button
var clock: Label
var clock_case: PanelContainer
var pause_marker: Label
var progress: Label
var delivery_meter: ProgressBar
var title_sign: Label
var title_pin: TextureRect
var back_button: Button
var restart_button: Button
var departure_caption: Label
var departure_heading: HBoxContainer
var departure_stack: VBoxContainer
var bulletin_row: HBoxContainer
var condition_card: PanelContainer
var condition_icon: TextureRect
var forecast_active := false
var phase_label: Label
var route_note: Label
var bulletin: Label
var emergency: Button
var slow: Button
var pace: Button
var fast: Button
var pause_button: Button
var launch_button: Button
var action_controls: HBoxContainer
var dispatch_tools: HBoxContainer
var report_button: Button
var radio: Conversation
var radio_scroll: ScrollContainer
var portrait: TextureRect
var line_label: Label
var stage := "planning"
var timeline: Array = []
var line_index := -1
var line_left := 0.0
var speed := 1.0
var bank := 0.0
var ui_accumulator := 0.0
var hint_tier := 0
var service_focus := ""
var ivy_clue_reported := false
var archive_notice_shown := false
var service_signature := ""
var settings: Dictionary
var is_endless := false
var attempts: int
var last_radio: Dictionary = {}
var _click_frame := -1
var _drawn_time := -1.0
var _whistle_played := false
var _moment_token := 0
var last_arrival_point := Vector2.INF
var outcome: Outcome


func configure(definition: Dictionary, save: DispatchSave, narrative: Array,
		audio: YardAudio, endless_mode: bool, failures: int, outro: Array = []) -> void:
	rules = definition
	story = narrative
	story_outro = outro
	sound = audio
	is_endless = endless_mode
	settings = save.state["settings"]
	attempts = failures
	model = RailDispatch.new(rules, settings["relaxed"], endless_mode)
	if endless_mode:
		director = EndlessDirector.new(model, Time.get_ticks_usec())
		for i in range(2):
			director.prepare()
	model.train_arrived.connect(_arrived)
	model.track_repaired.connect(_repaired)
	model.avalanche_warning.connect(_avalanche_warning)
	model.congestion_changed.connect(_congestion_changed)
	model.ended.connect(_ended)
	_build(save.appearance(), save.coins())
	_shortcut_points = model.switches.keys()
	_shortcut_points.sort()
	_shortcut_signals = model.signals.keys()
	_shortcut_signals.sort()
	if settings["key_labels"]:
		var keys: Array = settings["dispatch_keys"]
		for slot in mini(_shortcut_points.size(), DispatchKeys.FIRST_SIGNAL - DispatchKeys.FIRST_POINT):
			board.point_keys[_shortcut_points[slot]] = DispatchKeys.key_label(keys[DispatchKeys.FIRST_POINT + slot])
		for slot in mini(_shortcut_signals.size(), keys.size() - DispatchKeys.FIRST_SIGNAL):
			board.signal_keys[_shortcut_signals[slot]] = DispatchKeys.key_label(keys[DispatchKeys.FIRST_SIGNAL + slot])
	_refresh()
	timeline = story
	if not timeline.is_empty():
		_radio_next()
	if rules.get("festival", false):
		sound.play_music("ending")
	elif rules.get("market", false):
		sound.play_music("6")
	else:
		sound.play_region(int(rules["region"]), endless_mode)
	sound.play_ambience("rain" if rules.get("rain", false) else "yard")


func _build(equipped: Dictionary, balance: int) -> void:
	add_theme_constant_override("separation", 9)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	add_child(top)
	back_button = Style.button(Icons.decorate(DeskStyle.button(Strap.ui("ui.back"), func() -> void: return_requested.emit()), "back"))
	top.add_child(back_button)
	var region_tint := Color(DeskStyle.ACCENTS[int(rules["region"])])
	var plaque := Style.chip(top, Color("#332734").lerp(region_tint, 0.12), region_tint.darkened(0.13), 7, 11, 3)
	plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sign := HBoxContainer.new()
	sign.add_theme_constant_override("separation", 8)
	plaque.add_child(sign)
	title_pin = Icons.stamp("route", 44)
	if rules.get("setpiece") == &"ducks":
		title_pin.texture = PARADE_PIN
	sign.add_child(title_pin)
	var title := Strap.ui("ui.reopening_festival") if rules.get("festival", false) else Strap.yard(rules, "title")
	title_sign = DeskStyle.label(title, _text_size(32), Style.LIGHT, true)
	title_sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_sign.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_sign.tooltip_text = title
	title_sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sign.add_child(title_sign)
	title_sign.resized.connect(_fit_shift_title)
	var coins := Coin.new()
	coins.configure(balance, 14 if DeskStyle.compact else 18, false, true)
	top.add_child(coins)
	pause_marker = DeskStyle.label(Strap.ui("ui.paused"), _text_size(15), DeskStyle.INK, true)
	pause_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pause_badge := PanelContainer.new()
	pause_badge.add_theme_stylebox_override("panel", DeskStyle.plate(DeskStyle.GOLD, DeskStyle.PALE, 10, 4))
	pause_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pause_badge.add_child(pause_marker)
	pause_badge.hide()
	top.add_child(pause_badge)
	clock_case = PanelContainer.new()
	clock_case.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#2a2532"), region_tint, 6, 10, 3))
	top.add_child(clock_case)
	clock = DeskStyle.label("00:00", 25, DeskStyle.GOLD, true)
	clock.custom_minimum_size.x = 70
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.text_direction = Control.TEXT_DIRECTION_LTR
	clock_case.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var clock_row := HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 3)
	clock_row.add_child(Icons.stamp("clock", 17))
	clock_row.add_child(clock)
	clock_case.add_child(clock_row)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	if DispatchBoard.use_diorama():
		var diorama := DispatchDiorama.new()
		diorama.text_scale = settings["text_scale"]
		diorama.resolution_scale = settings["resolution_scale"]
		diorama.station_inspected.connect(func(node: String) -> void:
			bulletin.text = Strap.station(model.data, node))
		fit_button = DeskStyle.button(Strap.ui("ui.reset_view"), diorama.reset_view)
		top.add_child(Style.button(Icons.decorate(fit_button, "route")))
		board = diorama
	else:
		board = RailBoard.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.point_pressed.connect(_point)
	board.signal_pressed.connect(_signal)
	board.train_selected.connect(_selected)
	body.add_child(board)
	board.configure(model, equipped, settings["contrast"], settings["motion"])
	departure_panel = PanelContainer.new()
	departure_panel.name = "DepartureBoard"
	body.add_child(departure_panel)
	departure_stack = VBoxContainer.new()
	var stack := departure_stack
	departure_panel.add_child(stack)
	var heading_plate := Style.chip(stack, Color("#352735"), region_tint, 5, 10, 5)
	departure_heading = HBoxContainer.new()
	var heading := departure_heading
	heading.add_theme_constant_override("separation", 6)
	heading.add_child(Icons.stamp("signal", 21))
	var departure_title := DeskStyle.label(Strap.ui("ui.departure_board"), _text_size(19), Style.LIGHT, true)
	departure_caption = departure_title
	departure_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	departure_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	departure_title.tooltip_text = departure_title.text
	heading.add_child(departure_title)
	departure_title.resized.connect(_fit_departure_caption)
	heading_plate.add_child(heading)
	progress = DeskStyle.label("", _text_size(15), Style.INK, true)
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(progress)
	delivery_meter = ProgressBar.new()
	delivery_meter.show_percentage = false
	delivery_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	delivery_meter.custom_minimum_size.y = 7
	delivery_meter.max_value = maxi(model.total, 1)
	delivery_meter.add_theme_stylebox_override("background", DeskStyle.box(Color("#cfbd95"), Color.TRANSPARENT, 4, 0, 0))
	delivery_meter.add_theme_stylebox_override("fill", DeskStyle.box(Color("#5a8755"), Color.TRANSPARENT, 4, 0, 0))
	stack.add_child(delivery_meter)
	condition_card = Style.chip(stack, Color("#d8e5c4"), Color("#adbe92"), 9, 7, 4)
	var conditions := HBoxContainer.new()
	conditions.add_theme_constant_override("separation", 5)
	condition_icon = Icons.stamp("clock", 17)
	conditions.add_child(condition_icon)
	phase_label = DeskStyle.wrapped("", _text_size(14), Style.INK)
	phase_label.mouse_filter = Control.MOUSE_FILTER_PASS
	phase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	conditions.add_child(phase_label)
	condition_card.add_child(conditions)
	route_note = DeskStyle.wrapped("", _text_size(14), Style.INK)
	route_note.hide()
	stack.add_child(route_note)
	var scroller := ScrollContainer.new()
	scroller.name = "TrainSchedule"
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus = true
	stack.add_child(scroller)
	schedule = VBoxContainer.new()
	schedule.add_theme_constant_override("separation", 6)
	schedule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.add_child(schedule)
	brief_button = Style.button(DeskStyle.button(Strap.ui("ui.mission_brief"), _show_brief), "cream")
	Icons.decorate(brief_button, "brief")
	stack.add_child(brief_button)
	var lever_panel := MarginContainer.new()
	lever_panel.name = "DispatchControls"
	add_child(lever_panel)
	action_controls = HBoxContainer.new()
	action_controls.add_theme_constant_override("separation", 6)
	lever_panel.add_child(action_controls)
	var engine_plate := Style.chip(action_controls, Color("#2a2532"), region_tint.darkened(0.22), 6, 5, 4)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	engine_plate.add_child(controls)
	launch_button = DeskStyle.button(Strap.ui("ui.begin_dispatch"), _launch, true)
	controls.add_child(Style.button(Icons.decorate(launch_button, "play"), "brass"))
	pause_button = DeskStyle.button(Strap.ui("ui.pause"), _toggle_pause)
	controls.add_child(Style.button(Icons.decorate(pause_button, "pause"), "brass"))
	slow = DeskStyle.button(Strap.ui("ui.speed_half"), _set_speed.bind(0.5))
	pace = DeskStyle.button(Strap.ui("ui.speed_normal"), _set_speed.bind(1.0))
	fast = DeskStyle.button(Strap.ui("ui.speed_double"), _set_speed.bind(2.0))
	Icons.decorate(fast, "speed")
	var speeds := Style.chip(controls, Color("#1b202c"), Color("#685765"), 6, 3, 2)
	var gears := HBoxContainer.new()
	gears.add_theme_constant_override("separation", 4)
	speeds.add_child(gears)
	for button: Button in [slow, pace, fast]:
		button.toggle_mode = true
		gears.add_child(Style.button(button))
	emergency = DeskStyle.button(Strap.ui("ui.emergency"), _emergency)
	controls.add_child(Style.button(Icons.decorate(emergency, "emergency"), "brake"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_controls.add_child(spacer)
	var tool_plate := Style.chip(action_controls, Color("#2a2532"), region_tint.darkened(0.22), 6, 5, 4)
	dispatch_tools = HBoxContainer.new()
	dispatch_tools.add_theme_constant_override("separation", 5)
	tool_plate.add_child(dispatch_tools)
	var hint := Style.button(DeskStyle.button(Strap.ui("ui.hint"), _hint))
	if not DeskStyle.compact:
		Icons.decorate(hint, "hint")
	dispatch_tools.add_child(hint)
	if is_endless:
		dispatch_tools.add_child(Style.button(DeskStyle.button(Strap.ui("ui.end_shift"), _end_endless)))
	else:
		restart_button = DeskStyle.button(Strap.ui("ui.restart"), func() -> void: restart_requested.emit())
		dispatch_tools.add_child(Style.button(Icons.decorate(restart_button, "reset")))
	report_button = Style.button(Icons.decorate(DeskStyle.button(Strap.ui("ui.shift_report"), close_moment), "report"), "brass")
	report_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	report_button.hide()
	add_child(report_button)
	bulletin_row = HBoxContainer.new()
	bulletin_row.add_theme_constant_override("separation", 8)
	add_child(bulletin_row)
	bulletin = DeskStyle.wrapped(_planning_instruction(), _text_size(14), DeskStyle.MIST)
	bulletin.name = "DispatchBulletin"
	bulletin.tooltip_text = bulletin.text
	bulletin.custom_minimum_size.y = 21
	bulletin.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bulletin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bulletin_row.add_child(bulletin)
	var dialogue_layer := CanvasLayer.new()
	add_child(dialogue_layer)
	radio = Conversation.new()
	radio.name = "SignalBoxRadio"
	radio.theme = theme if theme != null else DeskStyle.create_theme(settings["text_scale"])
	radio.configure(Strap.ui("ui.signalbox_dialogue"), Conversation.participants(story + story_outro),
		settings, false, _radio_next, _skip_radio, Strap.ui("ui.skip"))
	radio.hide()
	dialogue_layer.add_child(radio)
	line_label = radio.line_label
	radio_scroll = radio.scroller
	_update_compact()
	get_window().size_changed.connect(_update_compact)
	if story.is_empty():
		launch_button.grab_focus()


func _update_compact() -> void:
	add_theme_constant_override("separation", 7 if DeskStyle.compact else 9)
	_fit_shift_title.call_deferred()
	_use_compact_icon(back_button, "ui.back")
	_use_compact_icon(fit_button, "ui.reset_view")
	_use_compact_icon(restart_button, "ui.restart")
	for control: Button in [back_button, fit_button, restart_button, launch_button, pause_button, emergency, slow, pace, fast]:
		if control != null:
			control.custom_minimum_size.y = 43 if DeskStyle.compact else 44
			control.add_theme_font_size_override("font_size", _text_size(15 if DeskStyle.compact else 17))
	launch_button.text = Strap.ui("ui.dispatch_compact" if DeskStyle.compact else "ui.begin_dispatch")
	slow.text = "½×" if DeskStyle.compact else Strap.ui("ui.speed_half")
	slow.tooltip_text = Strap.ui("ui.speed_half")
	slow.accessibility_name = slow.tooltip_text
	title_pin.custom_minimum_size = Vector2.ONE * (32 if DeskStyle.compact else 47)
	var brief_parent: Container = dispatch_tools if DeskStyle.compact else departure_stack
	if brief_button.get_parent() != brief_parent:
		brief_button.reparent(brief_parent, false)
		if DeskStyle.compact:
			dispatch_tools.move_child(brief_button, 0)
	brief_button.text = Strap.ui("ui.brief" if DeskStyle.compact else "ui.mission_brief")
	brief_button.custom_minimum_size.y = 45 if DeskStyle.compact else 40
	brief_button.add_theme_font_size_override("font_size", _text_size(15 if DeskStyle.compact else 17))
	for control: Button in dispatch_tools.get_children():
		control.custom_minimum_size.y = 45 if DeskStyle.compact else 44
		control.add_theme_font_size_override("font_size", _text_size(15 if DeskStyle.compact else 17))
	clock.add_theme_font_size_override("font_size", 19 if DeskStyle.compact else 25)
	var wide_tickets := is_layout_rtl() and float(settings["text_scale"]) >= 1.3
	var minimum_width := 333.0 if wide_tickets else 292.0
	var compact_width := 264.0 if float(settings["text_scale"]) > 1.0 else 242.0
	departure_panel.custom_minimum_size.x = compact_width if DeskStyle.compact else clampf(size.x * 0.25, minimum_width, 412.0)
	departure_panel.add_theme_stylebox_override("panel", Style.surface(Style.PAPER, Style.PAPER_LINE,
		16, 9 if DeskStyle.compact else 12, 6 if DeskStyle.compact else 9, 3))
	departure_stack.add_theme_constant_override("separation", 4 if DeskStyle.compact else 8)
	var tickets := schedule.get_parent() as ScrollContainer
	tickets.custom_minimum_size.y = 98 if DeskStyle.compact and float(settings["text_scale"]) > 1.0 else 110
	_layout_departure_copy(compact_width)
	bulletin.add_theme_font_size_override("font_size", _text_size(13 if DeskStyle.compact else 14))
	board.custom_minimum_size.y = 136 if DeskStyle.compact else 270
	radio.refresh_layout()
	for ticket: ServiceTicket in schedule.get_children():
		_style_ticket(ticket)
	_update_brake_caption()


func _layout_departure_copy(compact_width: float) -> void:
	var inline_progress := DeskStyle.compact and not is_endless
	var progress_parent := departure_heading if inline_progress else departure_stack as Container
	if progress.get_parent() != progress_parent:
		progress.reparent(progress_parent, false)
		if not inline_progress:
			departure_stack.move_child(progress, 1)
	var condition_parent := bulletin_row if DeskStyle.compact else departure_stack as Container
	if condition_card.get_parent() != condition_parent:
		condition_card.reparent(condition_parent, false)
		condition_parent.move_child(condition_card, 0 if DeskStyle.compact else 3)
	condition_card.custom_minimum_size.x = compact_width if DeskStyle.compact else 0
	condition_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL if DeskStyle.compact else Control.SIZE_FILL
	condition_card.size_flags_stretch_ratio = 0.56 if DeskStyle.compact else 1.0
	progress.autowrap_mode = TextServer.AUTOWRAP_OFF if inline_progress else TextServer.AUTOWRAP_WORD_SMART
	progress.text_direction = Control.TEXT_DIRECTION_LTR if inline_progress else Control.TEXT_DIRECTION_AUTO
	progress.add_theme_color_override("font_color", DeskStyle.GOLD if inline_progress else Style.INK)
	progress.add_theme_font_size_override("font_size", _text_size(13 if inline_progress else 15))
	departure_caption.text = Strap.ui("ui.departures_compact" if inline_progress else "ui.departure_board")
	_fit_departure_caption.call_deferred()
	_refresh_progress()
	_refresh_bulletin()


func _fit_departure_caption() -> void:
	DeskStyle.size_line(departure_caption, _text_size(17 if DeskStyle.compact else 19), _text_size(13))


func _use_compact_icon(button: Button, key: String) -> void:
	if button == null:
		return
	button.text = "" if DeskStyle.compact else Strap.ui(key)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if DeskStyle.compact else HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.x = 44 if DeskStyle.compact else 0


func _fit_shift_title() -> void:
	DeskStyle.size_line(title_sign, _text_size(26 if DeskStyle.compact else 32), _text_size(18))


func _show_brief() -> void:
	var modal := AcceptDialog.new()
	modal.name = "MissionBrief"
	modal.theme = DeskStyle.create_theme(settings["text_scale"])
	modal.title = Strap.ui("ui.mission_brief")
	modal.wrap_controls = false
	modal.ok_button_text = Strap.ui("ui.ok")
	modal.unresizable = true
	var mastery := "" if is_endless else _mastery_text()
	var sheet := DeskStyle.dialog_body(modal)
	sheet.add_theme_constant_override("separation", 8)
	var heading := HBoxContainer.new()
	sheet.add_child(heading)
	heading.add_child(Icons.stamp("duck" if rules.get("setpiece") == &"ducks" else "brief", 37))
	var title := DeskStyle.label(title_sign.text, _text_size(23), DeskStyle.GOLD, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	sheet.add_child(preload("res://shell/railway_rule.gd").new())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.follow_focus = true
	scroll.accessibility_name = modal.title
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 90
	sheet.add_child(scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation", 10)
	scroll.add_child(pages)
	var briefing := DeskStyle.wrapped(_brief_text(), _text_size(17))
	briefing.name = "MissionBriefText"
	pages.add_child(briefing)
	if not mastery.is_empty():
		var stamp := PanelContainer.new()
		stamp.add_theme_stylebox_override("panel", DeskStyle.plate(Color("#493641"), Color("#ac8065"), 10, 7))
		pages.add_child(stamp)
		stamp.add_child(DeskStyle.wrapped(mastery, _text_size(15), DeskStyle.GOLD))
	var restore := func() -> void:
		modal.queue_free()
		_restore_brief_focus.call_deferred()
	modal.confirmed.connect(restore)
	modal.canceled.connect(restore)
	add_child(modal)
	DeskStyle.open_dialog(modal, self, Vector2i(608, 408))


func _restore_brief_focus() -> void:
	if is_inside_tree() and brief_button.is_visible_in_tree():
		brief_button.grab_focus()


func _brief_text() -> String:
	if rules.get("festival", false):
		return Strap.ui("ui.endless_festival") + "\n\n" + Strap.ui("ui.festival_conditions")
	if is_endless:
		return Strap.ui(ENDLESS_BRIEFS[int(rules["id"])]) + "\n\n" + Strap.ui("ui.endless_brief")
	var brief := Strap.yard(rules, "brief")
	if rules.has("shift_feature"):
		brief += "\n\n" + ShiftFeatures.brief(rules)
	return brief


func _planning_instruction() -> String:
	if not is_endless:
		match int(rules["id"]):
			0: return Strap.ui("ui.tutorial_post_office")
			1: return Strap.ui("ui.tutorial_bakery_ticket")
			2: return Strap.ui("ui.parade_routes")
	if rules.has("shift_feature"):
		return ShiftFeatures.brief(rules)
	return Strap.ui("ui.set_the_points_during_planning_then_begin_the")


func _physics_process(delta: float) -> void:
	if model == null:
		return
	if stage == "running":
		bank += delta * speed
		while bank >= RailDispatch.STEP and stage == "running":
			if director:
				director.prepare()
			model.step()
			if is_instance_valid(board) and board is DispatchDiorama:
				board.sync_tick()
			bank -= RailDispatch.STEP
	if line_left > 0.0 and radio.visible and stage != "paused":
		line_left -= delta
		if line_left <= 0.0:
			_radio_next()
	ui_accumulator += delta
	if ui_accumulator > 0.1:
		ui_accumulator = 0
		_refresh()


func _process(_delta: float) -> void:
	if board is DispatchDiorama:
		board.interpolation = clampf(bank / RailDispatch.STEP, 0.0, 1.0) if stage == "running" else 1.0
	if board and _drawn_time != model.time:
		_drawn_time = model.time
		board.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	var action: int = settings["dispatch_keys"].find(key.physical_keycode)
	if stage == "closing_moment":
		if action == DispatchKeys.PLAY or key.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_moment()
		return
	if key.physical_keycode == KEY_ESCAPE:
		if radio.visible:
			_skip_radio()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	match action:
		DispatchKeys.PLAY:
			if stage == "planning":
				_launch()
			else:
				_toggle_pause()
		DispatchKeys.EMERGENCY:
			_emergency()
		DispatchKeys.HINT:
			_hint()
		DispatchKeys.SLOW:
			_set_speed(0.5)
		DispatchKeys.NORMAL:
			_set_speed(1.0)
		DispatchKeys.FAST:
			_set_speed(2.0)
		_:
			if action >= DispatchKeys.FIRST_SIGNAL:
				var slot := action - DispatchKeys.FIRST_SIGNAL
				if slot >= _shortcut_signals.size():
					return
				_signal(_shortcut_signals[slot])
			elif action >= DispatchKeys.FIRST_POINT:
				var slot := action - DispatchKeys.FIRST_POINT
				if slot >= _shortcut_points.size():
					return
				_point(_shortcut_points[slot])
			else:
				return
	get_viewport().set_input_as_handled()


func begin_finish_dialogue(lines: Array) -> void:
	timeline = lines
	line_index = -1
	_radio_next()


func _radio_next() -> void:
	if last_radio.get("id", "") == "01_2":
		_play_opening_whistle()
	line_index += 1
	if line_index >= timeline.size():
		_skip_radio()
		return
	var entry: Dictionary = timeline[line_index]
	last_radio = entry
	var opening := not radio.visible
	radio.show_line(entry, line_index + 1, timeline.size(), Strap.ui("ui.continue"))
	portrait = radio.portrait
	if opening and stage != "running":
		radio.advance.grab_focus()
	var duration := sound.say(ValleyStory.voice(entry, settings["voice_lang"]))
	if stage == "paused":
		sound.pause_voice(true)
	line_left = maxf(duration + 0.3, maxf(2.5, line_label.text.length() / 21.0))


func _skip_radio() -> void:
	if radio.visible and stage == "running":
		_play_opening_whistle()
	var focus := get_viewport().gui_get_focus_owner()
	var restore := focus != null and radio.is_ancestor_of(focus)
	line_left = 0
	radio.hide()
	sound.hush()
	if restore and stage == "planning":
		launch_button.grab_focus()
	elif restore and stage in ["running", "paused"]:
		pause_button.grab_focus()
	if stage == "closing_moment" and rules.get("setpiece") == &"heartline_reunion":
		close_moment()


func _launch() -> void:
	if stage != "planning":
		return
	var transfer_focus := launch_button.has_focus()
	stage = "running"
	board.planning = false
	sound.effect("wheels")
	dispatch_active.emit(true)
	launch_button.hide()
	if not radio.visible:
		_play_opening_whistle()
	bulletin.text = _planning_instruction() if not is_endless and (int(rules["id"]) < 3 or rules.has("shift_feature")) \
		else Strap.ui("ui.tap_an_engine_or_a_departure_to_inspect")
	_refresh()
	if transfer_focus:
		pause_button.grab_focus()


func _play_opening_whistle() -> void:
	if _whistle_played or rules.get("setpiece", &"") != &"whistle":
		return
	_whistle_played = true
	board.play_opening_moment(&"whistle", "U")
	sound.effect("pip_whistle")


func _toggle_pause() -> void:
	if stage in ["running", "paused"]:
		stage = "paused" if stage == "running" else "running"
		board.ambient_paused = stage == "paused"
		sound.pause_voice(stage == "paused")
		dispatch_active.emit(stage == "running")
		pause_button.text = Strap.ui("ui.resume" if stage == "paused" else "ui.pause")
		Icons.decorate(pause_button, "play" if stage == "paused" else "pause")
		pause_marker.get_parent().visible = stage == "paused"
		bulletin.text = Strap.ui("ui.shift_paused_you_can_set_points_and_signals") if stage == "paused" else ""


func _set_speed(value: float) -> void:
	speed = value
	_refresh()


func _emergency() -> void:
	var catch_freight := _ready_to_catch_runaway()
	if stage == "running" and model.emergency_stop():
		bulletin.text = Strap.ui("ui.runaway_braking" if catch_freight else "ui.emergency_brake_applied")
		sound.effect("alarm")
		if board.has_method("add_micro_jolt"):
			board.add_micro_jolt(0.32)
		_refresh()


func _point(node: String) -> void:
	if Engine.get_process_frames() == _click_frame:
		return
	_click_frame = Engine.get_process_frames()
	if model.cycle(node, stage == "running"):
		sound.effect("points")
		if board.has_method("pulse_control"):
			board.pulse_control(node, false, false)
		board.queue_redraw()
		_refresh_inspection()
	elif stage != "finished":
		sound.effect("points", 0.72, 0.55)
		if board.has_method("pulse_control"):
			board.pulse_control(node, false, true)
		if node in model.turntables:
			bulletin.text = Strap.ui("ui.turntable_aligning" if model.turntable_progress(node) < 1.0 else "ui.turntable_occupied")
		else:
			bulletin.text = Strap.ui("ui.these_points_are_locked_until_the_train_has")


func _signal(node: String) -> void:
	if Engine.get_process_frames() == _click_frame:
		return
	_click_frame = Engine.get_process_frames()
	if model.toggle_signal(node):
		sound.effect("bell")
		if board.has_method("pulse_control"):
			board.pulse_control(node, true, false)
		board.queue_redraw()
		bulletin.text = Strap.ui("ui.signal_released" if model.signals[node] else "ui.signal_set_to_hold")
		_refresh_inspection()


func _selected(train: RailTrain) -> void:
	service_focus = train.service if train != null else ""
	board.selected = train
	board.queue_redraw()
	for ticket: ServiceTicket in schedule.get_children():
		ticket.set_selected(train != null and ticket.has_meta("train") and ticket.get_meta("train") == train)
	_refresh_inspection()
	if train == null:
		return
	var details: Array[String] = []
	if train.calls.size() - train.call_index > 1:
		var stops := Strap.ui("ui.ticket_stops").format({"service": Strap.number(int(train.service), 2),
			"stops": _ticket_stops(train)})
		details.append(stops)
	if not train.cargo.is_empty():
		var manifest := Strap.ui("ui.manifest_cargo").format({"cargo": Strap.ui("cargo." + train.cargo)})
		details.push_front(manifest)
	if not details.is_empty():
		bulletin.text = "\n".join(details)
		bulletin.show()


func _refresh_inspection() -> void:
	var train := board.selected
	if train != null and not model.running.has(train) and not model.pending.has(train):
		board.selected = null
		service_focus = ""
		train = null
		board.queue_redraw()
	route_note.visible = train != null
	if train == null:
		return
	var preview := model.preview(train)
	var status: StringName = preview["status"]
	var message := _route_message(status)
	var block: String = preview["blocked_at"]
	if not block.is_empty():
		message = Strap.ui("ui.route_block_note").format({"message": message, "block": block})
	route_note.text = message
	route_note.tooltip_text = message
	route_note.add_theme_color_override("font_color", Style.INK if status == &"clear" else Style.RED)


func _hint() -> void:
	hint_tier += 1
	var train: RailTrain
	if not model.running.is_empty():
		train = model.running[0]
	elif not model.pending.is_empty():
		train = model.pending[0]
	if train == null:
		return
	_selected(train)
	if hint_tier + attempts > 2:
		bulletin.text = Strap.ui("ui.follow_service_s_to_s_adjust_any_gold") \
			% [Strap.number(int(train.service), 2), Strap.station(rules, train.destination())]
	elif hint_tier > 1:
		bulletin.text = Strap.ui("ui.a_flat_bar_holds_the_train_a_chevron")
	else:
		bulletin.text = Strap.ui("ui.compare_the_route_preview_with_the_first_station")


func _arrived(train: RailTrain, station: String, final_call: bool) -> void:
	if final_call:
		last_arrival_point = model.graph.points[station]
	var arrival_cue := "freight" if train.kind in ["freight", "maintenance", "snowplow"] else "arrival"
	sound.effect(arrival_cue if final_call else "bell")
	bulletin.text = Strap.ui("ui.service_s_arrived_at_s") % [Strap.number(int(train.service), 2), Strap.station(rules, station)]
	if final_call and train.cargo == "fragile_peaches":
		bulletin.text = Strap.ui("ui.peaches_safe" if model.fragile_delivery_safe else "ui.peaches_bruised")
	elif final_call and rules.get("setpiece") == &"ivy" and station == "U" and train.kind == "mail" \
			and model.restored.has("H/U") and not ivy_clue_reported:
		ivy_clue_reported = true
		bulletin.text = Strap.ui("ui.ivy_clock_clue")
	elif model.archive_revealed and not archive_notice_shown:
		archive_notice_shown = true
		bulletin.text = Strap.ui("ui.archive_stamp")
	elif final_call and train.cargo == "clinic_medicine":
		bulletin.text = Strap.ui("ui.medicine_arrived")
	elif final_call and train.cargo == "storm_survey":
		bulletin.text = Strap.ui("ui.survey_arrived")
	elif final_call and rules.get("setpiece") == &"whistle" and train.service == "01":
		bulletin.text = Strap.ui("ui.tutorial_next_bellflower")
	elif rules.get("setpiece") == &"storm_fire" and train.kind == "rescue":
		bulletin.text = Strap.ui("ui.workshop_safe" if final_call else "ui.workshop_water_filled")
	elif final_call and train.cargo == "caretaker_survey":
		bulletin.text = Strap.ui("ui.heartline_survey_arrived")
	elif rules.get("setpiece") == &"heartline_post" and Heartline.is_coded(train) and station == "U" and not final_call:
		bulletin.text = Strap.ui("ui.heartline_post_next")
	elif rules.get("setpiece") == &"heartline_midnight" and train.kind == "midnight" and train.service == "01":
		match station:
			"U":
				sound.play_music("1")
				_queue_travel_line(0)
			"M":
				sound.play_music("4")
				_queue_travel_line(1)
			"L":
				sound.play_music("ending")
	elif Operations.community_delivery(rules, train, station):
		bulletin.text = Operations.delivery_receipt(rules)
	var call_id := train.service + "/" + station
	if model.feature_visits.get(call_id, -1.0) != model.time:
		return
	var feature: Dictionary = rules["shift_feature"]
	var delivered := model.feature_visits.size()
	var total: int = feature["calls"].size()
	if feature["scene"] == &"ghost":
		sound.effect("distant_whistle", 0.76)
	elif feature["scene"] == &"school" and final_call:
		sound.effect("bell", 0.70)
	if feature["scene"] == &"clinic":
		return
	if train.feature_detour_used:
		bulletin.text = ShiftFeatures.copy(rules, "detour")
	elif delivered == total:
		bulletin.text = ShiftFeatures.copy(rules, "done")
	else:
		bulletin.text += " · " + Strap.ui("ui.feature_deliveries").format({
			"done": Strap.number(delivered), "total": Strap.number(total)})


func _queue_travel_line(index: int) -> void:
	if index >= story_outro.size():
		return
	if radio.visible:
		timeline = timeline.duplicate()
		timeline.append(story_outro[index])
	else:
		begin_finish_dialogue([story_outro[index]])


func _repaired(_track: String) -> void:
	sound.effect("repair")
	bulletin.text = Strap.ui("ui.snowdrift_cleared" if rules.get("setpiece") == &"snowplow"
		else "ui.track_restored_all_services_can_now_use_this")


func _avalanche_warning() -> void:
	sound.effect("bell")
	if board.has_method("add_micro_jolt"):
		board.add_micro_jolt(0.24)
	bulletin.text = Strap.ui("ui.avalanche_warning_notice")


func _congestion_changed(_level: float, warning: bool) -> void:
	if stage != "running":
		return
	sound.set_pressure(warning)
	if warning:
		bulletin.text = Strap.ui("ui.congestion_warning")


func _ended(success: bool, _reason: StringName, _service: String) -> void:
	if stage == "finished":
		return
	stage = "finished"
	if not success and board != null and board.has_method("add_micro_jolt"):
		board.add_micro_jolt(0.55)
	sound.set_pressure(false)
	_skip_radio()
	completed.emit(model)


func show_closing_moment(heading: String) -> bool:
	if not model.finished:
		return false
	var stars := model.stars()
	var cue := StringName("win_%d" % stars) if model.won else model.reason
	var local_seconds := board.play_closing_moment() if model.won and not is_endless else 0.0
	var focus := last_arrival_point if model.won else model.failure_point
	stage = "closing_moment"
	action_controls.get_parent().hide()
	departure_panel.hide()
	if fit_button != null:
		fit_button.hide()
	clock_case.hide()
	board.selected = null
	bulletin.text = ""
	bulletin_row.hide()
	outcome = Outcome.new()
	board.add_child(outcome)
	outcome.configure(cue, stars, heading, board.outcome_frame.bind(focus, local_seconds > 0.0),
		settings["motion"], local_seconds > 0.0, settings["text_scale"])
	sound.play_outcome(&"dead_end" if cue == &"congestion" else cue)
	report_button.show()
	report_button.grab_focus()
	if model.won and rules.get("setpiece") == &"heartline_reunion" and not story_outro.is_empty():
		begin_finish_dialogue(story_outro)
	else:
		_moment_token += 1
		var expected_token := _moment_token
		get_tree().create_timer(maxf(local_seconds, outcome.duration)).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_inside_tree() and expected_token == _moment_token:
				close_moment()
		, CONNECT_ONE_SHOT)
	return true


func close_moment() -> void:
	if stage != "closing_moment":
		return
	_moment_token += 1
	stage = "finished"
	if radio.visible:
		_skip_radio()
	sound.fade_outcome()
	closing_moment_finished.emit()


func _end_endless() -> void:
	if stage != "finished":
		_ended(true, &"clear", "")


func _refresh() -> void:
	clock.text = "%s:%s" % [Strap.number(int(model.time) / 60, 2), Strap.number(int(model.time) % 60, 2)]
	_refresh_progress()
	var chapter := Strap.ui("ui.opening_services")
	for phase: Dictionary in rules.get("phases", []):
		if model.time >= phase["at"]:
			chapter = Strap.content(phase["locale_id"], phase["name"])
	if is_endless:
		chapter = Strap.ui("ui.traffic_level") % Strap.number(director.tier())
		if director.in_recovery():
			chapter = Strap.ui("ui.endless_recovery_clock").format({
				"time": Strap.ui("ui.short_seconds") % Strap.number(ceili(director.recovery_remaining()))})
	var forecast := _closure_forecast()
	var warning := not forecast.is_empty()
	if warning != forecast_active:
		forecast_active = warning
		var face := Color("#f6d9b6") if warning else Color("#d8e5c4")
		var edge := Color("#c99868") if warning else Color("#adbe92")
		condition_card.add_theme_stylebox_override("panel", Style.surface(face, edge, 9, 7, 4))
		condition_icon.texture = Icons.ART["emergency" if warning else "clock"]
	phase_label.text = forecast if not forecast.is_empty() else chapter
	phase_label.tooltip_text = chapter + "\n" + forecast if not forecast.is_empty() else chapter
	var compact_planning := DeskStyle.compact and stage == "planning" and not is_endless
	progress.visible = not compact_planning
	delivery_meter.visible = not DeskStyle.compact and not is_endless
	delivery_meter.value = model.deliveries
	_refresh_condition_visibility()
	_refresh_bulletin()
	pause_button.visible = stage in ["running", "paused"]
	pause_button.disabled = not pause_button.visible
	for i in 3:
		var button: Button = [slow, pace, fast][i]
		var rate: float = [0.5, 1.0, 2.0][i]
		button.set_pressed_no_signal(speed == rate)
		button.disabled = stage == "finished"
	emergency.disabled = stage != "running" or model.next_stop > model.time
	_update_brake_caption()
	var trains := model.running.duplicate()
	trains.append_array(model.pending)
	var cards: Array[Array] = []
	for train: RailTrain in trains:
		var title := Strap.ui("train." + train.kind)
		var live := model.running.has(train)
		var waiting := live and train.waiting not in [&"", &"clear"]
		var status := _train_status(train) if live else Strap.ui("ui.short_seconds") % Strap.number(ceili(maxf(0.0, train.scheduled - model.time)))
		var due := ""
		if train.deadline > 0:
			due = Strap.ui("ui.due_ds") % Strap.number(ceili(maxf(0.0, train.deadline - model.time + (28.0 if model.relaxed else 0.0))))
		elif train.bonus_deadline > model.time:
			due = Strap.ui("ui.bonus_ds") % Strap.number(ceili(train.bonus_deadline - model.time))
		cards.append([title, status, _ticket_stops(train), due, Consist.LIVERIES.get(train.kind, DeskStyle.BRASS), train.kind,
			Strap.number(int(train.service), 2), live, waiting])
	var signature := str(cards)
	if service_signature != signature:
		service_signature = signature
		var children := schedule.get_children()
		var detour: Dictionary = rules.get("shift_feature", {}).get("detour", {})
		for i in range(cards.size()):
			var ticket: ServiceTicket
			if i >= children.size():
				ticket = ServiceTicket.new()
				ticket.alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_layout_rtl() else HORIZONTAL_ALIGNMENT_LEFT
				ticket.pressed.connect(_ticket_pressed.bind(ticket))
				schedule.add_child(ticket)
				_style_ticket(ticket)
			else:
				ticket = children[i] as ServiceTicket
			ticket.set_details(cards[i])
			ticket.set_meta("train", trains[i])
			var featured: bool = (trains[i] as RailTrain).service == detour.get("service", "")
			ticket.accessibility_description = ShiftFeatures.brief(rules) if featured else ""
			if featured:
				ticket.tooltip_text += "\n" + ticket.accessibility_description
			ticket.set_selected(trains[i] == board.selected)
			ticket.show()
		for i in range(cards.size(), children.size()):
			children[i].hide()
			children[i].remove_meta("train")
	_refresh_inspection()


func _refresh_condition_visibility() -> void:
	var compact_planning := DeskStyle.compact and stage == "planning" and not is_endless
	phase_label.visible = forecast_active \
		or (not compact_planning and (is_endless or rules.has("phases")))
	condition_card.visible = phase_label.visible


func _refresh_bulletin() -> void:
	bulletin.visible = not bulletin.text.is_empty()
	bulletin.tooltip_text = bulletin.text
	bulletin_row.visible = stage != "closing_moment" and (bulletin.visible or (DeskStyle.compact and condition_card.visible))


func _refresh_progress() -> void:
	var done := Strap.number(model.deliveries)
	var total := Strap.number(model.total)
	var caption := Strap.ui("ui.shift_progress").format({"done": done, "total": total})
	if is_endless:
		caption = Strap.ui("ui.endless_progress").format({"done": done, "points": Strap.count("count.points", model.score)})
	progress.tooltip_text = caption
	progress.accessibility_name = caption
	progress.text = "%s/%s" % [done, total] if DeskStyle.compact and not is_endless else caption


func _update_brake_caption() -> void:
	var cooldown := ceili(model.next_stop - model.time)
	var warning := _ready_to_catch_runaway()
	var full := Strap.ui("ui.emergency")
	if cooldown > 0:
		full = Strap.ui("ui.emergency_ds") % Strap.number(cooldown)
	if warning:
		full = Strap.ui("ui.brake_now")
	emergency.tooltip_text = full
	emergency.accessibility_name = full
	if not DeskStyle.compact or warning:
		emergency.text = full
	elif cooldown > 0:
		emergency.text = Strap.ui("ui.short_seconds") % Strap.number(cooldown)
	else:
		emergency.text = Strap.ui("ui.brake_compact")

func _closure_forecast() -> String:
	var time_to_change := 25.0
	var focus: Dictionary = {}
	var reopening := false
	for hazards: Array in model.hazards.values():
		for hazard: Dictionary in hazards:
			var remaining := model.reopening_in(hazard)
			var distance := remaining if remaining > 0.0 else model.closure_starts_in(hazard)
			if distance < time_to_change or (distance == time_to_change and remaining > 0.0 and not reopening):
				focus = hazard
				time_to_change = distance
				reopening = remaining > 0.0
	var hazard_type: String = focus.get("type", "")
	sound.set_pressure(stage == "running" and not reopening and time_to_change <= 6.0
		and hazard_type in ["bridge", "flood", "snow", "power"])
	if focus.is_empty():
		return ""
	var key := "ui.forecast_reopens" if reopening else "ui.forecast_closes"
	var hazard_name := Strap.ui("ui.parade_crossing") if hazard_type == "ducks" else Strap.ui("hazard." + hazard_type)
	return Strap.ui(key).format({"hazard": hazard_name,
		"time": Strap.ui("ui.short_seconds") % Strap.number(ceili(time_to_change))})


func _train_status(train: RailTrain) -> String:
	if train.dwell > 0.0:
		return Strap.ui("ui.ticket_at_stop")
	match train.waiting:
		&"hold": return Strap.ui("ui.ticket_held")
		&"conflict": return Strap.ui("ui.ticket_queued")
		&"turntable": return Strap.ui("ui.turntable_wait")
		&"", &"clear": return Strap.ui("ui.running")
		_: return Strap.ui("ui.ticket_blocked")


func _style_ticket(ticket: ServiceTicket) -> void:
	ticket.set_metrics(DeskStyle.compact, _text_size(15 if DeskStyle.compact else 17),
		_text_size(13 if DeskStyle.compact else 15))


func _ticket_pressed(ticket: Button) -> void:
	_selected(ticket.get_meta("train") as RailTrain)


func _ticket_stops(train: RailTrain) -> String:
	if rules.get("setpiece") == &"heartline_post" and Heartline.is_coded(train) and train.call_index == 0:
		return Strap.ui("ui.heartline_ticket_code")
	var destinations: Array[String] = []
	for call: String in train.calls.slice(train.call_index):
		if call == "M" and rules.get("setpiece") == &"brassbell_archive" and not model.archive_revealed:
			destinations.append(Strap.ui("ui.archive_unlisted"))
		else:
			destinations.append(Strap.station(rules, call))
	return (" ‹ " if is_layout_rtl() else " › ").join(destinations)


func _ready_to_catch_runaway() -> bool:
	if stage != "running" or rules.get("setpiece") != &"storm_runaway" or model.next_stop > model.time:
		return false
	for train: RailTrain in model.running:
		if model.runaway_in_brake_zone(train):
			return true
	return false


static func _route_message(status: StringName) -> String:
	match status:
		&"clear": return Strap.ui("ui.route_ready")
		&"conflict": return Strap.ui("ui.route_reserved")
		&"wrong_station": return Strap.ui("ui.route_wrong_stop")
		&"hold": return Strap.ui("ui.route_held")
		&"ducks": return Strap.ui("ui.duck_route_warning")
		&"turntable": return Strap.ui("ui.turntable_wait")
		_: return Strap.ui("ui.ticket_blocked")


func _mastery_text() -> String:
	var target := int(rules["target"])
	match String(rules["challenge"]):
		"swift":
			return Strap.ui("ui.mastery_finish_within_d_seconds").format({"duration": Strap.count("count.seconds", target)})
		"delay":
			if rules.has("mastery_clock"):
				return Strap.ui("ui.mastery_clock_and_holds").format({"limit": Strap.number(roundi(float(rules["mastery_clock"]) / 60.0)),
					"duration": Strap.count("count.seconds", target)})
			return Strap.ui("ui.mastery_keep_total_signal_and_track_holds_under").format({"duration": Strap.count("count.seconds", target)})
		"repair":
			return Strap.ui("ui.mastery_repair_d_blocks_without_using_emergency").format({"blocks": Strap.count("count.blocks", target)})
		"rescue":
			return Strap.ui("ui.mastery_stop_the_freight_with_one_well_timed")
		"fragile":
			return Strap.ui("ui.mastery_protect_peaches").format({"duration": Strap.count("count.seconds", target)})
		"route_pair":
			var goals: Dictionary = rules["route_goals"]
			return Strap.ui("ui.mastery_mountain_mail").format({"first": Strap.count("count.seconds", int(goals["01"]["by"])),
				"second": Strap.count("count.seconds", int(goals["05"]["by"]))})
		_:
			return Strap.ui("ui.mastery_avoid_emergency_and_keep_total_holds_under").format({"duration": Strap.count("count.seconds", target)})


func _text_size(points: int) -> int:
	return roundi(points * float(settings["text_scale"]))
