class_name DispatchSave
extends RefCounted

const VERSION := 1
const RESOLUTION_SCALES := [1.0, 0.85, 0.75, 0.5]
const DEFAULT_SETTINGS := {"master": 0.8, "music": 0.42, "voice": 0.9, "effects": 0.78,
	"ambience": 0.78, "ui_volume": 0.78,
	"subtitles": true, "contrast": false, "motion": true, "relaxed": false, "text_scale": 1.0, "lang": "en",
	"voice_lang": "en", "dispatch_keys": DispatchKeys.DEFAULTS, "key_labels": false, "resolution_scale": 1.0}

var state: Dictionary
var warning := false
var warnings: Dictionary[StringName, bool] = {}
var read_only := false
var location: String


func _init(path := "user://dispatch.save") -> void:
	location = path
	state = _blank()
	if FileAccess.file_exists(location) or FileAccess.file_exists(location + ".backup"):
		var inspect := _inspect_raw(location)
		if inspect.get("future", false):
			read_only = true
			_set_warning(&"future_version", true)
			return
		var primary := _load(location)
		if primary.is_empty():
			var backup_inspect := _inspect_raw(location + ".backup")
			if backup_inspect.get("future", false):
				read_only = true
				_set_warning(&"future_version", true)
				return
			primary = _load(location + ".backup")
			_set_warning(&"unreadable" if primary.is_empty() else &"backup_recovered", true)
		if not primary.is_empty():
			state = primary


func _set_warning(reason: StringName, active: bool) -> void:
	if active:
		warnings[reason] = true
	else:
		warnings.erase(reason)
	warning = not warnings.is_empty()


func coins() -> int:
	return int(state["coins"])


func next_mission() -> int:
	for index in range(48):
		if not state["missions"].has(str(index)):
			return index
	return 47


func mission_stars(index: int) -> int:
	return int(state["missions"].get(str(index), {}).get("stars", 0))


func settle(index: int, model: RailDispatch) -> int:
	if index < 0 or index >= 48 or not model.won:
		return 0
	var draft: Dictionary = state.duplicate(true)
	var stored: Dictionary = draft["missions"].get(str(index), {})
	var previous := int(stored.get("stars", 0))
	var new_stars := model.stars()
	var reward := 50 if previous == 0 else 0
	if previous < 2 and new_stars >= 2:
		reward += 20
	if previous < 3 and new_stars == 3:
		reward += 30
	if not stored.get("challenge", false) and model.optional_complete():
		reward += 15
	if previous == 0 and index % 8 == 7:
		reward += 150
		for id: String in RailCatalog.AWARDS:
			if RailCatalog.AWARDS[id] == (index + 1) / 8 and id not in draft["owned"]:
				draft["owned"].append(id)
	var revision := int(model.data.get("record_revision", 1))
	var stored_revision := int(stored.get("record_revision", 1))
	if not stored.is_empty() and stored_revision != revision:
		var earlier: Dictionary = stored.get_or_add("earlier_timings", {})
		earlier[str(stored_revision)] = stored.get("time", model.time)
		stored["time"] = earlier.get(str(revision), model.time)
		earlier.erase(str(revision))
	stored["stars"] = maxi(previous, new_stars)
	stored["challenge"] = stored.get("challenge", false) or model.optional_complete()
	stored["time"] = minf(model.time, float(stored.get("time", model.time)))
	if revision > 1 or stored.has("record_revision"):
		stored["record_revision"] = revision
	draft["missions"][str(index)] = stored
	var stats: Dictionary = draft["stats"]
	stats["deliveries"] = int(stats.get("deliveries", 0)) + model.deliveries
	stats["streak"] = maxi(int(stats.get("streak", 0)), model.best_streak)
	stats["repairs"] = int(stats.get("repairs", 0)) + model.repairs
	if model.emergency_uses == 0:
		stats["no_stop"] = 1
	draft["coins"] = int(draft["coins"]) + reward
	return reward if _commit(draft) else 0


func settle_endless(index: int, model: RailDispatch) -> int:
	if index < 0 or index > Operations.FESTIVAL_MAP or model.deliveries <= 0:
		return 0
	var draft: Dictionary = state.duplicate(true)
	var map_record: Dictionary = draft["endless"].get(str(index), {})
	var festival: bool = index == Operations.FESTIVAL_MAP and model.data.get("festival", false)
	var record: Dictionary = map_record.get("festival", {}) if festival else map_record
	var previous_milestone := int(record.get("paid", 0))
	var milestone := maxi(previous_milestone, mini(7, model.deliveries / 5))
	var reward := (milestone - previous_milestone) * 23
	record["score"] = maxi(model.score, int(record.get("score", 0)))
	record["deliveries"] = maxi(model.deliveries, int(record.get("deliveries", 0)))
	record["time"] = maxf(model.time, float(record.get("time", 0)))
	record["streak"] = maxi(model.best_streak, int(record.get("streak", 0)))
	record["paid"] = milestone
	if festival:
		map_record["festival"] = record
	draft["endless"][str(index)] = map_record
	var stats: Dictionary = draft["stats"]
	stats["deliveries"] = int(stats.get("deliveries", 0)) + model.deliveries
	stats["streak"] = maxi(int(stats.get("streak", 0)), model.best_streak)
	stats["repairs"] = int(stats.get("repairs", 0)) + model.repairs
	draft["coins"] = int(draft["coins"]) + reward
	return reward if _commit(draft) else 0


func endless_record(index: int, festival := false) -> Dictionary:
	var record: Dictionary = state["endless"].get(str(index), {})
	return record.get("festival", {}) if festival else record


func buy(id: String) -> bool:
	var item := RailCatalog.item(id)
	if item.is_empty() or owns(id) or int(item["price"]) == 0 or coins() < int(item["price"]):
		return false
	var draft: Dictionary = state.duplicate(true)
	draft["coins"] = coins() - int(item["price"])
	draft["owned"].append(id)
	draft["stats"]["purchases"] = int(draft["stats"].get("purchases", 0)) + 1
	return _commit(draft)


func owns(id: String) -> bool:
	return id in state["owned"]


func equip(id: String) -> bool:
	if not owns(id):
		return false
	var group := str(RailCatalog.item(id)["group"])
	var draft: Dictionary = state.duplicate(true)
	if draft["equipped"].get(group, "") == id:
		draft["equipped"].erase(group)
	else:
		draft["equipped"][group] = id
	return _commit(draft)


func favorite(id: String) -> bool:
	if RailCatalog.item(id).is_empty():
		return false
	var draft: Dictionary = state.duplicate(true)
	if id in draft["favorites"]:
		draft["favorites"].erase(id)
	else:
		draft["favorites"].append(id)
	return _commit(draft)


func setting(key: String, value: Variant) -> bool:
	if not DEFAULT_SETTINGS.has(key) or (key == "resolution_scale" and value not in RESOLUTION_SCALES):
		return false
	var draft: Dictionary = state.duplicate(true)
	draft["settings"][key] = DispatchKeys.validate(value) if key == "dispatch_keys" else value
	return _commit(draft)


func ad_reward(receipt: String, amount: int) -> bool:
	if receipt.length() > 96 or receipt.is_empty() or amount <= 0 or amount > 30 or state["receipts"].has(receipt):
		return false
	var draft: Dictionary = state.duplicate(true)
	draft["receipts"].append(receipt)
	draft["coins"] = coins() + amount
	return _commit(draft)


func appearance() -> Dictionary:
	var look: Dictionary = state["equipped"].duplicate()
	look["part_overrides"] = state.get("engine_parts", {}).duplicate()
	return look


func fit_engine_parts(id: String, mask: int) -> bool:
	if mask < 0 or mask >= 64 or (not id.is_empty() and (not owns(id) or RailCatalog.item(id).get("group") != 0)):
		return false
	var draft: Dictionary = state.duplicate(true)
	var overrides: Dictionary = draft.get_or_add("engine_parts", {})
	overrides[id] = mask
	return _commit(draft)


func reset() -> bool:
	if not _commit(_blank()):
		return false
	# The old progress must never be restored after an explicit reset.
	return _write(location + ".backup", state)


func _commit(next: Dictionary) -> bool:
	if read_only:
		_set_warning(&"future_version", true)
		return false
	_update_achievements(next)
	var staged := location + ".tmp"
	if not _write(staged, next):
		_set_warning(&"write", true)
		return false
	if not _load(location).is_empty() and not _write(location + ".backup", state):
		DirAccess.remove_absolute(staged)
		_set_warning(&"write", true)
		return false
	if DirAccess.rename_absolute(staged, location) != OK:
		DirAccess.remove_absolute(staged)
		_set_warning(&"write", true)
		return false
	state = next
	_set_warning(&"write", false)
	_set_warning(&"backup_recovered", false)
	_set_warning(&"unreadable", false)
	if OS.has_feature("web"):
		# Persist the final path after the staged replacement completes.
		JavaScriptBridge.force_fs_sync()
	return true


static func _inspect_raw(file_path: String) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null or file.get_length() < 33 or file.get_length() > 4194304:
		return {}
	var digest := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length() - 32)
	if _digest(bytes) != digest:
		return {}
	var next: Variant = bytes_to_var(bytes)
	if typeof(next) != TYPE_DICTIONARY:
		return {}
	var ver := int(next.get("version", -1))
	return {"version": ver, "future": ver > VERSION}


static func _migrate(next: Dictionary) -> Dictionary:
	var ver := int(next.get("version", -1))
	if ver < 1 or ver > VERSION:
		return {}
	# Conservatively separate Festival paid milestones from normal Map 4 without double-paying.
	if next.get("endless") is Dictionary:
		var map4: Variant = next["endless"].get(str(Operations.FESTIVAL_MAP))
		if map4 is Dictionary and map4.get("festival") is Dictionary:
			var fest: Dictionary = map4["festival"]
			if not fest.has("paid"):
				var fest_deliveries := int(fest.get("deliveries", 0))
				var shared_paid := int(map4.get("paid", 0))
				fest["paid"] = mini(shared_paid, mini(7, fest_deliveries / 5))
	next["version"] = VERSION
	return next


static func _write(file_path: String, next: Dictionary) -> bool:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return false
	var bytes := var_to_bytes(next)
	var digest := _digest(bytes)
	file.store_buffer(digest)
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok


static func _load(file_path: String) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null or file.get_length() < 33 or file.get_length() > 4194304:
		return {}
	var digest := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length() - 32)
	if _digest(bytes) != digest:
		return {}
	var raw: Variant = bytes_to_var(bytes)
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var next := _migrate(raw)
	if next.is_empty():
		return {}
	var baseline := _blank()
	for key: String in baseline:
		if not next.has(key) or typeof(next[key]) != typeof(baseline[key]):
			return {}
	if next["coins"] < 0 or next["coins"] > 10000000:
		return {}
	var valid_owned: Array = []
	for id: Variant in next["owned"]:
		if typeof(id) == TYPE_STRING and not RailCatalog.item(id).is_empty() and id not in valid_owned:
			valid_owned.append(id)
	next["owned"] = valid_owned
	var valid_favorites: Array = []
	for id: Variant in next["favorites"]:
		if typeof(id) == TYPE_STRING and not RailCatalog.item(id).is_empty() and id not in valid_favorites:
			valid_favorites.append(id)
	next["favorites"] = valid_favorites
	var valid_equipped: Dictionary = {}
	for group: Variant in next["equipped"]:
		var id: Variant = next["equipped"][group]
		if group is String and id is String and id in valid_owned and str(RailCatalog.item(id).get("group", -1)) == group:
			valid_equipped[group] = id
	next["equipped"] = valid_equipped
	for id: Variant in next["missions"]:
		if not id is String:
			return {}
		var result: Variant = next["missions"][id]
		if not id.is_valid_int() or int(id) < 0 or int(id) >= 48 \
				or typeof(result) != TYPE_DICTIONARY or result.get("stars") not in [1, 2, 3]:
			return {}
		if not result.has("challenge"):
			result["challenge"] = false
		if result.has("earlier_timings") and not result["earlier_timings"] is Dictionary:
			return {}
	var valid_endless: Dictionary = {}
	for key: Variant in next["endless"]:
		if key is String and key.is_valid_int() and int(key) >= 0 and int(key) <= Operations.FESTIVAL_MAP \
				and next["endless"][key] is Dictionary:
			valid_endless[key] = next["endless"][key]
	next["endless"] = valid_endless
	var valid_achievements: Array = []
	for badge: Variant in next["achievements"]:
		if badge is String and badge not in valid_achievements:
			valid_achievements.append(badge)
	next["achievements"] = valid_achievements
	var valid_receipts: Array = []
	for receipt: Variant in next["receipts"]:
		if receipt is String and not receipt.is_empty() and receipt.length() <= 96 and receipt not in valid_receipts:
			valid_receipts.append(receipt)
	next["receipts"] = valid_receipts
	var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
	for key: String in settings:
		var setting_value: Variant = next["settings"].get(key)
		if typeof(setting_value) == typeof(settings[key]):
			settings[key] = setting_value
	# Older profiles used Effects for these buses too.
	for key: String in ["ambience", "ui_volume"]:
		if not next["settings"].has(key):
			settings[key] = settings["effects"]
	for key: String in ["master", "music", "voice", "effects", "ambience", "ui_volume"]:
		settings[key] = clampf(settings[key], 0.0, 1.0)
	settings["text_scale"] = clampf(settings["text_scale"], 0.85, 1.35)
	if settings["resolution_scale"] not in RESOLUTION_SCALES:
		settings["resolution_scale"] = DEFAULT_SETTINGS["resolution_scale"]
	settings["dispatch_keys"] = DispatchKeys.validate(settings["dispatch_keys"])
	next["settings"] = settings
	var parts: Dictionary = {}
	var stored_parts: Variant = next.get("engine_parts")
	if stored_parts is Dictionary:
		for id: Variant in stored_parts:
			var mask: Variant = stored_parts[id]
			if id is String and mask is int and mask >= 0 and mask < 64 \
					and (id.is_empty() or (id in next["owned"] and RailCatalog.item(id).get("group") == 0)):
				parts[id] = mask
	next["engine_parts"] = parts
	return next


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	return hashing.finish()


static func _blank() -> Dictionary:
	return {"version": VERSION, "coins": 0, "missions": {}, "endless": {}, "owned": [],
		"equipped": {}, "favorites": [], "achievements": [], "stats": {}, "receipts": [],
		"settings": DEFAULT_SETTINGS.duplicate(true)}


static func _update_achievements(next: Dictionary) -> void:
	var stats: Dictionary = next["stats"].duplicate()
	var missions: Dictionary = next["missions"]
	stats["clears"] = missions.size()
	stats["perfect"] = 0
	stats["chapters"] = 0
	stats["challenges"] = 0
	stats["stars"] = 0
	for id: String in missions:
		var result: Dictionary = missions[id]
		stats["stars"] += int(result["stars"])
		stats["perfect"] += int(result["stars"] == 3)
		stats["chapters"] += int(int(id) % 8 == 7)
		stats["challenges"] += int(result["challenge"])
	stats["owned"] = next["owned"].size()
	stats["equipped"] = next["equipped"].size()
	stats["favorites"] = next["favorites"].size()
	stats["maps"] = next["endless"].size()
	stats["runaway"] = int(missions.has("36"))
	stats["restoration"] = int(missions.has("41"))
	stats["midnight"] = int(missions.has("46"))
	stats["last"] = int(missions.has("47"))
	next["achievements"].append_array(Commendations.earned(stats, next["achievements"]))
