extends Control

const Conversation := preload("res://shell/conversation.gd")
const StationBackdrop := preload("res://shell/station_backdrop.gd")
const ShiftPass := preload("res://shell/shift_pass.gd")
const ShiftFeatures := preload("res://campaign/shift_features.gd")
const COVER := preload("res://art/whistlewood_cover.png")
const RailwayRule := preload("res://shell/railway_rule.gd")
const RailMenuButton := preload("res://shell/rail_menu_button.gd")
const FailureMap := preload("res://shell/failure_map.gd")
const EngineParts := preload("res://shell/engine_parts_dialog.gd")
const PartConsist := preload("res://shell/yard3d/rail_consist.gd")
const Icons := preload("res://shell/rail_icons.gd")
const Coin := preload("res://shell/rail_coins.gd")
const Postcard := preload("res://shell/railway_postcard.gd")
const CatalogEmblem := preload("res://shell/cosmetic_emblem.gd")
const CommendationBadge := preload("res://shell/commendation_badge.gd")
const FAVORITE_ON := preload("res://art/ui/star-filled.svg")
const FAVORITE_OFF := preload("res://art/ui/star.svg")
const CATEGORY_ART := [
	preload("res://art/ui/train-front.svg"), preload("res://art/ui/tag.svg"),
	preload("res://art/ui/route.svg"), preload("res://art/ui/warehouse.svg"),
	preload("res://art/ui/infinity.svg"), preload("res://art/ui/award.svg"),
]
const FAILURES := {
	&"wrong_station": ["failure.wrong_station.title", "failure.wrong_station.hint"],
	&"deadline": ["failure.deadline.title", "failure.deadline.hint"],
	&"duck_collision": ["failure.duck_collision.title", "failure.duck_collision.hint"],
	&"collision": ["failure.collision.title", "failure.collision.hint"],
	&"runaway": ["failure.runaway.title", "failure.runaway.hint"],
	&"congestion": ["failure.congestion.title", "failure.congestion.hint"],
	&"dead_end": ["failure.dead_end.title", "failure.dead_end.hint"],
}

var campaign: Operations
var story: ValleyStory
var save: DispatchSave
var sound: YardAudio
var ads: YardAds
var pages: MarginContainer
var page: VBoxContainer
var backdrop: TextureRect
var station_backdrop: StationBackdrop
var screen := ""
var shift: ShiftScreen
var story_scene: ChapterScene
var _scene_previous_music := ""
var _scene_previous_focus: Control
var mission := 0
var is_endless := false
var attempts: Dictionary[int, int] = {}
var shop_group := 0
var selection := ""
var map_chapter := -1
var last_epoch := 0
var conversation: Conversation
var _conversation_focus: Control
var _conversation_lines: Array
var _conversation_step: int
var _shop_notice := ""
var _key_target := -1
var _key_prompt: Label
var _key_buttons: Array[Button] = []
var _back_action := Callable()
var _pause_reasons: Dictionary[StringName, bool] = {}


func _set_pause_reason(reason: StringName, active: bool) -> void:
	if active:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)
	if is_inside_tree():
		get_tree().paused = not _pause_reasons.is_empty()


func _ready() -> void:
	campaign = Operations.new()
	story = ValleyStory.new()
	var test_profile := "--isolated-profile" in OS.get_cmdline_user_args()
	save = DispatchSave.new("user://dispatch-trial.save" if test_profile else "user://dispatch.save")
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	_apply_language()
	_resize_layout()
	_apply_theme()
	sound = YardAudio.new()
	add_child(sound)
	sound.mix(save.state["settings"])
	ads = YardAds.new()
	add_child(ads)
	ads.pause_requested.connect(func(active: bool) -> void: _set_pause_reason(&"ad", active))
	ads.mute_requested.connect(func(muted: bool) -> void: sound.set_mute_reason(&"ad", muted))
	ads.portal_mute_changed.connect(func(muted: bool) -> void: sound.set_mute_reason(&"portal", muted))
	if CrazyGamesProvider.eligible():
		var portal := CrazyGamesProvider.new()
		ads.configure(save, portal)
		portal.connect_sdk()
	else:
		ads.configure(save)
	backdrop = TextureRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.texture = COVER
	add_child(backdrop)
	station_backdrop = StationBackdrop.new()
	station_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(station_backdrop)
	pages = MarginContainer.new()
	pages.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		pages.add_theme_constant_override("margin_" + side, 26 if side in ["left", "right"] else 19)
	add_child(pages)
	_resize_layout()
	_home()
	get_window().size_changed.connect(_resize_layout)


func _home() -> void:
	_begin("home", true)
	sound.play_music("menu")
	var masthead := HBoxContainer.new()
	var station_sign := PanelContainer.new()
	station_sign.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#2d201ee8"), Color("#b98858"), 7, 9, 3))
	page.add_child(station_sign)
	station_sign.add_child(masthead)
	masthead.add_child(DeskStyle.mark(34 if DeskStyle.compact else 43))
	var railway := DeskStyle.label(Strap.ui("ui.valley_masthead"), _scaled(15), DeskStyle.GOLD)
	railway.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	masthead.add_child(railway)
	DeskStyle.fit_line(railway, _scaled(15), 13)
	masthead.add_child(_money(save.coins(), 21, false, true))
	_home_button(masthead, "ui.settings", "settings", _settings)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 15 if DeskStyle.compact else 32)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 402 if DeskStyle.compact else 442
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var short_title: bool = DeskStyle.compact and (Strap.locale != "en" or save.state["settings"]["text_scale"] > 1.0)
	column.add_theme_constant_override("separation", 4 if short_title else (8 if DeskStyle.compact else 10))
	body.add_child(column)
	var title_copy := Strap.ui("ui.title_logo")
	if short_title:
		title_copy = title_copy.replace("\n", " ")
	var title := DeskStyle.label(title_copy, 36 if short_title else (54 if DeskStyle.compact else 74), DeskStyle.PALE, true)
	title.add_theme_constant_override("line_spacing", -8 if DeskStyle.compact else -10)
	title.add_theme_color_override("font_shadow_color", Color("#190c12"))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 4)
	column.add_child(title)
	var tagline := DeskStyle.label(Strap.ui("ui.title_tagline"), _scaled(16 if DeskStyle.compact else 21), DeskStyle.GOLD)
	column.add_child(tagline)
	column.add_child(RailwayRule.new())
	var next := save.next_mission()
	var has_progress: bool = not save.state["missions"].is_empty()
	var destination := Strap.yard(campaign.missions[next], "title")
	var resume := _home_button(column, "ui.continue" if has_progress else "ui.begin_story", "board", _start.bind(next, false), destination)
	resume.name = "BoardNextShift"
	var utilities := GridContainer.new()
	if DeskStyle.compact:
		utilities.add_theme_constant_override("v_separation", 8)
	utilities.columns = 3 if DeskStyle.compact and not short_title else 2
	column.add_child(utilities)
	_home_button(utilities, "ui.story_campaign", "story", _route_map)
	var endless_button := _home_button(utilities, "ui.endless_mode", "endless", _endless_map)
	if next < 2:
		endless_button.lock(Strap.ui("ui.clear_the_first_two_story_shifts_to_unlock"))
	for article: Array in [["ui.train_garage", "garage", _shop.bind(true)], ["ui.cosmetic_shop", "shop", _shop.bind(false)],
		["ui.achievements", "achievements", _commendations], ["ui.credits", "credits", _credits]]:
		_home_button(utilities, article[0], article[1], article[2])
	_save_notice(column)
	_flex(body)
	resume.grab_focus()


func _home_button(parent: Container, key: String, glyph: String, action: Callable, service := "") -> RailMenuButton:
	var button := RailMenuButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if parent is GridContainer else Control.SIZE_FILL
	parent.add_child(button)
	button.configure(Strap.ui(key), glyph, action, service, save.state["settings"]["text_scale"])
	return button


func _route_map(chapter_index := -1) -> void:
	_begin("map")
	_header("ui.story_campaign", _home)
	if DispatchBoard.use_diorama():
		_campaign_journey(chapter_index)
		return
	var route := HBoxContainer.new()
	page.add_child(route)
	for chapter in range(6):
		var marker := DeskStyle.label(Strap.ui("region.%d.place" % (chapter + 1)), 16,
			Color.html(DeskStyle.ACCENTS[chapter]))
		marker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		route.add_child(marker)
	route.add_child(DeskStyle.button(Strap.ui("ui.journal"), _journal))
	if save.mission_stars(47) > 0:
		route.add_child(DeskStyle.button(Strap.ui("ui.replay_finale"), _show_finale))
	var content := _scroll(page)
	var cards := GridContainer.new()
	cards.columns = 2 if size.x < 1100 else 3
	content.add_child(cards)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var next := save.next_mission()
	for chapter in range(6):
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards.add_child(panel)
		var list := VBoxContainer.new()
		panel.add_child(list)
		var tint := Color.html(DeskStyle.ACCENTS[chapter])
		panel.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#332733"), tint.darkened(0.28), 8, 8, 9))
		list.add_child(DeskStyle.label(Strap.ui("region.%d.place" % (chapter + 1)).to_upper(), 13, tint))
		list.add_child(DeskStyle.wrapped(Strap.ui("region.%d.title" % (chapter + 1)), 23, DeskStyle.PALE))
		for slot in range(8):
			var id := chapter * 8 + slot
			var button := ShiftPass.new()
			list.add_child(button)
			button.configure(Strap.yard(campaign.missions[id], "title"), id + 1, save.mission_stars(id), id <= next,
				id == next, tint, _start.bind(id, false), save.state["settings"]["text_scale"])


func _campaign_journey(chapter_index: int) -> void:
	var next := save.next_mission()
	var next_chapter := next / Operations.SHIFTS_PER_CHAPTER
	var current := next_chapter if chapter_index < 0 else chapter_index
	map_chapter = current
	var content := _scroll(page)
	var map := CampaignJourney.new()
	map.current = current
	map.frontier = next_chapter
	map.chapter_selected.connect(_route_map)
	content.add_child(map)
	var platform := PanelContainer.new()
	var tint := Color(DeskStyle.ACCENTS[current])
	station_backdrop.set_room("map", tint)
	platform.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#2f2430"), tint.darkened(0.15), 8, 10, 9))
	content.add_child(platform)
	var ticket_table := VBoxContainer.new()
	platform.add_child(ticket_table)
	var chapter := HBoxContainer.new()
	ticket_table.add_child(chapter)
	var heading := DeskStyle.wrapped(Strap.ui("region.%d.title" % (current + 1)), 23 if DeskStyle.compact else 30,
		Color(DeskStyle.ACCENTS[current]))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapter.add_child(heading)
	chapter.add_child(DeskStyle.button(Strap.ui("ui.journal"), _journal))
	if save.mission_stars(47) > 0:
		chapter.add_child(DeskStyle.button(Strap.ui("ui.replay_finale"), _show_finale))
	var rail := RailwayRule.new()
	rail.tint = tint
	ticket_table.add_child(rail)
	var stages := GridContainer.new()
	stages.columns = 2 if DeskStyle.compact else (3 if save.state["settings"]["text_scale"] > 1.0 else 4)
	stages.add_theme_constant_override("h_separation", 8)
	stages.add_theme_constant_override("v_separation", 8)
	ticket_table.add_child(stages)
	for slot in Operations.SHIFTS_PER_CHAPTER:
		var index := current * Operations.SHIFTS_PER_CHAPTER + slot
		var title := Strap.yard(campaign.missions[index], "title")
		var run := ShiftPass.new()
		stages.add_child(run)
		run.configure(title, index + 1, save.mission_stars(index), index <= next, index == next, tint,
			_start.bind(index, false), save.state["settings"]["text_scale"])
	var rewards := PackedStringArray()
	for id: String in RailCatalog.AWARDS:
		if RailCatalog.AWARDS[id] == current + 1:
			rewards.append(Strap.ui(RailCatalog.item(id)["name"]))
	if not rewards.is_empty():
		var label := Strap.ui("ui.chapter_rewards").format({"items": " · ".join(rewards)})
		ticket_table.add_child(DeskStyle.wrapped(label, 14, DeskStyle.BRASS))


func _endless_map() -> void:
	_begin("endless")
	_header("ui.endless_mode", _home)
	var list := _scroll(page)
	var routes := GridContainer.new()
	routes.columns = 2 if DeskStyle.compact else 3
	routes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(routes)
	for index in range(5):
		var definition := Operations.endless_map(index)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tint := Color(DeskStyle.ACCENTS[int(definition["region"])])
		card.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#293344").lerp(tint, 0.13), tint.darkened(0.20), 8, 9, 8))
		routes.add_child(card)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 6)
		card.add_child(stack)
		var view := Postcard.new()
		view.configure(int(definition["region"]), 78.0 if DeskStyle.compact else 157.0)
		stack.add_child(view)
		var unlock := [2, 8, 16, 24, 40][index] as int
		_add_endless_option(stack, Strap.yard(definition, "title"), index, unlock)
		if index == Operations.FESTIVAL_MAP and save.mission_stars(47) > 0:
			var celebration := PanelContainer.new()
			celebration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			celebration.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#4b302a"), DeskStyle.BRASS, 8, 9, 8))
			routes.add_child(celebration)
			var booth := VBoxContainer.new()
			celebration.add_child(booth)
			var reunion := Postcard.new()
			reunion.configure(5, 78.0 if DeskStyle.compact else 157.0)
			booth.add_child(reunion)
			_add_endless_option(booth, Strap.ui("ui.reopening_festival"), index, 0, true)


func _add_endless_option(parent: VBoxContainer, title: String, index: int, unlock: int, festival := false) -> void:
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 4)
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(copy)
	var heading := DeskStyle.label(title, _scaled(21 if DeskStyle.compact else 26), DeskStyle.PALE, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.tooltip_text = title
	copy.add_child(heading)
	var playable := save.next_mission() >= unlock
	var record := save.endless_record(index, festival)
	var status := Strap.ui("ui.endless_record").format({"points": Strap.count("count.points", record.get("score", 0)),
		"deliveries": Strap.count("count.deliveries", record.get("deliveries", 0)),
		"time": Strap.ui("ui.short_seconds") % Strap.number(int(record.get("time", 0))),
		"streak": Strap.number(record.get("streak", 0))})
	if not playable:
		status = Strap.ui("ui.unlock_by_clearing_story_shift_d") % Strap.number(unlock)
	elif festival:
		copy.add_child(DeskStyle.wrapped(Strap.ui("ui.festival_conditions"), 15, DeskStyle.BRASS))
	copy.add_child(DeskStyle.wrapped(status, 15, DeskStyle.MIST))
	var launch := DeskStyle.button(Strap.ui("ui.begin_dispatch"), _start.bind(index, true, festival), playable)
	launch.disabled = not playable
	launch.tooltip_text = status if not playable else title
	parent.add_child(launch)


func _start(index: int, endless_mode: bool, festival := false, retry := false) -> void:
	if festival and (not endless_mode or index != Operations.FESTIVAL_MAP or save.mission_stars(47) == 0):
		return
	ads.gameplay(false)
	sound.set_pressure(false)
	_begin("shift")
	mission = index
	is_endless = endless_mode
	var definition := Operations.endless_map(index, festival) if endless_mode else campaign.missions[index]
	var lines := [] if endless_mode or retry else story.section(index, "intro")
	var outro := [] if endless_mode else story.section(index, "outro")
	station_backdrop.set_room("shift", Color(DeskStyle.ACCENTS[int(definition["region"])]))
	shift = ShiftScreen.new()
	shift.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(shift)
	shift.return_requested.connect(_exit_shift)
	shift.restart_requested.connect(_start.bind(index, endless_mode, festival, true))
	shift.completed.connect(_results)
	shift.dispatch_active.connect(ads.gameplay)
	shift.configure(definition, save, lines, sound, endless_mode, attempts.get(index, 0), outro)


func _exit_shift() -> void:
	ads.gameplay(false)
	sound.set_pressure(false)
	if shift.stage == "closing_moment":
		shift.close_moment()
		return
	if is_endless:
		if shift.model.deliveries > 0:
			_results(shift.model)
		else:
			_endless_map()
	else:
		_route_map()


func _save_notice(container: Container) -> void:
	if not save.warning:
		return
	var key := "ui.save_storage_needs_attention_recovered_progress_is_shown"
	if save.read_only:
		key = "ui.save_newer_version"
	elif save.warnings.has(&"write"):
		key = "ui.save_write_failed"
	elif save.warnings.has(&"unreadable"):
		key = "ui.save_unreadable"
	container.add_child(DeskStyle.wrapped(Strap.ui(key), _scaled(15), DeskStyle.GOLD))


func _results(result: RailDispatch) -> void:
	ads.gameplay(false)
	var index := mission
	var continuous := is_endless
	var festival: bool = result.data.get("festival", false)
	var success := result.won or continuous
	var chapter_end := success and not continuous and (index + 1) % Operations.SHIFTS_PER_CHAPTER == 0
	var chapter_index := index / Operations.SHIFTS_PER_CHAPTER
	var first_clear := save.mission_stars(index) == 0
	var clean := result.optional_complete()
	var old_unlocks: Array = save.state["owned"].duplicate()
	var achievements_before: int = save.state["achievements"].size()
	var stars := result.stars()
	var reward := 0
	if continuous:
		reward = save.settle_endless(index, result)
	elif success:
		reward = save.settle(index, result)
		attempts.erase(index)
	else:
		attempts[index] = attempts.get(index, 0) + 1
	var chapter_saved := chapter_end and save.mission_stars(index) > 0
	var completed_story := chapter_saved and chapter_index == Operations.FINAL_CHAPTER
	var show_clue := chapter_saved and first_clear and not completed_story
	var setpiece: StringName = result.data.get("setpiece", &"")
	var outcome_title: String = Strap.ui("ui.shift_complete" if result.won else FAILURES.get(result.reason, ["ui.shift_ended"])[0])
	var showed_outcome := shift != null and shift.show_closing_moment(outcome_title)
	if showed_outcome:
		var finishing_shift := shift
		await finishing_shift.closing_moment_finished
		if shift != finishing_shift:
			return
	_begin("results")
	if not show_clue and not showed_outcome:
		if save.state["achievements"].size() > achievements_before:
			sound.effect("commendation")
		else:
			sound.effect("clear" if success else "retry")
	var back := _endless_map if continuous else _route_map
	_header("ui.shift_report", back)
	var composition := HBoxContainer.new()
	composition.size_flags_vertical = Control.SIZE_EXPAND_FILL
	composition.add_theme_constant_override("separation", 12)
	page.add_child(composition)
	var result_panel := PanelContainer.new()
	result_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_panel.size_flags_stretch_ratio = 1.35
	var result_rim := DeskStyle.BRASS if success else DeskStyle.DANGER
	var report_style := DeskStyle.fitting(Color("#3b2529"), result_rim, 10, 16, 12)
	report_style.border_width_top = 3
	result_panel.add_theme_stylebox_override("panel", report_style)
	composition.add_child(result_panel)
	var sheet := _scroll(result_panel)
	sheet.add_theme_constant_override("separation", 5 if DeskStyle.compact else 10)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.alignment = BoxContainer.ALIGNMENT_CENTER
	var destination := Strap.ui("ui.reopening_festival") if festival else Strap.yard(result.data, "title")
	sheet.add_child(DeskStyle.wrapped(destination, _scaled(13 if DeskStyle.compact else 15), DeskStyle.MIST))
	var heading: String = Strap.ui("ui.shift_complete" if success else FAILURES.get(result.reason, ["ui.shift_ended"])[0])
	if continuous:
		heading = Strap.ui("ui.reopening_festival" if festival else "ui.endless_shift")
	var receipt_heading := HBoxContainer.new()
	receipt_heading.add_child(Icons.stamp("medal" if success else "report", 33 if DeskStyle.compact else 48))
	var receipt_title := DeskStyle.label(heading, _scaled(23 if DeskStyle.compact else 34),
		DeskStyle.GOLD if success else DeskStyle.DANGER, true)
	receipt_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	receipt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	receipt_heading.add_child(receipt_title)
	sheet.add_child(receipt_heading)
	if stars > 0:
		var rating := RatingStars.new()
		rating.value = stars
		rating.tooltip_text = Strap.ui("ui.d_of_3_stars") % [Strap.number(stars), Strap.number(3)]
		rating.accessibility_name = rating.tooltip_text
		sheet.add_child(rating)
	var report_rule := RailwayRule.new()
	report_rule.tint = result_rim
	sheet.add_child(report_rule)
	sheet.add_child(_result_metrics(result, reward))
	_save_notice(sheet)
	if continuous:
		sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.endless_details").format({
			"streak": Strap.number(result.best_streak), "fast": Strap.number(result.timed_deliveries),
			"efficient": Strap.number(result.efficient_deliveries)}), 16, DeskStyle.MIST))
	if not success or (continuous and FAILURES.has(result.reason)):
		if continuous:
			sheet.add_child(DeskStyle.wrapped(Strap.ui(FAILURES[result.reason][0]), 17, DeskStyle.DANGER))
		var fix: String = FAILURES.get(result.reason, ["", "ui.review_the_departure_board_and_try_again"])[1]
		sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.service_s_s") % [Strap.number(int(result.failed_service), 2), Strap.ui(fix)], 17, DeskStyle.MIST))
		if result.reason == &"wrong_station" and not result.failed_stop.is_empty():
			var mismatch := Strap.ui("ui.station_mismatch").format({"actual": Strap.station(result.data, result.failed_stop),
				"expected": Strap.station(result.data, result.expected_stop)})
			sheet.add_child(DeskStyle.wrapped(mismatch, 17, DeskStyle.PALE))
		if result.failure_point.is_finite():
			var location := FailureMap.new(result.graph, result.failure_point)
			location.name = "FailureTrackDiagram"
			location.accessibility_name = Strap.ui("ui.failure_map")
			sheet.add_child(location)
	elif not continuous:
		sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.mastery_challenge_complete" if clean else "ui.mastery_challenge_available_on_replay"), _scaled(15), DeskStyle.MIST))
		sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.result_holding").format({
			"time": Strap.count("count.seconds", ceili(result.total_delay)),
			"brakes": Strap.number(result.emergency_uses)}), 15, DeskStyle.MIST))
		if result.data.has("delivery_receipt"):
			sheet.add_child(DeskStyle.wrapped(Operations.delivery_receipt(result.data), 16, DeskStyle.PALE))
		if setpiece == &"orchard":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.peaches_safe" if clean else "ui.peaches_bruised"), 17, DeskStyle.PALE))
		elif setpiece == &"ivy" and result.restored.has("H/U"):
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.ivy_clock_clue"), 17, DeskStyle.PALE))
		elif setpiece == &"cloud_mail":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.mountain_mail_result").format(
				{"done": Strap.number(result.route_goals_met.size()), "total": Strap.number(int(result.data["target"]))}),
				17, DeskStyle.PALE))
		elif setpiece == &"brassbell_clock":
			var on_clock := result.time <= float(result.data["mastery_clock"])
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.clock_met" if on_clock else "ui.clock_missed"), 17, DeskStyle.PALE))
		elif setpiece == &"slate_inspection" or setpiece == &"slate_challenge":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.slate_safety_report").format(
				{"arrivals": Strap.number(result.deliveries), "brakes": Strap.number(result.emergency_uses)}), 17, DeskStyle.PALE))
		elif setpiece == &"brassbell_archive" and result.archive_revealed:
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.archive_stamp"), 17, DeskStyle.PALE))
		elif setpiece == &"storm_clinic":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.medicine_arrived"), 17, DeskStyle.PALE))
		elif setpiece == &"storm_fire":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.workshop_safe"), 17, DeskStyle.PALE))
		elif setpiece == &"storm_runaway":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.runaway_secured"), 17, DeskStyle.PALE))
		elif setpiece == &"storm_school":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.school_reunion"), 17, DeskStyle.PALE))
		elif setpiece == &"storm_crossing":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.survey_arrived"), 17, DeskStyle.PALE))
		elif setpiece == &"heartline_inspection":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.heartline_approved"), 17, DeskStyle.PALE))
		elif setpiece == &"heartline_reunion":
			sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.heartline_reunited"), 17, DeskStyle.PALE))
		if result.data.has("shift_feature") and not result.feature_visits.is_empty():
			var message := ShiftFeatures.copy(result.data, "detour" if result.feature_detour_complete else "done")
			sheet.add_child(DeskStyle.wrapped(message, _scaled(16), DeskStyle.GOLD))
		for item_id: String in save.state["owned"]:
			if item_id not in old_unlocks:
				sheet.add_child(DeskStyle.wrapped(Strap.ui("ui.unlocked_s") % Strap.ui(RailCatalog.item(item_id)["name"]), _scaled(15), DeskStyle.BRASS))
	var regional_card := PanelContainer.new()
	regional_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regional_card.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#31262e"), result_rim.darkened(0.24), 8, 9, 7))
	composition.add_child(regional_card)
	var regional_copy := VBoxContainer.new()
	regional_copy.add_theme_constant_override("separation", 5)
	regional_card.add_child(regional_copy)
	var region: int = result.data["region"]
	station_backdrop.set_room("results", Color(DeskStyle.ACCENTS[region]))
	var regional_name := DeskStyle.label(Strap.ui("region.%d.place" % (region + 1)), _scaled(18), DeskStyle.BRASS, true)
	regional_copy.add_child(regional_name)
	var view := Postcard.new()
	view.configure(region, 104.0 if DeskStyle.compact else 224.0)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var has_preview := success and not continuous and index >= 3 and index + 2 in ShiftFeatures.NEXT_DEPARTURES
	if not has_preview or not DeskStyle.compact:
		regional_copy.add_child(view)
	var nav := HFlowContainer.new()
	page.add_child(nav)
	var retry := DeskStyle.button(Strap.ui("ui.retry"), _start.bind(index, continuous, festival, true), not success)
	nav.add_child(retry)
	var primary: Button = retry
	if not continuous and success and index < 47:
		primary = DeskStyle.button(Strap.ui("ui.next_mission"), _start.bind(index + 1, false), true)
		nav.add_child(primary)
	primary.grab_focus()
	if completed_story:
		nav.add_child(DeskStyle.button(Strap.ui("ui.credits"), _credits, true))
		nav.add_child(DeskStyle.button(Strap.ui("ui.replay_finale"), _show_finale))
	elif chapter_saved:
		nav.add_child(DeskStyle.button(Strap.ui("ui.replay_chapter_scene"), _show_chapter.bind(chapter_index)))
	nav.add_child(DeskStyle.button(Strap.ui("ui.main_menu"), _home))
	if success and (continuous or index < 47) and ads.available():
		var reward_button := DeskStyle.button(Strap.ui("ui.optional_ad_20_rail_coins"), Callable())
		nav.add_child(reward_button)
		reward_button.pressed.connect(func() -> void:
			if not ads.request_reward():
				reward_button.disabled = true)
		ads.settled.connect(func(credited: bool) -> void:
			if is_instance_valid(reward_button):
				reward_button.text = Strap.ui("ui.20_rail_coins_earned" if credited else "ui.ad_unavailable")
				reward_button.disabled = true, CONNECT_ONE_SHOT)
	if success and not continuous:
		var dialog := _scroll(regional_copy)
		if has_preview:
			_next_departure(dialog, campaign.missions[index + 1], primary)
			if DeskStyle.compact:
				dialog.add_child(view)
		if setpiece == &"postbag":
			var photo := ValleyStory.portrait_view(168)
			photo.custom_minimum_size.x = 0
			photo.texture = load("res://art/chapter_01.jpg") as Texture2D
			dialog.add_child(DeskStyle.label(Strap.ui("ui.postbag_photo"), 18, DeskStyle.BRASS))
			dialog.add_child(photo)
		var heard_during_shift := setpiece in [&"heartline_reunion", &"heartline_midnight"]
		_dialogue(dialog, story.section(index, "outro"), not chapter_saved and not heard_during_shift, destination)
	elif not success and setpiece == &"mixup" and result.reason == &"wrong_station":
		_dialogue(_scroll(regional_copy), story.section(index, "intro").slice(0, 1), true, destination)
	if completed_story:
		_show_finale()
	elif show_clue:
		_show_chapter(chapter_index)


func _next_departure(parent: VBoxContainer, definition: Dictionary, action: Button) -> void:
	var teaser := ShiftFeatures.copy(definition, "next")
	var destination := Strap.yard(definition, "title")
	action.tooltip_text = destination + "\n" + teaser
	var ticket := PanelContainer.new()
	ticket.name = "NextDeparture"
	ticket.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#49313e"), Color("#c99375"), 5, 9, 6))
	parent.add_child(ticket)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	ticket.add_child(column)
	column.add_child(DeskStyle.label(Strap.ui("ui.feature_next_departure"), _scaled(13), DeskStyle.BRASS))
	var title := DeskStyle.label(destination, _scaled(18), DeskStyle.PALE, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	column.add_child(DeskStyle.wrapped(teaser, _scaled(14), DeskStyle.MIST))


func _result_metrics(result: RailDispatch, reward: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "ShiftMetrics"
	grid.columns = 4 if DeskStyle.compact else 2
	if DeskStyle.compact:
		grid.add_theme_constant_override("h_separation", 5)
	var scale: float = save.state["settings"]["text_scale"]
	for metric in [
		["ui.metric_deliveries", Strap.number(result.deliveries), DeskStyle.PALE],
		["ui.metric_on_time", Strap.number(result.on_time), DeskStyle.MOSS],
		["ui.metric_score", Strap.number(result.score), DeskStyle.PALE],
		["ui.metric_coins", ("+" if reward > 0 else "") + Strap.number(reward), DeskStyle.GOLD],
	]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y = 50 if DeskStyle.compact else 77
		card.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#513738"), Color("#a07661"), 5, 7 if DeskStyle.compact else 11, 5))
		grid.add_child(card)
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 0)
		card.add_child(column)
		if metric[0] == "ui.metric_coins":
			column.add_child(_money(reward, roundi((21 if DeskStyle.compact else 27) * scale), true))
		else:
			column.add_child(DeskStyle.label(metric[1], roundi((21 if DeskStyle.compact else 27) * scale), metric[2], true))
		column.add_child(DeskStyle.wrapped(Strap.ui(metric[0]), roundi(13.0 * scale), DeskStyle.MIST))
	return grid


func _show_finale() -> void:
	_show_chapter(Operations.FINAL_CHAPTER)


func _show_chapter(chapter: int) -> void:
	var final_shift := Operations.chapter_final_mission(chapter)
	if is_instance_valid(story_scene) or save.mission_stars(final_shift) == 0:
		return
	_skip_voice()
	_scene_previous_music = sound.previous_music
	_scene_previous_focus = get_viewport().gui_get_focus_owner()
	sound.play_music("ending" if chapter == Operations.FINAL_CHAPTER else str(chapter + 1))
	page.hide()
	story_scene = ChapterScene.new()
	var return_key := "ui.story_campaign"
	if screen == "results":
		return_key = "ui.shift_report"
	elif screen == "journal":
		return_key = "ui.journal"
	story_scene.configure(chapter, story.section(final_shift, "outro"), sound, save.state["settings"], Strap.ui(return_key))
	story_scene.dismissed.connect(_close_story_scene)
	add_child(story_scene)


func _close_story_scene() -> void:
	if not is_instance_valid(story_scene):
		return
	story_scene.hide()
	story_scene.queue_free()
	story_scene = null
	page.show()
	if is_instance_valid(_scene_previous_focus) and _scene_previous_focus.is_visible_in_tree():
		_scene_previous_focus.grab_focus()
	_scene_previous_focus = null
	if screen == "map":
		sound.play_music("menu")
	elif screen == "journal":
		sound.play_music(_scene_previous_music)


func _dialogue(parent: Control, lines: Array, autoplay: bool, title: String, always_text := false) -> void:
	if lines.is_empty():
		return
	var history := HBoxContainer.new()
	history.add_theme_constant_override("separation", 3)
	parent.add_child(history)
	for character in Conversation.participants(lines):
		var face := ValleyStory.portrait_view(32 if DeskStyle.compact else 39)
		face.texture = ValleyStory.portrait(character)
		history.add_child(face)
	var replay := Icons.decorate(DeskStyle.button(Strap.ui("ui.replay_conversation"),
		_show_conversation.bind(lines, title, always_text)), "play")
	replay.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history.add_child(replay)
	if autoplay:
		_show_conversation(lines, title, always_text)


func _show_conversation(lines: Array, title: String, always_text: bool) -> void:
	_skip_voice()
	_conversation_focus = get_viewport().gui_get_focus_owner()
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_conversation_lines = lines
	_conversation_step = 0
	conversation = Conversation.new()
	conversation.configure(title, Conversation.participants(lines), save.state["settings"], true,
		_advance_conversation, _skip_voice, Strap.ui("ui.skip"), always_text)
	conversation.hide()
	add_child(conversation)
	_advance_conversation()


func _advance_conversation() -> void:
	last_epoch += 1
	if _conversation_step >= _conversation_lines.size():
		_skip_voice()
		return
	var entry: Dictionary = _conversation_lines[_conversation_step]
	_conversation_step += 1
	conversation.show_line(entry, _conversation_step, _conversation_lines.size(), Strap.ui("ui.continue"))
	var duration := sound.say(ValleyStory.voice(entry, save.state["settings"]["voice_lang"]))
	if _conversation_step == _conversation_lines.size() or conversation.manual_advance:
		return
	var epoch := last_epoch
	var reading_time := maxf(2.6, conversation.line_label.text.length() / 21.0)
	get_tree().create_timer(maxf(reading_time, duration + 0.32), false).timeout.connect(func() -> void:
		if epoch == last_epoch and is_instance_valid(conversation):
			_advance_conversation(), CONNECT_ONE_SHOT)


func _skip_voice() -> void:
	last_epoch += 1
	sound.hush()
	if not is_instance_valid(conversation):
		return
	conversation.hide()
	conversation.queue_free()
	conversation = null
	_conversation_lines = []
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(_conversation_focus) and _conversation_focus.is_visible_in_tree():
		_conversation_focus.grab_focus()
	_conversation_focus = null


func _journal() -> void:
	_begin("journal")
	_header("ui.journal", _route_map)
	var spread := HBoxContainer.new()
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(spread)
	var index_card := _section(spread, "ui.chapter_scenes", Color("#966f47"))
	var notes := _section(spread, "ui.journal_entries", Color("#a17d90"))
	notes.get_parent().size_flags_stretch_ratio = 1.9
	var list := _scroll(notes)
	var clues := _scroll(index_card)
	for chapter in range(Operations.FINAL_CHAPTER + 1):
		if save.mission_stars(Operations.chapter_final_mission(chapter)) == 0:
			continue
		var title := Strap.ui("ui.replay_finale") if chapter == Operations.FINAL_CHAPTER else ChapterScene.clue_title(chapter)
		var index_ticket := ShiftPass.new()
		clues.add_child(index_ticket)
		index_ticket.configure(title, chapter + 1, 0, true, false,
			Color(DeskStyle.ACCENTS[chapter]), _show_chapter.bind(chapter), save.state["settings"]["text_scale"])
	if clues.get_child_count() == 0:
		clues.add_child(DeskStyle.wrapped(Strap.ui("ui.journal_chapter_scenes_unlock"), _scaled(15), DeskStyle.MIST))
	var image := Postcard.new()
	image.configure(save.next_mission() / Operations.SHIFTS_PER_CHAPTER, 75.0 if DeskStyle.compact else 168.0)
	index_card.add_child(image)
	if save.state["missions"].is_empty():
		list.add_child(DeskStyle.wrapped(Strap.ui("ui.journal_first_entry"), _scaled(18)))
		list.add_child(DeskStyle.button(Strap.ui("ui.story_campaign"), _route_map, true))
	for index in range(campaign.missions.size() - 1, -1, -1):
		if save.mission_stars(index) == 0:
			continue
		var passage := PanelContainer.new()
		passage.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#47323c"), Color("#947167"), 7, 10, 8))
		list.add_child(passage)
		var entry := VBoxContainer.new()
		passage.add_child(entry)
		var title := DeskStyle.label(Strap.yard(campaign.missions[index], "title"), _scaled(22), DeskStyle.GOLD, true)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		entry.add_child(title)
		_dialogue(entry, story.section(index, "intro") + story.section(index, "outro"), false,
			Strap.yard(campaign.missions[index], "title"), true)


func _shop(garage: bool) -> void:
	_begin("garage" if garage else "shop")
	_header("ui.train_garage" if garage else "ui.cosmetic_shop", _home)
	var columns := HBoxContainer.new()
	columns.name = "WorkshopSplit"
	columns.add_theme_constant_override("separation", 16 if not DeskStyle.compact else 10)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)

	var display := PanelContainer.new()
	display.name = "Showroom"
	display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display.size_flags_stretch_ratio = 1.64
	display.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#34251f"), Color("#c08e64"), 8, 7, 7))
	columns.add_child(display)
	var stage_box := VBoxContainer.new()
	stage_box.add_theme_constant_override("separation", 5)
	display.add_child(stage_box)
	var stage_header := HBoxContainer.new()
	stage_box.add_child(stage_header)
	var stage_mark := CatalogEmblem.new()
	stage_mark.configure(0, DeskStyle.BRASS, Vector2(34, 34))
	stage_header.add_child(stage_mark)
	var narrow := DeskStyle.compact and get_viewport_rect().size.x < 990
	var stage_copy := DeskStyle.label(Strap.ui("ui.workshop_compact" if narrow else "ui.workshop"), _scaled(19), DeskStyle.PALE, true)
	stage_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_header.add_child(stage_copy)
	DeskStyle.fit_line(stage_copy, _scaled(19), 15)
	var stage_tag := DeskStyle.label("", _scaled(14), DeskStyle.BRASS)
	stage_tag.name = "PreviewTitle"
	stage_tag.custom_minimum_size.x = 85
	stage_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stage_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_tag.size_flags_stretch_ratio = 1.65
	stage_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if is_layout_rtl() else HORIZONTAL_ALIGNMENT_RIGHT
	stage_header.add_child(stage_tag)
	var use_diorama := DispatchBoard.use_diorama()
	var preview: Control = GaragePreview3D.new() if use_diorama else CosmeticPreview.new()
	preview.name = "WorkshopPreview"
	if use_diorama:
		preview.equipped = save.appearance()
		preview.motion = save.state["settings"]["motion"]
		preview.resolution_scale = save.state["settings"]["resolution_scale"]
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_box.add_child(preview)
	if use_diorama:
		if DeskStyle.compact:
			preview.custom_minimum_size.y = 112
		var show_starter := garage and shop_group == 0
		_showroom_controls(stage_box, preview, show_starter and DeskStyle.compact)
		if show_starter and not DeskStyle.compact:
			var starter := DeskStyle.button(Strap.ui("ui.starter_parts"), _open_engine_parts.bind("", garage))
			starter.custom_minimum_size.y = 37
			stage_box.add_child(starter)

	var browser := PanelContainer.new()
	browser.name = "Catalog"
	browser.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#38272c"), Color("#a87763"), 8, 10, 8))
	columns.add_child(browser)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5 if DeskStyle.compact else 6)
	browser.add_child(stack)
	var tabs := GridContainer.new()
	tabs.columns = 3
	tabs.add_theme_constant_override("h_separation", 5)
	tabs.add_theme_constant_override("v_separation", 5)
	stack.add_child(tabs)
	for index in RailCatalog.GROUPS.size():
		var caption := Strap.ui(RailCatalog.GROUPS[index])
		var short_caption := Strap.ui("ui.catalog_group_%d" % index)
		var category := DeskStyle.button(short_caption, _choose_category.bind(index, garage), index == shop_group)
		category.tooltip_text = caption
		category.accessibility_name = caption
		category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		category.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		category.custom_minimum_size.y = 42 if DeskStyle.compact else 40
		category.add_theme_font_size_override("font_size", _scaled(13))
		category.icon = CATEGORY_ART[index]
		category.add_theme_constant_override("icon_max_width", 18)
		category.add_theme_color_override("icon_normal_color", DeskStyle.INK if index == shop_group else DeskStyle.BRASS)
		category.add_theme_color_override("icon_hover_color", DeskStyle.INK if index == shop_group else DeskStyle.GOLD)
		tabs.add_child(category)
	var catalog := _scroll(stack)
	catalog.name = "ProductList"
	catalog.add_theme_constant_override("separation", 5)
	var product_scroll := catalog.get_parent() as ScrollContainer
	product_scroll.name = "CatalogScroll"
	product_scroll.custom_minimum_size.y = 100 if DeskStyle.compact else 114
	var collection := RailCatalog.group_items(shop_group)
	var ordered: Array[Dictionary] = []
	for item: Dictionary in collection:
		if save.owns(item["id"]):
			ordered.append(item)
	for item: Dictionary in collection:
		if not save.owns(item["id"]):
			ordered.append(item)
	var chosen := RailCatalog.item(selection)
	if chosen.is_empty() or chosen["group"] != shop_group:
		var equipped_id: String = save.state["equipped"].get(str(shop_group), "")
		selection = equipped_id if not equipped_id.is_empty() else ordered[0]["id"]
	for item: Dictionary in ordered:
		catalog.add_child(_cosmetic_card(item, garage))
	var details := PanelContainer.new()
	details.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#261e29"), Color("#8e6e75"), 7, 10, 5 if DeskStyle.compact else 8))
	stack.add_child(details)
	var actions := VBoxContainer.new()
	actions.name = "CosmeticActions"
	actions.add_theme_constant_override("separation", 4)
	details.add_child(actions)
	_refresh_workshop(garage)
	var selected_card := catalog.get_node("Cosmetic_" + selection) as Button
	var focus_selected := func() -> void:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(selected_card) and selected_card.is_inside_tree():
			selected_card.grab_focus()
			product_scroll.ensure_control_visible(selected_card)
	focus_selected.call_deferred()


func _cosmetic_card(item: Dictionary, garage: bool) -> Button:
	var id: String = item["id"]
	var card := Button.new()
	card.name = "Cosmetic_" + id
	card.toggle_mode = true
	card.custom_minimum_size.y = 51 if DeskStyle.compact else 62
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.pressed.connect(_select_item.bind(id, garage))
	card.add_theme_stylebox_override("normal", DeskStyle.plate(Color("#463038"), Color("#87615c")))
	card.add_theme_stylebox_override("pressed", DeskStyle.plate(Color("#68463b"), DeskStyle.BRASS))
	card.add_theme_stylebox_override("hover_pressed", DeskStyle.plate(Color("#7b5242"), DeskStyle.GOLD))
	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 7)
	card.add_child(inset)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_child(row)
	var emblem := CatalogEmblem.new()
	emblem.configure(item["group"], item["color"], Vector2(43, 43))
	row.add_child(emblem)
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", -1)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	var title := Strap.ui(item["name"])
	var name_label := DeskStyle.label(title, _scaled(17), DeskStyle.PALE, true)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(name_label)
	var state := _cosmetic_state(item)
	if id in save.state["favorites"]:
		state += "  ·  " + Strap.ui("ui.favorite")
	card.accessibility_name = title + ", " + state
	card.tooltip_text = card.accessibility_name
	if not save.owns(id) and int(item["chapter"]) == 0:
		var price := _money(item["price"], _scaled(13))
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(price)
	else:
		var status := DeskStyle.label(state, _scaled(13), DeskStyle.BRASS)
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(status)
	var minimum_height := card.custom_minimum_size.y
	var fit_card := func() -> void:
		card.custom_minimum_size.y = maxf(minimum_height, inset.get_combined_minimum_size().y + 6.0)
	inset.minimum_size_changed.connect(fit_card.call_deferred)
	fit_card.call_deferred()
	return card


func _cosmetic_state(item: Dictionary) -> String:
	var id: String = item["id"]
	if save.state["equipped"].get(str(item["group"]), "") == id:
		return Strap.ui("ui.equipped")
	if save.owns(id):
		return Strap.ui("ui.owned")
	if int(item["chapter"]) > 0:
		return Strap.ui("ui.reward_for_completing_chapter_d") % Strap.number(item["chapter"])
	return Strap.count("count.coins", item["price"])


func _refresh_workshop(garage: bool) -> void:
	var chosen := RailCatalog.item(selection)
	if chosen.is_empty():
		return
	var name_text := Strap.ui(chosen["name"])
	if garage and not save.owns(selection):
		name_text = Strap.ui("ui.preview_item") % name_text
	var stage_tag := page.find_child("PreviewTitle", true, false) as Label
	stage_tag.text = name_text
	stage_tag.tooltip_text = name_text
	DeskStyle.size_line.call_deferred(stage_tag, _scaled(14), _scaled(11))
	var preview := page.find_child("WorkshopPreview", true, false)
	if preview is GaragePreview3D:
		preview.show_item(chosen, save.appearance())
	else:
		preview.item = chosen
		preview.queue_redraw()
	var list := page.find_child("ProductList", true, false)
	for card: Button in list.get_children():
		card.set_pressed_no_signal(card.name == "Cosmetic_" + selection)
	var actions := page.find_child("CosmeticActions", true, false) as VBoxContainer
	for child: Node in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	var detail := DeskStyle.label(Strap.ui(chosen["name"]), _scaled(15 if DeskStyle.compact else 20), DeskStyle.PALE, true)
	detail.tooltip_text = detail.text
	actions.add_child(detail)
	DeskStyle.fit_line(detail, _scaled(15 if DeskStyle.compact else 20), _scaled(12))
	var id := selection
	var owned := save.owns(id)
	var equipped_now: bool = save.state["equipped"].get(str(shop_group), "") == id
	var state := _cosmetic_state(chosen)
	if not _shop_notice.is_empty():
		state = Strap.ui(_shop_notice)
		_shop_notice = ""
	if owned or int(chosen["chapter"]) > 0:
		actions.add_child(DeskStyle.wrapped(state, _scaled(12 if DeskStyle.compact else 13), DeskStyle.BRASS))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	actions.add_child(row)
	var action: Button
	if owned:
		action = DeskStyle.button(Strap.ui("ui.unequip" if equipped_now else "ui.equip"), _equip.bind(id, garage), true)
	elif int(chosen["chapter"]) == 0:
		if garage:
			action = Icons.decorate(DeskStyle.button(Strap.ui("ui.shop_compact" if DeskStyle.compact else "ui.cosmetic_shop"),
				_shop.bind(false), true), "shop")
		else:
			action = DeskStyle.button(Strap.ui("ui.purchase"), _confirm_purchase.bind(id), true)
			action.disabled = save.coins() < int(chosen["price"])
		action.accessibility_name = action.text + ", " + state
		action.tooltip_text = state
	if action != null:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.custom_minimum_size.y = 44
		if DeskStyle.compact:
			action.add_theme_font_size_override("font_size", _scaled(15))
		row.add_child(action)
	if not owned and int(chosen["chapter"]) == 0:
		row.add_child(_money(chosen["price"], _scaled(16), false, true))
	var favorite: bool = id in save.state["favorites"]
	var pin := DeskStyle.button("", _favorite.bind(id, garage), favorite)
	pin.icon = FAVORITE_ON if favorite else FAVORITE_OFF
	pin.add_theme_constant_override("icon_max_width", 21)
	pin.custom_minimum_size = Vector2(45, 44)
	pin.tooltip_text = Strap.ui("ui.remove_favorite" if favorite else "ui.add_to_favorites")
	pin.accessibility_name = pin.tooltip_text
	row.add_child(pin)
	if shop_group == 0 and preview is GaragePreview3D:
		var looks := {"0": id}
		var preset := PartConsist.appearance_preset("mail", looks)
		var parts := DeskStyle.button(Strap.ui("ui.engine_parts"), _open_engine_parts.bind(id, garage))
		parts.tooltip_text = parts.text + "\n" + Strap.ui(EngineParts.PRESET_KEYS[preset])
		if DeskStyle.compact:
			parts.accessibility_name = parts.text
			parts.text = ""
			parts.icon = Icons.ART["repair"]
			parts.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			parts.add_theme_constant_override("icon_max_width", 22)
			parts.custom_minimum_size = Vector2(45, 44)
			row.add_child(parts)
		else:
			parts.custom_minimum_size.y = 37
			actions.add_child(parts)


func _open_engine_parts(id: String, garage: bool) -> void:
	var parts := EngineParts.new()
	var previous_focus: WeakRef = weakref(get_viewport().gui_get_focus_owner())
	parts.theme = theme
	parts.wrap_controls = false
	parts.unresizable = true
	parts.configure(RailCatalog.item(id), save.appearance(), id.is_empty() or save.owns(id),
		save.state["settings"]["motion"], save.state["settings"]["resolution_scale"],
		get_viewport_rect().size, save.state["settings"]["text_scale"])
	parts.fit_requested.connect(func(fitted_id: String, mask: int) -> void:
		if save.fit_engine_parts(fitted_id, mask):
			_refresh_workshop(garage))
	parts.visibility_changed.connect(func() -> void:
		if not parts.visible:
			parts.queue_free()
			var focused := previous_focus.get_ref() as Control if previous_focus != null else null
			if is_instance_valid(focused) and not focused.is_queued_for_deletion():
				DeskStyle.restore_focus.call_deferred(focused)
			else:
				var card := page.find_child("Cosmetic_" + selection, true, false) as Button
				if card != null:
					DeskStyle.restore_focus.call_deferred(card))
	add_child(parts)
	DeskStyle.open_dialog(parts, self, Vector2i(746, 555))
	DeskStyle.restore_focus.call_deferred(parts.option_buttons.front())


func _showroom_controls(parent: VBoxContainer, preview: GaragePreview3D, compact_starter: bool) -> void:
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.layout_direction = Control.LAYOUT_DIRECTION_LTR
	tools.add_theme_constant_override("separation", 7)
	parent.add_child(tools)
	for entry in [["−", "ui.zoom_out", 0.0, 0.90, null],
			["", "ui.rotate_left", -PI / 6.0, 1.0, preload("res://art/ui/rotate_left.svg")],
			["", "ui.rotate_right", PI / 6.0, 1.0, preload("res://art/ui/rotate_right.svg")],
			["+", "ui.zoom_in", 0.0, 1.10, null]]:
		var button := DeskStyle.button(entry[0], preview.adjust_view.bind(entry[2], entry[3]))
		button.icon = entry[4]
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 21)
		button.custom_minimum_size = Vector2(52, 43)
		button.tooltip_text = Strap.ui(entry[1])
		button.accessibility_name = button.tooltip_text
		tools.add_child(button)
	var reset := Icons.decorate(DeskStyle.button(Strap.ui("ui.reset_preview"), preview.reset_view), "reset")
	reset.custom_minimum_size.y = 43
	if DeskStyle.compact and get_viewport_rect().size.x < 990:
		reset.text = ""
		reset.custom_minimum_size.x = 52
		reset.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tools.add_child(reset)
	if compact_starter:
		var starter := Icons.decorate(DeskStyle.button(Strap.ui("ui.starter_parts"), _open_engine_parts.bind("", true)), "repair")
		starter.text = ""
		starter.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		starter.custom_minimum_size = Vector2(49, 43)
		tools.add_child(starter)


func _choose_category(index: int, garage: bool) -> void:
	shop_group = index
	selection = ""
	sound.effect("menu_move", 0.47)
	_shop(garage)


func _select_item(id: String, garage: bool) -> void:
	if id != selection:
		selection = id
		sound.effect("menu_move", 0.38)
	_refresh_workshop(garage)


func _equip(id: String, garage: bool) -> void:
	if save.equip(id):
		sound.effect("repair", 0.61, 1.10, true)
	_shop(garage)


func _favorite(id: String, garage: bool) -> void:
	save.favorite(id)
	_shop(garage)


func _confirm_purchase(id: String) -> void:
	var item := RailCatalog.item(id)
	_confirm(Strap.ui("ui.confirm_item") % Strap.ui(item["name"]), func() -> void:
		if save.buy(id):
			sound.effect("clear", 0.70, 1.0, true)
			_shop_notice = "ui.added_to_your_garage"
		_shop(false), item["price"])


func _commendations() -> void:
	_begin("achievements")
	_header("ui.achievements", _home)
	var list := _scroll(page)
	var count := Strap.ui("ui.achievement_count").format({"unlocked": Strap.number(save.state["achievements"].size()),
		"total": Strap.number(Commendations.RULES.size())})
	var tally := PanelContainer.new()
	tally.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#35283a"), Color("#ae829e"), 6, 12, 4))
	list.add_child(tally)
	var tally_row := HBoxContainer.new()
	tally.add_child(tally_row)
	tally_row.add_child(Icons.stamp("medal", 26))
	var tally_copy := DeskStyle.label(count, _scaled(18), DeskStyle.BRASS, true)
	tally_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tally_row.add_child(tally_copy)
	var board := GridContainer.new()
	board.columns = 2 if DeskStyle.compact else 3
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(board)
	for rule: Array in Commendations.RULES:
		var unlocked: bool = rule[0] in save.state["achievements"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var award := CommendationBadge.new()
		award.configure(rule, unlocked)
		var parchment := Color("#ead6b6") if unlocked else Color("#332a3a")
		card.add_theme_stylebox_override("panel", DeskStyle.fitting(parchment, award.trim, 7, 11, 10))
		board.add_child(card)
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(award)
		var copy := VBoxContainer.new()
		copy.add_theme_constant_override("separation", 3)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(copy)
		var ink := Color("#382732")
		var title := DeskStyle.label(Strap.ui(rule[1]), _scaled(20), ink if unlocked else DeskStyle.PALE, true)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(title)
		copy.add_child(DeskStyle.wrapped(Strap.ui(rule[2]), _scaled(14), Color("#4b363f") if unlocked else DeskStyle.MIST))
		copy.add_child(DeskStyle.label(Strap.ui("ui.unlocked" if unlocked else "ui.locked"), _scaled(13),
			Color("#743b3e") if unlocked else DeskStyle.MIST))


func _settings() -> void:
	_begin("settings")
	_header("ui.settings", _home)
	var content := _scroll(page)
	var groups := HBoxContainer.new()
	content.add_child(groups)
	var list := _section(groups, "ui.settings_reading", Color("#7782ac"), "brief")
	var sound_panel := _section(groups, "ui.settings_audio", Color("#ab8065"), "signal")
	_locale_picker(list, "ui.language", Strap.selectable_languages(), Strap.locale, _select_language)
	_locale_picker(list, "ui.voice_language", Strap.voice_languages(), save.state["settings"]["voice_lang"], _select_voice)
	for row: Array in [["master", "ui.master_volume"], ["music", "ui.music"], ["voice", "ui.voice"],
			["effects", "ui.effects"], ["ambience", "ui.ambience_volume"], ["ui_volume", "ui.interface_volume"]]:
		var channel := PanelContainer.new()
		channel.add_theme_stylebox_override("panel", DeskStyle.plate(Color("#292330"), Color("#725763"), 8, 2))
		sound_panel.add_child(channel)
		var setting_row := HBoxContainer.new()
		channel.add_child(setting_row)
		var label := DeskStyle.wrapped(Strap.ui(row[1]), _scaled(17))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		setting_row.add_child(label)
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = save.state["settings"][row[0]]
		slider.accessibility_name = label.text
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_stretch_ratio = 1.40
		slider.custom_minimum_size.y = 44
		setting_row.add_child(slider)
		slider.value_changed.connect(_preview_mix.bind(row[0]))
		slider.drag_ended.connect(_commit_mix.bind(slider, row[0]))
		slider.focus_exited.connect(_commit_mix.bind(true, slider, row[0]))
		var value := DeskStyle.label(Strap.number(roundi(slider.value * 100)), _scaled(14), DeskStyle.BRASS)
		value.custom_minimum_size.x = 30
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		setting_row.add_child(value)
		slider.value_changed.connect(func(gain: float) -> void: value.text = Strap.number(roundi(gain * 100)))
	for row: Array in [["subtitles", "ui.subtitles"], ["contrast", "ui.high_contrast"], ["motion", "ui.reduced_motion"], ["relaxed", "ui.relaxed_timing"]]:
		var key: String = row[0]
		var toggled := CheckButton.new()
		toggled.text = Strap.ui(row[1])
		toggled.custom_minimum_size.y = 44
		toggled.button_pressed = save.state["settings"][key] != (key == "motion")
		toggled.toggled.connect(_setting_bool.bind(key))
		list.add_child(toggled)
	var sizes := HFlowContainer.new()
	list.add_child(sizes)
	sizes.add_child(DeskStyle.label(Strap.ui("ui.text_size"), _scaled(17)))
	for size_choice: float in [1.0, 1.15, 1.3]:
		sizes.add_child(DeskStyle.button(Strap.ui("ui.percent") % Strap.number(roundi(size_choice * 100)), _text_adjust.bind(size_choice),
			is_equal_approx(size_choice, float(save.state["settings"]["text_scale"]))))
	var resolution := HBoxContainer.new()
	list.add_child(resolution)
	var caption := DeskStyle.wrapped(Strap.ui("ui.resolution_scale"), _scaled(17))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resolution.add_child(caption)
	var scales := OptionButton.new()
	scales.name = "ResolutionScale"
	scales.accessibility_name = caption.text
	scales.tooltip_text = Strap.ui("ui.resolution_scale_help")
	scales.custom_minimum_size.y = 44
	resolution.add_child(scales)
	for scale: float in DispatchSave.RESOLUTION_SCALES:
		scales.add_item(Strap.ui("ui.percent") % Strap.number(roundi(scale * 100.0)))
	scales.select(DispatchSave.RESOLUTION_SCALES.find(save.state["settings"]["resolution_scale"]))
	scales.item_selected.connect(func(index: int) -> void:
		if not save.setting("resolution_scale", DispatchSave.RESOLUTION_SCALES[index]):
			scales.select(DispatchSave.RESOLUTION_SCALES.find(save.state["settings"]["resolution_scale"])))
	list.add_child(DeskStyle.button(Strap.ui("ui.keyboard_shortcuts"), _keyboard_settings))
	list.add_child(DeskStyle.button(Strap.ui("ui.reset_local_progress"), func() -> void:
		_confirm(Strap.ui("ui.reset_all_progress_and_settings_on_this_device"), func() -> void:
			if save.reset():
				_apply_language()
				_apply_theme()
				sound.mix(save.state["settings"])
			_home())))


func _section(parent: Container, title: String, accent: Color, emblem := "") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#302538").lerp(accent, 0.13), accent, 8, 14, 11))
	parent.add_child(panel)
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 8)
	panel.add_child(card)
	var heading := DeskStyle.label(Strap.ui(title), _scaled(22), DeskStyle.GOLD, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var heading_row := HBoxContainer.new()
	card.add_child(heading_row)
	if not emblem.is_empty():
		heading_row.add_child(Icons.stamp(emblem, 23 if DeskStyle.compact else 28))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_row.add_child(heading)
	var rule := RailwayRule.new()
	rule.tint = accent.lightened(0.16)
	card.add_child(rule)
	return card


func _keyboard_settings() -> void:
	_begin("keyboard")
	_header("ui.keyboard_shortcuts", _settings)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", DeskStyle.fitting(Color("#2e3444"), Color("#838aaf"), 9, 12, 8))
	page.add_child(plate)
	var placard := VBoxContainer.new()
	placard.add_theme_constant_override("separation", 6)
	plate.add_child(placard)
	var controls := HFlowContainer.new()
	placard.add_child(controls)
	var labels := CheckButton.new()
	labels.text = Strap.ui("ui.key_show_labels")
	labels.button_pressed = save.state["settings"]["key_labels"]
	labels.toggled.connect(_setting_bool.bind("key_labels"))
	controls.add_child(labels)
	controls.add_child(Icons.decorate(DeskStyle.button(Strap.ui("ui.key_restore"), _restore_dispatch_keys), "reset"))
	_key_prompt = DeskStyle.wrapped(Strap.ui("ui.key_instructions"), _scaled(15), DeskStyle.MIST)
	placard.add_child(_key_prompt)
	var list := _scroll(page)
	(list.get_parent() as ScrollContainer).follow_focus = true
	for index in DispatchKeys.DEFAULTS.size():
		var button := DeskStyle.button("", _choose_dispatch_key.bind(index))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color.TRANSPARENT)
		button.add_theme_stylebox_override("normal", DeskStyle.plate(Color("#3a3042") if index % 2 == 0 else Color("#44323e"), Color("#806477")))
		list.add_child(button)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(margin)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(row)
		var glyph := "signal" if index >= DispatchKeys.FIRST_SIGNAL else ("route" if index >= DispatchKeys.FIRST_POINT else "clock")
		row.add_child(Icons.stamp(glyph, 26))
		var caption := DeskStyle.label("", _scaled(17))
		caption.name = "ShortcutAction"
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var keycap := PanelContainer.new()
		keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keycap.add_theme_stylebox_override("panel", DeskStyle.plate(Color("#f6d29b"), Color("#a56d4b"), 12, 2))
		row.add_child(keycap)
		var key_name := DeskStyle.label("", _scaled(17), Color("#372825"), true)
		key_name.name = "ShortcutKey"
		key_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_name.custom_minimum_size.x = 33
		keycap.add_child(key_name)
		margin.minimum_size_changed.connect(func() -> void:
			button.custom_minimum_size.y = maxf(54.0, margin.get_combined_minimum_size().y + 14.0))
		_key_buttons.append(button)
	_refresh_dispatch_keys()


func _refresh_dispatch_keys() -> void:
	var keys: Array = save.state["settings"]["dispatch_keys"]
	for index in _key_buttons.size():
		var button := _key_buttons[index]
		var caption := DispatchKeys.caption(index)
		var binding := DispatchKeys.key_label(keys[index])
		button.text = Strap.ui("ui.key_binding").format({"action": caption, "key": binding})
		button.tooltip_text = button.text
		(button.find_child("ShortcutAction", true, false) as Label).text = caption
		(button.find_child("ShortcutKey", true, false) as Label).text = binding


func _choose_dispatch_key(index: int) -> void:
	_key_target = index
	_key_prompt.text = Strap.ui("ui.key_capture").format({"action": DispatchKeys.caption(index)})


func _restore_dispatch_keys() -> void:
	_key_target = -1
	if save.setting("dispatch_keys", DispatchKeys.DEFAULTS):
		_refresh_dispatch_keys()
		_key_prompt.text = Strap.ui("ui.key_instructions")
	else:
		_key_prompt.text = Strap.ui("ui.key_save_failed")


func _input(event: InputEvent) -> void:
	if sound != null and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey):
		if event.is_pressed():
			sound.unlock_web_audio()
	if _pause_reasons.has(&"ad"):
		get_viewport().set_input_as_handled()
		return
	if _key_target < 0:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.physical_keycode == KEY_TAB:
		_key_target = -1
		_key_prompt.text = Strap.ui("ui.key_instructions")
		return
	get_viewport().set_input_as_handled()
	if key.echo:
		return
	if key.physical_keycode == KEY_ESCAPE:
		_key_target = -1
		_key_prompt.text = Strap.ui("ui.key_instructions")
		return
	var code := key.physical_keycode
	if key.ctrl_pressed or key.alt_pressed or key.meta_pressed or key.shift_pressed or not DispatchKeys.accepts(code):
		_key_prompt.text = Strap.ui("ui.key_invalid")
		return
	var keys: Array = save.state["settings"]["dispatch_keys"].duplicate()
	var previous := keys.find(code)
	if previous >= 0:
		keys[previous] = keys[_key_target]
	keys[_key_target] = code
	_key_target = -1
	if save.setting("dispatch_keys", keys):
		_refresh_dispatch_keys()
		_key_prompt.text = Strap.ui("ui.key_instructions")
	else:
		_key_prompt.text = Strap.ui("ui.key_save_failed")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or story_scene != null:
		return
	if is_instance_valid(conversation):
		get_viewport().set_input_as_handled()
		_skip_voice()
	elif _back_action.is_valid():
		get_viewport().set_input_as_handled()
		_back_action.call()


func _locale_picker(parent: Container, caption: String, languages: Dictionary[String, String], selected: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := DeskStyle.wrapped(Strap.ui(caption), _scaled(17))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var choices := OptionButton.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.size_flags_stretch_ratio = 1.65
	choices.fit_to_longest_item = false
	choices.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choices.custom_minimum_size.y = 44
	choices.tooltip_text = label.text
	var option_font := DeskStyle.body_font(true)
	choices.add_theme_font_override("font", option_font)
	choices.get_popup().add_theme_font_override("font", option_font)
	row.add_child(choices)
	for code: String in languages:
		choices.add_item(languages[code])
		var slot := choices.item_count - 1
		choices.set_item_metadata(slot, code)
		if selected == code:
			choices.select(slot)
	choices.item_selected.connect(func(index: int) -> void: action.call(choices.get_item_metadata(index)))


func _select_language(code: String) -> void:
	save.setting("lang", code)
	_apply_language()
	_apply_theme()
	_settings()


func _select_voice(code: String) -> void:
	save.setting("voice_lang", code)


func _apply_language() -> void:
	Strap.use(save.state["settings"]["lang"])
	if OS.has_feature("web"):
		var document := JavaScriptBridge.get_interface("document")
		document.documentElement.lang = Strap.locale
		document.body.style.setProperty("--switchyard-portrait", JSON.stringify(Strap.ui("ui.rotate_device")))


func _preview_mix(value: float, key: String) -> void:
	var mix: Dictionary = save.state["settings"].duplicate()
	mix[key] = value
	sound.mix(mix)


func _commit_mix(changed: bool, slider: HSlider, key: String) -> void:
	if changed and not is_equal_approx(save.state["settings"][key], slider.value):
		save.setting(key, slider.value)
	sound.mix(save.state["settings"])


func _setting_bool(value: bool, key: String) -> void:
	save.setting(key, not value if key == "motion" else value)


func _text_adjust(value: float) -> void:
	if save.setting("text_scale", value):
		_apply_theme()
	_settings()


func _credits() -> void:
	_begin("credits")
	_header("ui.credits", _home)
	var spread := HBoxContainer.new()
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(spread)
	var studio := _section(spread, "ui.valley_masthead", Color("#9c774e"), "board")
	var introduction := _scroll(studio)
	var cover := Postcard.new()
	cover.configure(0, 108.0 if DeskStyle.compact else 204.0)
	introduction.add_child(cover)
	introduction.add_child(DeskStyle.wrapped(Strap.ui("ui.title"), _scaled(31 if DeskStyle.compact else 43)))
	var subtitle := DeskStyle.label(Strap.ui("ui.subtitle"), _scaled(23), DeskStyle.GOLD, true)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	introduction.add_child(subtitle)
	introduction.add_child(DeskStyle.wrapped(Strap.ui("ui.an_original_railway_story_set_in_whistlewood_valley"), _scaled(17)))
	introduction.add_child(DeskStyle.wrapped(Strap.ui("ui.english_character_voices_were_designed_and_synthesized_with"), _scaled(17), DeskStyle.MIST))
	introduction.add_child(DeskStyle.wrapped(Strap.ui("ui.progress_and_settings_are_saved_on_this_device"), _scaled(17), DeskStyle.MIST))
	var source := _section(spread, "ui.credits_sources", Color("#527065"), "brief")
	var content := _scroll(source)
	content.add_child(DeskStyle.label(Strap.ui("ui.soundtrack"), _scaled(20), DeskStyle.GOLD, true))
	content.add_child(DeskStyle.wrapped(Strap.ui("ui.soundtrack_attribution"), _scaled(17), DeskStyle.MIST))
	for row: String in FileAccess.get_file_as_string("res://audio/music/catalog.tsv").split("\n", false):
		var fields := row.split("\t")
		if fields.size() >= 4:
			_credit_link(content, "%s · %s" % [fields[1], fields[2]], fields[3])
	content.add_child(DeskStyle.label(Strap.ui("ui.sound_effects"), _scaled(25), DeskStyle.GOLD, true))
	for row: String in FileAccess.get_file_as_string("res://audio/sfx/catalog.tsv").split("\n", false):
		var fields := row.split("\t")
		if fields.size() == 4:
			_credit_link(content, "%s · %s · %s" % [fields[0], fields[1], fields[3]], fields[2])
	_credit_link(content, "Creative Commons Attribution 4.0 International", "https://creativecommons.org/licenses/by/4.0/")
	_credit_link(content, "Lucide · ISC", "https://lucide.dev/license")


func _credit_link(parent: Control, caption: String, url: String) -> void:
	if OS.has_feature("web"):
		# Keep Web iframe builds free of outbound external navigation while preserving full attribution.
		var note := DeskStyle.wrapped("%s (%s)" % [caption, url], _scaled(14), DeskStyle.MIST)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_layout_rtl() else HORIZONTAL_ALIGNMENT_LEFT
		parent.add_child(note)
		return
	var link := DeskStyle.button("", func() -> void: OS.shell_open(url))
	link.tooltip_text = caption + "\n" + url
	link.accessibility_name = caption
	parent.add_child(link)
	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	link.add_child(inset)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_child(row)
	row.add_child(Icons.stamp("brief", 18))
	var label := DeskStyle.wrapped(caption, _scaled(15))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var fit := func() -> void:
		link.custom_minimum_size.y = maxf(42.0, inset.get_combined_minimum_size().y + 14.0)
	inset.minimum_size_changed.connect(fit.call_deferred)
	fit.call_deferred()


func _begin(name: String, home_background := false) -> void:
	_close_story_scene()
	_skip_voice()
	_key_target = -1
	_key_prompt = null
	_key_buttons.clear()
	_back_action = Callable()
	if not screen.is_empty() and name != screen and name not in ["shift", "results"] and screen != "shift":
		sound.effect("menu_move", 0.58)
	screen = name
	sound.play_ambience("")
	if page != null:
		pages.remove_child(page)
		page.queue_free()
	shift = null
	backdrop.visible = home_background
	backdrop.flip_h = is_layout_rtl()
	station_backdrop.set_room(name)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 13)
	pages.add_child(page)


func _header(title: String, back: Callable) -> void:
	_back_action = back
	var fascia := PanelContainer.new()
	var palette := station_backdrop.material_colors
	var trim := Color(palette[2])
	fascia.add_theme_stylebox_override("panel", DeskStyle.fitting(Color(palette[0]), trim.darkened(0.14), 7, 12, 4))
	page.add_child(fascia)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 1)
	fascia.add_child(contents)
	var row := HBoxContainer.new()
	contents.add_child(row)
	var previous := Icons.decorate(DeskStyle.button(Strap.ui("ui.back"), back), "back")
	previous.custom_minimum_size.y = 42
	if DeskStyle.compact:
		previous.add_theme_font_size_override("font_size", _scaled(15))
	row.add_child(previous)
	var emblem: String = {"map": "route", "endless": "endless", "results": "report", "journal": "brief",
		"garage": "garage", "shop": "shop", "achievements": "medal", "settings": "settings",
		"keyboard": "signal", "credits": "board"}.get(screen, "route")
	row.add_child(Icons.stamp(emblem, 33 if DeskStyle.compact else 42))
	var heading := DeskStyle.label(Strap.ui(title), _scaled(27 if DeskStyle.compact else 35), DeskStyle.PALE, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	DeskStyle.fit_line(heading, _scaled(27 if DeskStyle.compact else 35), _scaled(20))
	row.add_child(_money(save.coins(), _scaled(21), false, true))
	var rail := RailwayRule.new()
	rail.tint = trim
	contents.add_child(rail)
	previous.grab_focus()


func _scroll(parent: Container) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)
	return stack


func _money(amount: int, points: int, gain := false, framed := false) -> PanelContainer:
	var chip := Coin.new()
	chip.configure(amount, points, gain, framed)
	return chip


func _confirm(question: String, action: Callable, amount := -1) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = Strap.ui("ui.confirm")
	dialog.theme = theme
	dialog.wrap_controls = false
	dialog.unresizable = true
	var previous_focus: WeakRef = weakref(get_viewport().gui_get_focus_owner())
	dialog.ok_button_text = Strap.ui("ui.purchase" if amount >= 0 else "ui.ok")
	dialog.cancel_button_text = Strap.ui("ui.cancel")
	add_child(dialog)
	var summary := DeskStyle.dialog_body(dialog)
	summary.add_theme_constant_override("separation", 7)
	var emblem := Icons.stamp("shop" if amount >= 0 else "report", 33)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	summary.add_child(emblem)
	var subject := DeskStyle.label(question, _scaled(21), DeskStyle.PALE, true)
	subject.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subject.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_child(subject)
	if amount >= 0:
		var price := _money(amount, _scaled(23), false, true)
		price.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		summary.add_child(price)
	summary.add_child(RailwayRule.new())
	dialog.canceled.connect(func() -> void:
		if previous_focus != null:
			DeskStyle.restore_focus.call_deferred(previous_focus.get_ref()))
	dialog.confirmed.connect(action)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	DeskStyle.open_dialog(dialog, self, Vector2i(430, 318 if amount >= 0 else 276))
	dialog.get_cancel_button().grab_focus()


func _apply_theme() -> void:
	theme = DeskStyle.create_theme(save.state["settings"]["text_scale"])


func _resize_layout() -> void:
	var window := get_window()
	var usable := window.size
	if OS.has_feature("web"):
		var browser := JavaScriptBridge.get_interface("window")
		usable = Vector2i(int(browser.innerWidth), int(browser.innerHeight))
		if pages != null:
			_apply_safe_area.call_deferred(usable)
	var compact_layout := usable.x >= usable.y and usable.y < 590
	if compact_layout == DeskStyle.compact:
		return
	DeskStyle.compact = compact_layout
	window.content_scale_size = Vector2i(870, 520) if compact_layout else Vector2i(1280, 800)
	if pages != null:
		_reflow_menu.call_deferred(screen)


func _reflow_menu(active_page: String) -> void:
	if active_page != screen:
		return
	match active_page:
		"home": _home()
		"map": _route_map(map_chapter)
		"garage", "shop": _shop(active_page == "garage")
		"endless": _endless_map()
		"achievements": _commendations()
		"settings": _settings()
		"keyboard":
			var pending := _key_target
			_keyboard_settings()
			if pending >= 0:
				_choose_dispatch_key(pending)
		"journal": _journal()
		"credits": _credits()


func _apply_safe_area(usable: Vector2i) -> void:
	if usable.x <= 0 or usable.y <= 0:
		return
	var raw: Variant = JavaScriptBridge.eval("""
		JSON.stringify(['left', 'right', 'top', 'bottom'].map(edge =>
			parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--sy-safe-' + edge)) || 0))
	""")
	if not raw is String:
		return
	var insets: Variant = JSON.parse_string(raw)
	if not insets is Array or insets.size() != 4:
		return
	var units_per_css_px := size / Vector2(usable)
	var edges := ["left", "right", "top", "bottom"]
	for index in edges.size():
		var side := edges[index] as String
		var horizontal := index < 2
		var padding := 26 if horizontal else 19
		var scale := units_per_css_px.x if horizontal else units_per_css_px.y
		pages.add_theme_constant_override("margin_" + side, padding + ceili(float(insets[index]) * scale))


func _scaled(points: int) -> int:
	return roundi(points * float(save.state["settings"]["text_scale"]))


func _flex(parent: HBoxContainer) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(gap)

