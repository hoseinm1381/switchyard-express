extends SceneTree

const TEMP := "res://.scratch/godot-services.save"
var failures := 0
var store: DispatchSave
var ads: YardAds


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	store = DispatchSave.new(TEMP)
	_check(not store.buy("0_0") and store.coins() == 0, "Insufficient funds keep the wallet unchanged.")
	var operations := Operations.new()
	var first := operations.missions[0]
	var success := _tutorial(first, true)
	var failure := _tutorial(first, false)
	_check(success.won and success.stars() == 3, "Tutorial clear and three stars.")
	_check(not failure.won and failure.reason == &"wrong_station", "Wrong platform fails with an explanation.")
	_check(store.settle(0, success) == 115 and store.next_mission() == 1, "Mission unlock and rewards.")
	_check(store.settle(0, success) == 0 and store.coins() == 115, "Replay is reward-idempotent.")
	_check(store.buy("0_0") and not store.buy("0_0") and store.coins() == 50, "Purchasing is atomic.")
	_check(store.equip("0_0") and store.favorite("0_0"), "Equipping and favoriting an owned cosmetic.")
	var read := DispatchSave.new(TEMP)
	_check(read.state["equipped"].get("0") == "0_0" and read.next_mission() == 1, "Save reload retains progression and equipment.")
	_test_ads()
	_check(store.setting("lang", "fr"), "Save language setting.")
	Strap.use("fr")
	_check(Strap.ui("ui.settings") == "Paramètres", "French interface lookup by stable key.")
	_check(Strap.count("count.deliveries", 1) == "1 livraison" and Strap.count("count.deliveries", 2) == "2 livraisons",
		"French delivery count selects both plural forms.")
	var mission := Operations.new().missions[0]
	var opening: Dictionary = ValleyStory.new().section(0, "intro")[0]
	_check(Strap.yard(mission, "title") == "Le premier sifflet" and Strap.station(mission, "U") == "Bureau de poste",
		"Mission titles and stations resolve by ID.")
	_check(ValleyStory.subtitle(opening).begins_with("Avant") and ValleyStory.voice(opening, "fr") != null,
		"French subtitles play with English voice fallback.")
	Strap.use("fa")
	_check(Strap.ui("ui.settings") == "تنظیمات" and Strap.count("count.coins", 12).begins_with("۱۲"),
		"Persian uses translated labels and localized digits.")
	_check(Strap.voice_languages().has("en") and not Strap.voice_languages().has("fa"),
		"The voice picker lists installed packs independently of interface locale.")
	_test_persian_catalog(operations)
	Strap.use("en_XA")
	_check(Strap.ui("ui.result_summary").contains("{deliveries}") and Strap.ui("ui.due_ds").contains("%s"),
		"Expanded text preserves named and positional format placeholders.")
	_check(Strap.ui("ui.settings") != "Settings", "Expanded locale visibly changes the label.")
	Strap.use("en")
	_test_media()
	var file := FileAccess.open(TEMP, FileAccess.WRITE)
	file.store_string("truncated save")
	file.close()
	var restored := DispatchSave.new(TEMP)
	_check(restored.warning and restored.coins() == 90, "Corrupt primary falls back to validated backup.")
	_check(restored.reset() and DispatchSave.new(TEMP).coins() == 0, "Explicit reset persists.")
	_cleanup()
	print("SERVICES %d failures" % failures)
	quit(1 if failures else 0)


func _tutorial(definition: Dictionary, correct: bool) -> RailDispatch:
	var model := RailDispatch.new(definition)
	var lock_rejected := false
	var switched := false
	for i in range(1800):
		for train: RailTrain in model.running:
			if train.node == "D" and train.next == "U" and not lock_rejected:
				lock_rejected = not model.cycle("D")
		if correct and model.time > 10 and not switched:
			switched = model.cycle("D")
		model.step()
		if model.finished:
			break
	_check(lock_rejected, "The train locks the junction until clear.")
	return model


func _test_ads() -> void:
	ads = YardAds.new()
	root.add_child(ads)
	ads.configure(store)
	_check(not ads.available() and not ads.request_reward(), "Standalone ad-free path.")
	var mock := YardAds.MockProvider.new()
	ads.configure(store, mock)
	mock.outcome = "duplicate"
	_check(ads.request_reward() and store.coins() == 70, "Duplicate ad completion cannot grant a second reward.")
	mock.outcome = "failure"
	_check(ads.request_reward() and store.coins() == 70, "Unavailable inventory does not award coins.")
	mock.outcome = "cancel"
	_check(ads.request_reward() and store.coins() == 70, "Cancellation does not award coins.")
	mock.outcome = "delayed"
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, true)
	_check(ads.request_reward() and not ads.request_reward(), "An active ad blocks overlapping requests.")
	mock.deferred_finish.call(true)
	_check(AudioServer.is_bus_mute(master) and store.coins() == 90, "Completion restores a pre-muted bus and grants the reward.")
	AudioServer.set_bus_mute(master, false)


func _test_persian_catalog(campaign: Operations) -> void:
	var story := ValleyStory.new()
	var subtitles := 0
	for mission: Dictionary in campaign.missions:
		for field: String in ["title", "brief"]:
			_check(Strap.yard(mission, field) != mission[field], "%s has a Persian %s." % [mission["title"], field])
		for stop: String in mission["stations"]:
			_check(Strap.station(mission, stop) != mission["stations"][stop], "%s station %s is localized." % [mission["title"], stop])
		for phase: Dictionary in mission.get("phases", []):
			_check(Strap.content(phase["locale_id"], phase["name"]) != phase["name"], "%s phase is localized." % mission["title"])
		for section: String in ["intro", "outro"]:
			for line: Dictionary in story.section(mission["id"], section):
				_check(ValleyStory.subtitle(line) != line["text"], "Persian subtitle %s resolves at runtime." % line["id"])
				subtitles += 1
	for index in range(5):
		var yard := Operations.endless_map(index)
		_check(Strap.yard(yard, "title") != yard["title"], "The endless yard title resolves in Persian.")
		for stop: String in yard["stations"]:
			_check(Strap.station(yard, stop) != yard["stations"][stop], "The endless station resolves in Persian.")
	_check(subtitles == 212 and Strap.ui("hazard.power") == "قطع برق", "All 212 Persian subtitles and the power outage label load.")
	print("PERSIAN %d missions, %d captions, and five endless yards resolved at runtime" % [campaign.missions.size(), subtitles])


func _test_media() -> void:
	var story := ValleyStory.new()
	var voices := 0
	var ids: Dictionary[String, bool] = {}
	for index in range(48):
		for key: String in ["intro", "outro"]:
			_check(story.section(index, key).size() >= 2, "Mission %d contains both dialogue beats." % (index + 1))
			for line: Dictionary in story.section(index, key):
				_check(not ids.has(line["id"]), "Dialogue ID %s is unique." % line["id"])
				ids[line["id"]] = true
				var clip := ValleyStory.voice(line, "uninstalled")
				if clip != null and clip.get_length() >= 0.4:
					voices += 1
	for chapter in range(6):
		_check(story.section(chapter * 8, "intro")[0]["line"] >= 5 and story.section(chapter * 8 + 7, "outro").size() >= 3,
			"Chapter %d has dedicated opening and closing dialogue." % (chapter + 1))
	_check(voices == ids.size() and voices == 212, "All mission and chapter clips load with positive duration and support fallback.")
	print("VOICES %d valid clips" % voices)
	var music_rows := FileAccess.get_file_as_string("res://audio/music/catalog.tsv").split("\n", false)
	var score_ids := ["menu", "1", "2", "3", "4", "5", "6", "ending", "endless", "signal_watch"]
	_check(music_rows.size() == score_ids.size(), "Nine credited tracks and the dispatch layer appear in the catalog.")
	for entry: String in music_rows:
		var fields := entry.split("\t")
		if fields.size() != 7:
			_check(false, "Invalid soundtrack catalog row.")
			continue
		_check(fields[0] in score_ids, "Unknown or repeated soundtrack cue %s." % fields[0])
		score_ids.erase(fields[0])
		var track := load(YardAudio.MUSIC % fields[0]) as AudioStreamOggVorbis
		var duration := 5.9 if fields[0] == "signal_watch" else 25.0
		_check(track != null and track.get_length() >= duration, "Soundtrack cue %s decodes." % fields[0])
	print("MUSIC %d cataloged cues" % music_rows.size())
	for key: String in ["menu_move", "points", "bell", "arrival", "freight", "distant_whistle", "pip_whistle", "wheels", "repair", "alarm", "clear", "retry", "commendation"]:
		var effect := load(YardAudio.SFX % key) as AudioStreamOggVorbis
		var short_cue := key in ["menu_move", "points", "bell", "repair", "alarm", "retry"]
		_check(effect != null and effect.get_length() >= (0.025 if short_cue else 0.4), "Railway effect %s decodes." % key)
	for key: String in ["yard", "rain"]:
		var ambience := load(YardAudio.AMBIENCE % key) as AudioStreamOggVorbis
		_check(ambience != null and ambience.get_length() >= 7.9, "Ambience loop %s decodes." % key)
	var items := 0
	var catalog_cost := 0
	for group in range(RailCatalog.GROUPS.size()):
		items += RailCatalog.group_items(group).size()
		for item: Dictionary in RailCatalog.group_items(group):
			catalog_cost += int(item["price"])
	_check(items == 64 and Commendations.RULES.size() == 30, "Cosmetic and achievement totals.")
	var gameplay_currency := 48 * 115 + 6 * 150 + 5 * 7 * 23
	_check(catalog_cost <= gameplay_currency, "All cosmetics are obtainable through perfect story and endless play.")
	print("ECONOMY %d coin catalog; %d coins available through campaign mastery and endless records" \
		% [catalog_cost, gameplay_currency])


func _cleanup() -> void:
	for path: String in [TEMP, TEMP + ".backup", TEMP + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _check(yes: bool, item: String) -> void:
	if not yes:
		failures += 1
		print("FAIL ", item)
