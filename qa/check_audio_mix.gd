extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(18).timeout.connect(quit.bind(2))


func _run() -> void:
	var yard := YardAudio.new()
	root.add_child(yard)
	yard.playback_enabled = true
	var settings := DispatchSave.DEFAULT_SETTINGS.duplicate()
	yard.mix(settings)
	var music := AudioServer.get_bus_index(&"Music")
	var speech := AudioServer.get_bus_index(&"Voice")
	var master := AudioServer.get_bus_index(&"Master")
	var normal_music := AudioServer.get_bus_volume_db(music)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(master, recorder)
	recorder.set_recording_active(true)
	yard.play_music("menu")
	await create_timer(0.68).timeout
	_check(yard.music.playing and not yard.outgoing_music.playing, "The menu cue settled into its own loop.")
	yard.play_region(0, false)
	_check(yard.music.playing and yard.outgoing_music.playing, "The menu and regional cue overlap during the transition.")
	yard.play_ambience("yard")
	var line := load(ValleyStory.VOICES % ["en", 1, 1]) as AudioStream
	yard.say(line)
	await create_timer(0.29).timeout
	_check(yard.voice.playing and absf(AudioServer.get_bus_volume_db(music) - normal_music + 5.0) < 0.1,
		"The real tutorial line ducks music by 5 dB.")
	yard.pause_voice(true)
	await create_timer(0.45).timeout
	_check(absf(AudioServer.get_bus_volume_db(music) - normal_music) < 0.1 and not yard.outgoing_music.playing,
		"Pause releases ducking and the finished crossfade retires its old player.")
	yard.pause_voice(false)
	await create_timer(0.22).timeout
	settings["voice"] = 0.0
	yard.mix(settings)
	await create_timer(0.47).timeout
	_check(AudioServer.is_bus_mute(speech) and absf(AudioServer.get_bus_volume_db(music) - normal_music) < 0.1,
		"Muting voice prevents inaudible dialogue from ducking music.")
	settings["voice"] = 0.9
	yard.mix(settings)
	yard.hush()
	yard.play_ambience("rain")
	yard.set_pressure(true)
	await create_timer(0.52).timeout
	_check(yard.tension.playing and yard.tension.bus == &"Music" and yard.tension.volume_linear > 0.75,
		"Signal Watch fades in underneath regional music.")
	yard.set_pressure(false)
	await create_timer(0.50).timeout
	_check(not yard.tension.playing and yard.music.playing, "Reopening fades the pressure layer without stopping regional music.")
	for event in ["menu_move", "points", "bell", "pip_whistle", "arrival", "wheels", "alarm", "repair", "clear", "commendation", "retry"]:
		var stream := load(YardAudio.SFX % event) as AudioStream
		_check(stream != null and stream.get_length() >= 0.025, "%s is an imported playable effect." % event)
		yard.effect(event)
		await create_timer(0.60).timeout
	settings["master"] = 0.0
	yard.mix(settings)
	_check(AudioServer.is_bus_mute(master), "Master at zero mutes all audio buses.")
	recorder.set_recording_active(false)
	var recording := recorder.get_recording()
	if "--record-audio-mix" in OS.get_cmdline_user_args():
		_check(recording != null and recording.data.size() > 4096 and recording.save_to_wav("res://.scratch/store-mix") == OK,
			"The native mixer produced a measurable take.")
	AudioServer.remove_bus_effect(master, AudioServer.get_bus_effect_count(master) - 1)
	recording = null
	recorder = null
	line = null
	yard.stop_all()
	await create_timer(0.15).timeout
	yard.queue_free()
	await process_frame
	print("STORE AUDIO %d failures" % failures)
	quit(int(failures > 0))


func _check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr(message)
