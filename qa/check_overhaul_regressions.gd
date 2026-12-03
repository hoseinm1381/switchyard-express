extends SceneTree

const Driver := preload("res://qa/reference_driver.gd")

var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_dispatch_deepcopy()
	_test_save_continuity_and_festival_orders()
	_test_endless_recoverable_and_fair_loss()
	_test_audio_limiter_and_priorities()
	_test_ads_pause_and_mute_isolation()
	_test_save_recovery_messages()
	_test_scene_ad_callbacks()
	_test_locale_fallback()
	print("OVERHAUL_REGRESSIONS %d failures" % failures)
	quit(1 if failures else 0)


func _test_dispatch_deepcopy() -> void:
	var campaign := Operations.new()
	var def: Dictionary = campaign.missions[20] # M21 has snow hazard
	var before_dur: float = float(def["hazards"][0]["duration"])
	var model := RailDispatch.new(def)
	model.hazards.values()[0][0]["duration"] = 0.0
	_check(is_equal_approx(float(def["hazards"][0]["duration"]), before_dur),
		"RailDispatch._init must deep-copy definition/hazards so runtime mutation never corrupts campaign templates.")


func _test_save_continuity_and_festival_orders() -> void:
	var path := "user://test_overhaul_save.save"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".backup"))

	# Order A: Map 4 first, then Festival
	var save_a := DispatchSave.new(path)
	var m4 := RailDispatch.new(Operations.endless_map(Operations.FESTIVAL_MAP, false), false, true)
	m4.deliveries = 15
	m4.best_streak = 15
	var c1 := save_a.settle_endless(Operations.FESTIVAL_MAP, m4)
	_check(c1 == 3 * 23, "Map 4 first should pay 3 milestones (69 coins), got %d" % c1)
	var fest := RailDispatch.new(Operations.endless_map(Operations.FESTIVAL_MAP, true), false, true)
	fest.deliveries = 10
	fest.best_streak = 10
	var c2 := save_a.settle_endless(Operations.FESTIVAL_MAP, fest)
	_check(c2 == 2 * 23, "Festival after Map 4 must pay independently (46 coins), got %d" % c2)
	var reloaded_a := DispatchSave.new(path)
	_check(reloaded_a.coins() == c1 + c2, "Reloaded coins after Map4->Festival must match (%d vs %d)" % [reloaded_a.coins(), c1 + c2])

	# Order B: Festival first, then Map 4
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".backup"))
	var save_b := DispatchSave.new(path)
	var c3 := save_b.settle_endless(Operations.FESTIVAL_MAP, fest)
	_check(c3 == 2 * 23, "Festival first should pay 2 milestones (46 coins), got %d" % c3)
	var c4 := save_b.settle_endless(Operations.FESTIVAL_MAP, m4)
	_check(c4 == 3 * 23, "Map 4 after Festival must pay independently (69 coins), got %d" % c4)

	# Future version preservation (must NOT overwrite)
	var future_state := DispatchSave._blank()
	future_state["version"] = DispatchSave.VERSION + 5
	future_state["coins"] = 9999
	DispatchSave._write(path, future_state)
	var save_future := DispatchSave.new(path)
	_check(save_future.read_only and save_future.warnings.has(&"future_version"),
		"Unsupported newer save must open read_only with future_version warning.")
	var wrote := save_future.setting("subtitles", false)
	_check(not wrote, "Read-only future save must refuse to overwrite.")
	var raw_after := DispatchSave._inspect_raw(path)
	_check(int(raw_after.get("version", -1)) == DispatchSave.VERSION + 5,
		"Unsupported newer save on disk must remain intact.")

	# Graceful cosmetic pruning
	var pruned_state := DispatchSave._blank()
	pruned_state["coins"] = 321
	pruned_state["owned"] = ["0_0", "99_removed_skin"]
	pruned_state["favorites"] = ["99_removed_skin"]
	pruned_state["equipped"] = {"0": "99_removed_skin"}
	DispatchSave._write(path, pruned_state)
	var save_pruned := DispatchSave.new(path)
	_check(save_pruned.coins() == 321 and save_pruned.owns("0_0") and not save_pruned.owns("99_removed_skin"),
		"Unknown cosmetic IDs must be pruned gracefully instead of nuking the save.")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".backup"))


func _test_endless_recoverable_and_fair_loss() -> void:
	for idx in range(6):
		var map_idx := Operations.FESTIVAL_MAP if idx == 5 else idx
		var is_fest := idx == 5
		var label := "FESTIVAL" if is_fest else "ENDLESS %d" % (idx + 1)

		# 1. Recoverable mistake: hold one signal briefly (staging mistake), then resume & recover.
		var m_rec := RailDispatch.new(Operations.endless_map(map_idx, is_fest), false, true)
		var d_rec := EndlessDirector.new(m_rec, 100 + idx)
		var saw_recovery := false
		for tick in range(30 * 240):
			d_rec.prepare()
			if tick >= 30 * 10 and tick < 30 * 14:
				for s: String in m_rec.signals:
					m_rec.signals[s] = false
					break
			else:
				Driver.drive(m_rec)
			m_rec.step()
			if m_rec.finished:
				break
			if tick > 30 * 35 and m_rec.deliveries >= 2 and not m_rec.congestion_warning:
				saw_recovery = true
				break
		_check(not m_rec.finished and saw_recovery, "%s must allow recovering cleanly from a staging mistake (fin=%s reason=%s del=%d cong=%.2f)." % [label, str(m_rec.finished), String(m_rec.reason), m_rec.deliveries, m_rec.congestion])

		# 2. Fair loss: neglect all switches/signals completely -> must fail fairly (wrong_station, congestion, or deadline).
		var m_loss := RailDispatch.new(Operations.endless_map(map_idx, is_fest), false, true)
		var d_loss := EndlessDirector.new(m_loss, 200 + idx)
		for tick in range(30 * 300):
			d_loss.prepare()
			m_loss.step()
			if m_loss.finished:
				break
		_check(m_loss.finished and not m_loss.won and m_loss.reason in [&"wrong_station", &"congestion", &"deadline"],
			"%s must produce a fair loss when neglected (finished=%s reason=%s)." % [label, str(m_loss.finished), String(m_loss.reason)])
		print("  %s: recoverable=OK | fair_loss=%s at %.1fs" % [label, String(m_loss.reason), m_loss.time])


func _test_audio_limiter_and_priorities() -> void:
	var master_idx := AudioServer.get_bus_index(&"Master")
	var has_hard_limiter := false
	for i in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, i) is AudioEffectHardLimiter:
			has_hard_limiter = true
	_check(has_hard_limiter, "Master bus must have Godot 4.7 AudioEffectHardLimiter attached.")

	var audio := YardAudio.new()
	root.add_child(audio)
	var trim5 := audio.get_track_trim_db("5")
	var trim_endless := audio.get_track_trim_db("endless")
	_check(trim5 > 5.0 and trim_endless < -2.0,
		"Music LUFS normalization trims should boost quiet Region 5 (%.2f dB) and attenuate loud Endless (%.2f dB)." % [trim5, trim_endless])
	# Verify independent mute reasons
	audio.set_mute_reason(&"user_master", true)
	audio.set_mute_reason(&"ad", true)
	audio.set_mute_reason(&"ad", false)
	_check(audio.is_muted_for(&"user_master") and AudioServer.is_bus_mute(master_idx),
		"Clearing ad mute must NOT override user_master mute.")
	audio.set_mute_reason(&"user_master", false)
	_check(not AudioServer.is_bus_mute(master_idx), "Clearing all mute reasons should unmute Master.")
	audio.queue_free()


func _test_ads_pause_and_mute_isolation() -> void:
	var ads_path := "user://test_ads_save.save"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ads_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ads_path + ".backup"))
	var save := DispatchSave.new(ads_path)
	var ads := YardAds.new()
	root.add_child(ads)
	var mock := YardAds.MockProvider.new()
	mock.outcome = "duplicate"
	var pause_log: Array[bool] = []
	var mute_log: Array[bool] = []
	var counts := [0]
	ads.pause_requested.connect(func(v: bool) -> void: pause_log.append(v))
	ads.mute_requested.connect(func(v: bool) -> void: mute_log.append(v))
	ads.settled.connect(func(ok: bool) -> void:
		if ok:
			counts[0] += 1)
	ads.configure(save, mock)
	_check(ads.request_reward(), "Mock reward request should succeed.")
	_check(counts[0] == 1 and save.coins() == 20, "Duplicate adFinished callback must grant currency strictly once (rewards=%d coins=%d)." % [counts[0], save.coins()])
	_check(pause_log == [true, false] and mute_log == [true, false],
		"Ad lifecycle must emit paired pause/mute transitions.")
	ads.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ads_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ads_path + ".backup"))


func _test_save_recovery_messages() -> void:
	var path := "user://test_release_recovery.save"
	var old := DispatchSave._blank()
	old["missions"]["0"] = {"stars": 1, "time": 30.0}
	var bad := old.duplicate(true)
	bad["missions"] = {0: {"stars": 1}}
	DispatchSave._write(path, bad)
	DispatchSave._write(path + ".backup", old)
	var restored := DispatchSave.new(path)
	_check(restored.warnings.has(&"backup_recovered") and restored.mission_stars(0) == 1,
		"A malformed primary falls back to a legacy mission without a challenge field.")
	_check(restored.setting("subtitles", false) and not restored.warning,
		"A recovered legacy profile can earn achievements and save again.")
	DispatchSave._write(path, bad)
	DispatchSave._write(path + ".backup", bad)
	var unreadable := DispatchSave.new(path)
	_check(unreadable.warnings.has(&"unreadable") and not unreadable.warnings.has(&"backup_recovered"),
		"Two unreadable files cannot report successful recovery.")
	for suffix in ["", ".backup"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _test_scene_ad_callbacks() -> void:
	var app := preload("res://shell/main.tscn").instantiate()
	root.add_child(app)
	var mock := YardAds.MockProvider.new()
	mock.outcome = "delayed"
	app.ads.configure(DispatchSave.new("user://test_ads_scene.save"), mock)
	mock.portal_mute_changed.emit(true)
	_check(app.ads.request_reward() and paused and app.sound.is_muted_for(&"ad"),
		"The main scene pauses and mutes when an ad starts.")
	mock.deferred_finish.call(false)
	_check(not paused and not app.sound.is_muted_for(&"ad") and app.sound.is_muted_for(&"portal"),
		"Cancel restores play while the portal's mute remains active.")
	mock.portal_mute_changed.emit(false)
	_check(not app.sound.is_muted_for(&"portal"), "The portal can release its own mute.")
	app.free()


func _test_locale_fallback() -> void:
	# Verify hidden locales are still loadable when explicitly allowed for QA, and EN/FA resolve.
	Strap.use("en", true)
	_check(Strap.ui("failure.congestion.title") != "failure.congestion.title", "EN failure.congestion.title must resolve.")
	Strap.use("fa", true)
	_check(Strap.ui("failure.congestion.title") != "failure.congestion.title", "FA failure.congestion.title must resolve.")
	_check(Strap.is_rtl(), "FA must report is_rtl() == true.")
	Strap.use("en", true)
