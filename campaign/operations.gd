class_name Operations
extends RefCounted

const FILE := "res://campaign/operations.txt"
const TIMETABLE := "res://campaign/timetables.txt"
const ShiftFeatures := preload("res://campaign/shift_features.gd")
const COMMUNITY_FILE := "res://campaign/community.txt"
const ENDLESS_FILE := "res://campaign/endless.txt"
const FESTIVAL_MAP := 4
const SHIFTS_PER_CHAPTER := 8
const FINAL_CHAPTER := 5
const GRID := {
	"A": [75, 115], "B": [72, 244], "C": [78, 377],
	"D": [270, 120], "E": [248, 241], "F": [256, 378],
	"G": [490, 94], "H": [475, 232], "I": [493, 391],
	"U": [710, 96], "M": [725, 239], "L": [711, 386],
}
const DUCK_PARADE_GRID := {
	"A": [66, 201], "D": [174, 201], "J": [281, 201],
	"E": [289, 350], "F": [407, 350], "G": [529, 201],
	"H": [579, 201], "I": [633, 248],
	"U": [746, 91], "M": [746, 248], "L": [746, 410],
}
const LAYOUT_GRIDS := {
	"L01_BRANCH_FORK": {
		"A": [78, 148], "B": [76, 272], "C": [84, 386],
		"D": [276, 154], "E": [318, 256], "F": [248, 368],
		"G": [508, 122], "H": [496, 244], "I": [512, 376],
		"U": [716, 110], "M": [726, 252], "L": [704, 388],
	},
	"L02_DUCK_BYPASS": DUCK_PARADE_GRID,
	"L03_PARALLEL_PASS": {
		"A": [70, 112], "B": [72, 248], "C": [74, 382],
		"D": [232, 116], "E": [266, 248], "F": [238, 374],
		"G": [498, 108], "H": [482, 248], "I": [498, 380],
		"U": [724, 104], "M": [726, 248], "L": [720, 386],
	},
	"L04_DIAMOND_CROSS": {
		"A": [74, 98], "B": [68, 242], "C": [74, 388],
		"D": [254, 152], "E": [310, 244], "F": [254, 336],
		"G": [502, 152], "H": [454, 244], "I": [502, 338],
		"U": [718, 102], "M": [730, 244], "L": [718, 386],
	},
	"L05_RIVER_BRIDGE": {
		"A": [72, 118], "B": [76, 254], "C": [80, 386],
		"D": [252, 126], "E": [238, 260], "F": [250, 386],
		"G": [474, 108], "H": [478, 252], "I": [484, 388],
		"U": [724, 104], "M": [718, 252], "L": [706, 388],
	},
	"L06_SINGLE_TUNNEL": {
		"A": [68, 126], "B": [74, 248], "C": [68, 376],
		"D": [216, 146], "E": [316, 246], "F": [224, 366],
		"G": [498, 246], "H": [540, 146], "I": [518, 366],
		"U": [722, 112], "M": [726, 248], "L": [722, 384],
	},
	"L07_SWITCHBACK_GRADE": {
		"A": [72, 104], "B": [76, 232], "C": [72, 388],
		"D": [256, 108], "E": [284, 224], "F": [232, 364],
		"G": [488, 96], "H": [498, 212], "I": [452, 364],
		"U": [718, 96], "M": [724, 222], "L": [712, 388],
	},
	"L08_VIADUCT_SPINE": {
		"A": [70, 112], "B": [70, 244], "C": [70, 382],
		"D": [214, 134], "E": [298, 244], "F": [214, 362],
		"G": [504, 126], "H": [504, 244], "I": [504, 368],
		"U": [724, 104], "M": [730, 244], "L": [724, 384],
	},
	"L09_CITY_THROAT": {
		"A": [74, 112], "B": [70, 242], "C": [74, 378],
		"D": [248, 138], "E": [280, 242], "F": [248, 348],
		"G": [474, 114], "H": [468, 242], "I": [474, 370],
		"U": [716, 102], "M": [726, 242], "L": [716, 384],
	},
	"L10_ROUNDHOUSE_TURNTABLE": {
		"A": [74, 114], "B": [72, 244], "C": [74, 376],
		"D": [224, 146], "E": [368, 244], "F": [224, 346],
		"G": [536, 118], "H": [546, 244], "I": [536, 370],
		"U": [722, 100], "M": [730, 244], "L": [722, 388],
	},
	"L11_FLOODPLAIN_DELTA": {
		"A": [72, 106], "B": [76, 238], "C": [72, 382],
		"D": [254, 112], "E": [274, 250], "F": [246, 378],
		"G": [486, 102], "H": [484, 250], "I": [496, 388],
		"U": [718, 96], "M": [722, 244], "L": [714, 392],
	},
	"L12_HEARTLINE_CONCOURSE": {
		"A": [70, 114], "B": [72, 244], "C": [70, 378],
		"D": [238, 118], "E": [288, 244], "F": [242, 374],
		"G": [456, 102], "H": [498, 224], "I": [512, 368],
		"U": [676, 96], "M": [726, 238], "L": [702, 390],
	},
}
const MISSION_LAYOUT_FAMILIES := [
	"L01_BRANCH_FORK", "L01_BRANCH_FORK", "L02_DUCK_BYPASS", "L01_BRANCH_FORK",
	"L03_PARALLEL_PASS", "L05_RIVER_BRIDGE", "L03_PARALLEL_PASS", "L04_DIAMOND_CROSS",
	"L05_RIVER_BRIDGE", "L05_RIVER_BRIDGE", "L03_PARALLEL_PASS", "L05_RIVER_BRIDGE",
	"L05_RIVER_BRIDGE", "L04_DIAMOND_CROSS", "L04_DIAMOND_CROSS", "L05_RIVER_BRIDGE",
	"L07_SWITCHBACK_GRADE", "L06_SINGLE_TUNNEL", "L06_SINGLE_TUNNEL", "L07_SWITCHBACK_GRADE",
	"L07_SWITCHBACK_GRADE", "L07_SWITCHBACK_GRADE", "L08_VIADUCT_SPINE", "L06_SINGLE_TUNNEL",
	"L09_CITY_THROAT", "L03_PARALLEL_PASS", "L10_ROUNDHOUSE_TURNTABLE", "L09_CITY_THROAT",
	"L09_CITY_THROAT", "L04_DIAMOND_CROSS", "L09_CITY_THROAT", "L10_ROUNDHOUSE_TURNTABLE",
	"L11_FLOODPLAIN_DELTA", "L11_FLOODPLAIN_DELTA", "L11_FLOODPLAIN_DELTA", "L04_DIAMOND_CROSS",
	"L11_FLOODPLAIN_DELTA", "L11_FLOODPLAIN_DELTA", "L11_FLOODPLAIN_DELTA", "L08_VIADUCT_SPINE",
	"L12_HEARTLINE_CONCOURSE", "L12_HEARTLINE_CONCOURSE", "L10_ROUNDHOUSE_TURNTABLE", "L12_HEARTLINE_CONCOURSE",
	"L12_HEARTLINE_CONCOURSE", "L11_FLOODPLAIN_DELTA", "L12_HEARTLINE_CONCOURSE", "L12_HEARTLINE_CONCOURSE",
]
const ENDLESS_LAYOUT_FAMILIES := [
	"L09_CITY_THROAT", "L05_RIVER_BRIDGE", "L08_VIADUCT_SPINE", "L10_ROUNDHOUSE_TURNTABLE", "L12_HEARTLINE_CONCOURSE"
]
static var _endless_rows: Array[PackedStringArray] = []
var missions: Array[Dictionary] = []


static func chapter_final_mission(chapter: int) -> int:
	return (chapter + 1) * SHIFTS_PER_CHAPTER - 1


func _init() -> void:
	var region := -1
	for raw: String in FileAccess.get_file_as_string(FILE).split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("##"):
			region += 1
		elif not line.is_empty() and not line.begins_with("#"):
			var mission := _parse(line, missions.size(), region)
			var feature: Dictionary = ShiftFeatures.FEATURES.get(missions.size() + 1, {})
			if not feature.is_empty():
				mission["shift_feature"] = feature
			missions.append(mission)
	for raw: String in FileAccess.get_file_as_string(TIMETABLE).split("\n", false):
		var line := raw.strip_edges()
		if not line.is_empty() and not line.begins_with("#"):
			_add_phases(line)
	for raw: String in FileAccess.get_file_as_string(COMMUNITY_FILE).split("\n", false):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var fields := line.split("|")
		var index := int(fields[0]) - 1
		missions[index]["delivery"] = {"service": fields[1].strip_edges(), "stop": fields[2].strip_edges(),
			"prop": fields[3].strip_edges()}
		missions[index]["delivery_receipt"] = fields[4].strip_edges()


static func community_delivery(definition: Dictionary, train: RailTrain, station: String) -> bool:
	var delivery: Dictionary = definition.get("delivery", {})
	return train.service == delivery.get("service", "") and station == delivery.get("stop", "")


static func delivery_receipt(definition: Dictionary) -> String:
	return Strap.content(String(definition["locale_id"]) + ".delivery", definition["delivery_receipt"])


static func endless_map(index: int, festival := false) -> Dictionary:
	if _endless_rows.is_empty():
		for raw: String in FileAccess.get_file_as_string(ENDLESS_FILE).split("\n", false):
			var line := raw.strip_edges()
			if not line.is_empty() and not line.begins_with("#"):
				_endless_rows.append(line.split("|"))
	var row := _endless_rows[index]
	var region := index if index < 4 else 5
	var raw := "%s | | %s | %s | | %s | clean:20"
	var data := _parse(raw % [row[0], row[1], row[2], row[5]], index, region, ENDLESS_LAYOUT_FAMILIES[index])
	data["locale_id"] = "endless.%d" % (index + 1)
	data["seeds"] = Array(row[3].strip_edges().split(" ", false))
	data["rotating"] = Array(row[4].strip_edges().split(" ", false))
	if index == FESTIVAL_MAP and festival:
		data["festival"] = true
	return data


static func _parse(line: String, index: int, region: int, family_override := "") -> Dictionary:
	var fields := line.split("|")
	var routes := fields[2].strip_edges().split(";", false)
	var stations: Dictionary[String, String] = {}
	var points: Dictionary[String, Array] = {}
	var family: String = family_override if not family_override.is_empty() else (
		str(MISSION_LAYOUT_FAMILIES[index]) if index >= 0 and index < MISSION_LAYOUT_FAMILIES.size() else "L01_BRANCH_FORK")
	var data := {
		"id": index, "region": region, "title": fields[0].strip_edges(), "locale_id": "mission.%02d" % (index + 1),
		"brief": fields[1].strip_edges(), "routes": routes, "stations": stations, "layout_family": family,
		"points": points, "trains": [], "hazards": [], "signals": {}, "slow": {},
	}
	var parade := family == "L02_DUCK_BYPASS"
	var grid: Dictionary = LAYOUT_GRIDS.get(family, GRID)
	for route: String in routes:
		for node: String in route.split(" ", false):
			points[node] = grid[node]
	if parade:
		data["authored_turnouts"] = true
	for station: String in fields[3].split(";", false):
		# Each stop is specified in a compact 'U:Station Name' list.
		var chunks := station.strip_edges().split(" ")
		var last := ""
		for word: String in chunks:
			if word.length() > 2 and word[1] == ":":
				last = word[0]
				stations[last] = word.substr(2)
			elif not last.is_empty():
				stations[last] += " " + word
	_add_services(data, fields[4].strip_edges(), 0.0)
	for modifier: String in fields[5].split(";", false):
		var rule := modifier.strip_edges()
		if not rule.is_empty():
			_apply(data, rule.split(":"))
	var challenge := fields[6].strip_edges().split(":")
	data["challenge"] = challenge[0]
	data["target"] = float(challenge[1])
	return data


func _add_phases(line: String) -> void:
	var fields := line.split("|")
	var mission := int(fields[0]) - 1
	var definition := missions[mission]
	var trains: Array = definition["trains"]
	var prior_count := trains.size()
	var first_target := float(definition["target"]) - float(trains.back()["at"])
	var phases: Array[Dictionary] = []
	for index in range(1, fields.size()):
		var section := fields[index].strip_edges().split("~")
		var start := float(section[0])
		phases.append({"at": start, "name": section[1],
			"locale_id": "%s.phase.%d" % [definition["locale_id"], index]})
		_add_services(definition, section[2], start)
	definition["phases"] = phases
	var additional := trains.size() - prior_count
	match String(definition["challenge"]):
		"swift":
			definition["target"] = float(trains.back()["at"]) + maxf(19.0, first_target)
		"clean", "delay":
			definition["target"] += additional * 3.6
	definition["par"] = maxf(22.0, (trains.size() - 2) * 6.0)
	if String(definition["challenge"]) in ["clean", "delay"]:
		definition["par"] = maxf(float(definition["par"]), float(definition["target"]) + 10.0)


static func _add_services(data: Dictionary, list: String, start: float) -> void:
	for code: String in list.split(" ", false):
		var fields := code.split(".")
		data["trains"].append({
			"id": "%02d" % (data["trains"].size() + 1), "at": start + float(fields[0]),
			"kind": fields[1], "from": fields[2], "calls": fields[3].split("+"),
			"by": start + float(fields[4]) if fields.size() > 4 else 0.0,
		})


static func _apply(data: Dictionary, parts: PackedStringArray) -> void:
	match parts[0]:
		"signal":
			data["signals"][parts[1][0]] = parts[1][1] == "+"
		"fault":
			data["fault"] = parts[1].split("+")
			if parts.size() > 2:
				data["fault_until"] = float(parts[2])
		"spring", "ice", "turn", "single":
			data[parts[0]] = parts[1].split("+")
		"slow":
			data["slow"][_block(parts[1])] = float(parts[2])
		"repair":
			data["hazards"].append({"type": parts[0], "track": _block(parts[1])})
		"siding":
			data["siding"] = _block(parts[1])
		"setpiece":
			data["setpiece"] = StringName(parts[1])
		"cargo":
			data["trains"][int(parts[1]) - 1]["cargo"] = parts[2]
		"mastery_clock":
			data["mastery_clock"] = float(parts[1])
		"record_revision":
			data["record_revision"] = int(parts[1])
		"route_goal":
			var goals: Dictionary = data.get_or_add("route_goals", {})
			goals[parts[1]] = {"track": _block(parts[2]), "by": float(parts[3])}
		"fog", "rain", "night", "snow", "market":
			if parts.size() == 1:
				data[parts[0]] = true
			else:
				_add_closure(data, parts)
		_:
			_add_closure(data, parts)


static func _add_closure(data: Dictionary, parts: PackedStringArray) -> void:
	data["hazards"].append({"type": parts[0], "track": _block(parts[1]), "start": float(parts[2]),
		"duration": float(parts[3]), "cycle": float(parts[4]) if parts.size() > 4 else 0.0})


static func _block(path: String) -> String:
	var endpoints := path.split("/")
	return RailwayGraph.block(endpoints[0], endpoints[1])
