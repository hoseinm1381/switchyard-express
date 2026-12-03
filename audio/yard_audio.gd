class_name YardAudio
extends Node

const MUSIC := "res://audio/music/%s.ogg"
const MUSIC_CATALOG := "res://audio/music/catalog.tsv"
const SFX := "res://audio/sfx/%s.ogg"
const AMBIENCE := "res://audio/ambience/%s.ogg"
const OUTCOMES := "res://audio/outcomes/%s.ogg"
const TARGET_LUFS := -18.0
const MAX_TRIM_DB := 6.0
const EFFECTS_POOL_SIZE := 10
const UI_POOL_SIZE := 4
const CUE_PRIORITY := {
	"alarm": 3,
	"collision": 3,
	"duck_collision": 3,
	"runaway": 3,
	"avalanche": 3,
	"arrival": 2,
	"repair": 2,
	"pip_whistle": 2,
	"bell": 1,
	"points": 0,
	"wheels": 0,
	"freight": 0,
	"menu_move": 0,
}
const VARIED_CUES := ["points", "wheels", "freight", "bell", "arrival", "repair", "menu_move"]

var music: AudioStreamPlayer
var outgoing_music: AudioStreamPlayer
var voice: AudioStreamPlayer
var ambience: AudioStreamPlayer
var tension: AudioStreamPlayer
var outcome: AudioStreamPlayer
var outcome_fade: Tween
var outcome_duck := 0.0
var effects: Array[AudioStreamPlayer] = []
var ui_effects: Array[AudioStreamPlayer] = []
var previous_music := ""
var effect_index := 0
var ui_index := 0
var playback_enabled := true
var _music_fade: Tween
var _voice_fade: Tween
var _tension_fade: Tween
var _under_pressure := false
var _duck_amount := 0.0
var _master_gain := 0.8
var _music_gain := 1.0
var _ambience_gain := 1.0
var _track_trim_db: Dictionary[String, float] = {}
var _sfx_cache: Dictionary[String, AudioStream] = {}
var _effect_priorities: PackedInt32Array = PackedInt32Array()
var _ui_priorities: PackedInt32Array = PackedInt32Array()
var _mute_reasons: Dictionary[StringName, bool] = {}
var _audio_rng := RandomNumberGenerator.new()
var _web_unlocked := not OS.has_feature("web")
var _pending_web_music := ""
var _voice_was_paused_before_focus := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	playback_enabled = DisplayServer.get_name() != "headless"
	_audio_rng.randomize()
	_load_music_trims()
	music = _player(&"Music")
	outgoing_music = _player(&"Music")
	voice = _player(&"Voice")
	voice.finished.connect(_duck_for_voice.bind(false))
	ambience = _player(&"Ambience")
	tension = _player(&"Music")
	outcome = _player(&"Effects")
	outcome.finished.connect(fade_outcome)
	_effect_priorities.resize(EFFECTS_POOL_SIZE)
	for i in range(EFFECTS_POOL_SIZE):
		effects.append(_player(&"Effects"))
		_effect_priorities[i] = -1
	_ui_priorities.resize(UI_POOL_SIZE)
	for i in range(UI_POOL_SIZE):
		ui_effects.append(_player(&"UI"))
		_ui_priorities[i] = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		set_mute_reason(&"focus", true)
		_voice_was_paused_before_focus = voice != null and voice.stream_paused
		if voice != null and voice.playing and not voice.stream_paused:
			pause_voice(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		set_mute_reason(&"focus", false)
		if voice != null and voice.playing and not _voice_was_paused_before_focus:
			pause_voice(false)


func _load_music_trims() -> void:
	if not FileAccess.file_exists(MUSIC_CATALOG):
		return
	for raw: String in FileAccess.get_file_as_string(MUSIC_CATALOG).split("\n", false):
		var fields := raw.strip_edges().split("\t")
		if fields.size() < 7:
			continue
		var track := fields[0].strip_edges()
		if track == "signal_watch" or not fields[6].is_valid_float():
			continue
		var lufs := float(fields[6])
		_track_trim_db[track] = clampf(TARGET_LUFS - lufs, -MAX_TRIM_DB, MAX_TRIM_DB)


func get_track_trim_db(track: String) -> float:
	return _track_trim_db.get(track, 0.0)


func _player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func set_mute_reason(reason: StringName, muted: bool) -> void:
	if muted:
		_mute_reasons[reason] = true
	else:
		_mute_reasons.erase(reason)
	_apply_master_bus()


func is_muted_for(reason: StringName) -> bool:
	return _mute_reasons.has(reason)


func unlock_web_audio() -> void:
	if _web_unlocked:
		return
	_web_unlocked = true
	if not playback_enabled:
		return
	var target := _pending_web_music if not _pending_web_music.is_empty() else previous_music
	_pending_web_music = ""
	if not target.is_empty() and (music == null or not music.playing):
		previous_music = ""
		play_music(target)


func mix(settings: Dictionary) -> void:
	_master_gain = settings["master"]
	_music_gain = settings["music"]
	_ambience_gain = settings["ambience"] * 0.46
	set_mute_reason(&"user_master", _master_gain <= 0.0)
	_apply_master_bus()
	_bus_level(&"Voice", settings["voice"])
	_bus_level(&"Effects", settings["effects"])
	if settings["effects"] <= 0.0:
		if outcome_fade != null:
			outcome_fade.kill()
		outcome.stop()
		_set_outcome_duck(0.0)
	_bus_level(&"UI", settings["ui_volume"])
	_set_duck_gain(_duck_amount)
	_duck_for_voice(voice.playing and not voice.stream_paused)


func _apply_master_bus() -> void:
	var index := AudioServer.get_bus_index(&"Master")
	if index < 0:
		return
	var muted := not _mute_reasons.is_empty() or _master_gain <= 0.0
	AudioServer.set_bus_mute(index, muted)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(_master_gain, 0.0001)))


func _bus_level(bus: StringName, gain: float, reduction := 0.0) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, gain <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(gain, 0.0001)) - reduction)


func play_region(region: int, endless: bool) -> void:
	play_music("endless" if endless else str(region + 1))


func play_music(track: String) -> void:
	if not _web_unlocked and OS.has_feature("web"):
		_pending_web_music = track
	if previous_music == track and (not playback_enabled or (music != null and music.playing)):
		return
	previous_music = track
	if not playback_enabled:
		return
	var file := MUSIC % track
	var song: AudioStreamOggVorbis
	if ResourceLoader.exists(file):
		song = load(file) as AudioStreamOggVorbis
	if _music_fade != null:
		_music_fade.kill()
	# Keep the louder source when a second transition interrupts a crossfade.
	if outgoing_music.playing and outgoing_music.stream == song:
		var original := outgoing_music
		outgoing_music = music
		music = original
	elif outgoing_music.playing and outgoing_music.volume_linear > music.volume_linear:
		music.stop()
	else:
		outgoing_music.stop()
		var incoming := outgoing_music
		outgoing_music = music
		music = incoming
	var target_linear := db_to_linear(_track_trim_db.get(track, 0.0))
	if song != null and (music.stream != song or not music.playing):
		song.loop = true
		music.stream = song
		music.volume_linear = 0.0001
		music.play()
	_music_fade = create_tween().set_parallel(true)
	_music_fade.tween_property(music, "volume_linear", target_linear, 0.62)
	_music_fade.tween_property(outgoing_music, "volume_linear", 0.0001, 0.62)
	_music_fade.chain().tween_callback(outgoing_music.stop)


func say(stream: AudioStream) -> float:
	voice.stop()
	voice.stream_paused = false
	if stream == null:
		_duck_for_voice(false)
		return 0.0
	if playback_enabled:
		voice.stream = stream
		voice.play()
		_duck_for_voice(true)
	return stream.get_length()


func play_ambience(track: String) -> void:
	ambience.stop()
	if not playback_enabled or track.is_empty():
		return
	var loop := load(AMBIENCE % track) as AudioStreamOggVorbis
	loop.loop = true
	ambience.stream = loop
	ambience.play()


func hush() -> void:
	voice.stop()
	voice.stream_paused = false
	_duck_for_voice(false)


func set_pressure(active: bool) -> void:
	if _under_pressure == active:
		return
	_under_pressure = active
	if not playback_enabled:
		return
	if _tension_fade != null:
		_tension_fade.kill()
	if active and not tension.playing:
		if tension.stream == null:
			var pulse := load(MUSIC % "signal_watch") as AudioStreamOggVorbis
			pulse.loop = true
			tension.stream = pulse
		tension.volume_linear = 0.0001
		tension.play()
	_tension_fade = create_tween()
	_tension_fade.tween_property(tension, "volume_linear", 0.82 if active else 0.0001, 0.45)
	if not active:
		_tension_fade.tween_callback(tension.stop)


func pause_voice(paused: bool) -> void:
	voice.stream_paused = paused
	_duck_for_voice(not paused and voice.playing)


func _duck_for_voice(speaking: bool) -> void:
	if not playback_enabled:
		return
	if _voice_fade != null:
		_voice_fade.kill()
	var duck := speaking and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Voice"))
	var target := 1.0 if duck else 0.0
	if not is_equal_approx(_duck_amount, target):
		_voice_fade = create_tween()
		_voice_fade.tween_method(_set_duck_gain, _duck_amount, target, 0.16 if duck else 0.38)


func _set_duck_gain(amount: float) -> void:
	_duck_amount = amount
	_bus_level(&"Music", _music_gain, maxf(5.0 * amount, 11.0 * outcome_duck))
	_bus_level(&"Ambience", _ambience_gain, maxf(3.0 * amount, 7.0 * outcome_duck))


func play_outcome(cue: StringName) -> void:
	if not playback_enabled or AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Effects")):
		return
	var file := OUTCOMES % cue
	if not ResourceLoader.exists(file):
		return
	if outcome_fade != null:
		outcome_fade.kill()
	outcome.stop()
	outcome.stream = load(file)
	outcome.volume_linear = 1.0
	outcome.play()
	outcome_fade = create_tween()
	outcome_fade.tween_method(_set_outcome_duck, outcome_duck, 1.0, 0.12)


func fade_outcome() -> void:
	if outcome_duck <= 0.0 or not playback_enabled:
		return
	if outcome_fade != null:
		outcome_fade.kill()
	outcome_fade = create_tween().set_parallel(true)
	outcome_fade.tween_property(outcome, "volume_linear", 0.0, 0.16)
	outcome_fade.tween_method(_set_outcome_duck, outcome_duck, 0.0, 0.36)
	outcome_fade.chain().tween_callback(outcome.stop)


func _set_outcome_duck(amount: float) -> void:
	outcome_duck = amount
	_set_duck_gain(_duck_amount)


func stop_all() -> void:
	for fade: Tween in [_music_fade, _voice_fade, _tension_fade, outcome_fade]:
		if fade != null:
			fade.kill()
	_under_pressure = false
	_set_outcome_duck(0.0)
	var players: Array[AudioStreamPlayer] = [music, outgoing_music, voice, ambience, tension, outcome]
	players.append_array(effects)
	players.append_array(ui_effects)
	for player: AudioStreamPlayer in players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null


func _exit_tree() -> void:
	stop_all()


func effect(event: String, gain := 1.0, pitch := 1.0, interface_action := false) -> void:
	if not playback_enabled:
		return
	var file := SFX % event
	var stream: AudioStream = _sfx_cache.get(file)
	if stream == null:
		if not ResourceLoader.exists(file):
			return
		stream = load(file) as AudioStream
		if stream == null:
			return
		_sfx_cache[file] = stream
	var is_ui := interface_action or event == "menu_move"
	var priority := int(CUE_PRIORITY.get(event, 1))
	var slot := _allocate_slot(ui_effects if is_ui else effects, _ui_priorities if is_ui else _effect_priorities, priority, is_ui)
	if slot < 0:
		return
	var player := ui_effects[slot] if is_ui else effects[slot]
	var pitch_jitter := _audio_rng.randf_range(0.965, 1.035) if event in VARIED_CUES else 1.0
	var gain_jitter := _audio_rng.randf_range(0.94, 1.04) if event in VARIED_CUES else 1.0
	player.bus = &"UI" if is_ui else &"Effects"
	player.volume_linear = clampf(gain * gain_jitter, 0.0, 1.25)
	player.pitch_scale = maxf(0.25, pitch * pitch_jitter)
	player.stream = stream
	player.play()


func _allocate_slot(pool: Array[AudioStreamPlayer], priorities: PackedInt32Array, priority: int, is_ui: bool) -> int:
	for i in range(pool.size()):
		if not pool[i].playing:
			priorities[i] = priority
			return i
	var best_slot := -1
	var lowest_priority := priority
	var start := ui_index if is_ui else effect_index
	for offset in range(pool.size()):
		var idx := (start + offset) % pool.size()
		if priorities[idx] <= lowest_priority:
			lowest_priority = priorities[idx]
			best_slot = idx
	if best_slot < 0:
		return -1
	if is_ui:
		ui_index = (best_slot + 1) % pool.size()
	else:
		effect_index = (best_slot + 1) % pool.size()
	priorities[best_slot] = priority
	return best_slot
