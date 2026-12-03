class_name YardAds
extends Node

signal availability_changed(enabled: bool)
signal settled(rewarded: bool)
signal pause_requested(active: bool)
signal mute_requested(active: bool)
signal portal_mute_changed(muted: bool)

const PRE_START_TIMEOUT_SECONDS := 12.0
const ACTIVE_AD_SAFETY_TIMEOUT_SECONDS := 180.0

var provider: Provider = Provider.new()
var save: DispatchSave
var active := ""
var began := false
var muted_before := false
var _pre_start_timer: SceneTreeTimer
var _safety_timer: SceneTreeTimer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func configure(store: DispatchSave, next: Provider = null) -> void:
	save = store
	if next != null:
		if provider != null:
			if provider.availability_updated.is_connected(_on_provider_availability):
				provider.availability_updated.disconnect(_on_provider_availability)
			if provider.portal_mute_changed.is_connected(_on_portal_mute):
				provider.portal_mute_changed.disconnect(_on_portal_mute)
		provider = next
		provider.availability_updated.connect(_on_provider_availability)
		provider.portal_mute_changed.connect(_on_portal_mute)
	availability_changed.emit(available())


func _on_provider_availability(_enabled: bool) -> void:
	availability_changed.emit(available())


func _on_portal_mute(muted: bool) -> void:
	portal_mute_changed.emit(muted)


func available() -> bool:
	return provider.available() and active.is_empty()


func request_reward() -> bool:
	if not available() or not is_inside_tree():
		return false
	active = "%s-%d" % [Crypto.new().generate_random_bytes(12).hex_encode(), Time.get_ticks_usec()]
	var receipt := active
	began = false
	# Block gameplay progression and conflicting input from request through resolution.
	pause_requested.emit(true)
	availability_changed.emit(false)
	_pre_start_timer = get_tree().create_timer(PRE_START_TIMEOUT_SECONDS, true, false, true)
	_pre_start_timer.timeout.connect(_on_pre_start_timeout.bind(receipt), CONNECT_ONE_SHOT)
	_safety_timer = get_tree().create_timer(ACTIVE_AD_SAFETY_TIMEOUT_SECONDS, true, false, true)
	_safety_timer.timeout.connect(_finished.bind(false, receipt), CONNECT_ONE_SHOT)
	provider.request(_started.bind(receipt), _finished.bind(receipt))
	return true


func gameplay(running: bool) -> void:
	provider.gameplay(running)


func happytime() -> void:
	provider.happytime()


func _on_pre_start_timeout(receipt: String) -> void:
	# Bound pre-ad recovery without resuming gameplay while an ad is visibly playing.
	if receipt == active and not began:
		_finished(false, receipt)


func _started(receipt: String) -> void:
	if not is_inside_tree() or receipt != active or began:
		return
	began = true
	if mute_requested.get_connections().is_empty():
		var master := AudioServer.get_bus_index("Master")
		muted_before = AudioServer.is_bus_mute(master)
		AudioServer.set_bus_mute(master, true)
	else:
		mute_requested.emit(true)


func _finished(success: bool, receipt: String) -> void:
	if receipt != active or active.is_empty():
		return
	var started := began
	began = false
	active = ""
	if started:
		if mute_requested.get_connections().is_empty():
			AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted_before)
		else:
			mute_requested.emit(false)
	pause_requested.emit(false)
	availability_changed.emit(available())
	if not is_inside_tree():
		return
	settled.emit(success and started and save != null and save.ad_reward(receipt, 20))


func _exit_tree() -> void:
	if not active.is_empty():
		var started := began
		active = ""
		began = false
		if started:
			if mute_requested.get_connections().is_empty():
				AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted_before)
			else:
				mute_requested.emit(false)
		pause_requested.emit(false)


class Provider extends RefCounted:
	signal availability_updated(enabled: bool)
	signal portal_mute_changed(muted: bool)

	func available() -> bool:
		return false

	func request(_start: Callable, finish: Callable) -> void:
		finish.call(false)

	func gameplay(_running: bool) -> void:
		pass

	func happytime() -> void:
		pass


class MockProvider extends Provider:
	var outcome := "success"
	var enabled := true
	var deferred_finish: Callable

	func available() -> bool:
		return enabled

	func request(start: Callable, finish: Callable) -> void:
		match outcome:
			"success":
				start.call()
				finish.call(true)
			"duplicate":
				start.call()
				finish.call(true)
				finish.call(true)
			"cancel":
				start.call()
				finish.call(false)
			"delayed":
				start.call()
				deferred_finish = finish
			"never_start":
				deferred_finish = finish
			_:
				finish.call(false)
