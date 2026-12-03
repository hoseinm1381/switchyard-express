class_name CrazyGamesProvider
extends YardAds.Provider

const URL := "https://sdk.crazygames.com/crazygames-sdk-v3.js"

var sdk: JavaScriptObject
var initialized := false
var inventory_available := false
var playing := false
var portal_muted := false
var _load_callback: JavaScriptObject
var _failed_callback: JavaScriptObject
var _ready_callback: JavaScriptObject
var _adblock_callback: JavaScriptObject
var _settings_callback: JavaScriptObject
var _request_callback_refs: Array[JavaScriptObject] = []


static func eligible() -> bool:
	if not OS.has_feature("web"):
		return false
	var window := JavaScriptBridge.get_interface("window")
	var hostname := String(window.location.hostname)
	var params: JavaScriptObject = JavaScriptBridge.create_object("URLSearchParams", window.location.search)
	if hostname in ["127.0.0.1", "localhost"]:
		return params.has("crazygames_preview")
	var referrer := String(window.document.referrer)
	if not referrer.is_empty():
		var origin: JavaScriptObject = JavaScriptBridge.create_object("URL", referrer)
		var parent: String = origin.hostname
		return _portal(hostname) or _portal(parent)
	return _portal(hostname)


static func _portal(host: String) -> bool:
	return host == "crazygames.com" or host.ends_with(".crazygames.com")


func connect_sdk() -> void:
	_failed_callback = JavaScriptBridge.create_callback(_sdk_failed)
	if JavaScriptBridge.get_interface("CrazyGames") != null:
		_initialize_sdk([])
		return
	var document := JavaScriptBridge.get_interface("document")
	var script: JavaScriptObject = document.createElement("script")
	script.src = URL
	script.async = true
	_load_callback = JavaScriptBridge.create_callback(_initialize_sdk)
	script.onload = _load_callback
	script.onerror = _failed_callback
	document.head.appendChild(script)


func available() -> bool:
	if not initialized or not inventory_available:
		return false
	# Local QA still exercises the rewarded path. The Basic Launch package keeps
	# gameplay telemetry and suppresses production ads until Full Launch.
	return String(sdk.environment) == "local" or not OS.has_feature("crazygames_basic")


func request(start: Callable, finish: Callable) -> void:
	if not available():
		finish.call(false)
		return
	var handlers: JavaScriptObject = JavaScriptBridge.create_object("Object")
	var did_start := JavaScriptBridge.create_callback(func(_args: Array) -> void: start.call())
	var did_finish := JavaScriptBridge.create_callback(_complete.bind(true, finish))
	var did_fail := JavaScriptBridge.create_callback(_complete.bind(false, finish))
	_request_callback_refs.assign([handlers, did_start, did_finish, did_fail])
	handlers.adStarted = did_start
	handlers.adError = did_fail
	handlers.adFinished = did_finish
	sdk.ad.requestAd("rewarded", handlers)


func gameplay(running: bool) -> void:
	if playing == running:
		return
	playing = running
	if not initialized:
		return
	if playing:
		sdk.game.gameplayStart()
	else:
		sdk.game.gameplayStop()


func happytime() -> void:
	if initialized and sdk != null and sdk.game != null:
		sdk.game.happytime()


func _initialize_sdk(_arguments: Array) -> void:
	var root := JavaScriptBridge.get_interface("CrazyGames")
	if root == null:
		_sdk_failed([])
		return
	sdk = root.SDK
	if sdk == null:
		_sdk_failed([])
		return
	_ready_callback = JavaScriptBridge.create_callback(_sdk_ready)
	var promise: JavaScriptObject = sdk.init()
	if promise != null:
		promise.then(_ready_callback, _failed_callback)


func _sdk_ready(_arguments: Array) -> void:
	initialized = sdk != null and String(sdk.environment) in ["local", "crazygames"]
	if initialized:
		inventory_available = true
		_sync_portal_settings()
		_adblock_callback = JavaScriptBridge.create_callback(_check_adblock)
		var blocked: JavaScriptObject = sdk.ad.hasAdblock()
		if blocked != null:
			blocked.then(_adblock_callback, _failed_callback)
		if playing:
			sdk.game.gameplayStart()
	availability_updated.emit(available())


func _sync_portal_settings() -> void:
	if sdk == null or sdk.game == null:
		return
	var settings: Variant = sdk.game.settings
	if settings is JavaScriptObject and settings.muteAudio != null:
		portal_muted = bool(settings.muteAudio)
		portal_mute_changed.emit(portal_muted)
	if sdk.game.addSettingsChangeListener != null:
		_settings_callback = JavaScriptBridge.create_callback(_on_settings_changed)
		sdk.game.addSettingsChangeListener(_settings_callback)


func _on_settings_changed(arguments: Array) -> void:
	if arguments.is_empty() or not (arguments[0] is JavaScriptObject):
		return
	var settings := arguments[0] as JavaScriptObject
	if settings.muteAudio != null:
		portal_muted = bool(settings.muteAudio)
		portal_mute_changed.emit(portal_muted)


func _sdk_failed(_arguments: Array) -> void:
	initialized = false
	inventory_available = false
	availability_updated.emit(false)


func _check_adblock(arguments: Array) -> void:
	if not arguments.is_empty() and arguments[0] == true:
		inventory_available = false
	availability_updated.emit(available())


func _complete(arguments: Array, completed: bool, finish: Callable) -> void:
	if not completed and not arguments.is_empty() and arguments[0] is JavaScriptObject:
		var failure := arguments[0] as JavaScriptObject
		if String(failure.code) in ["adsDisabled", "adblock"]:
			inventory_available = false
			availability_updated.emit(false)
	finish.call(completed)
