class_name RailCatalog
extends RefCounted

const GROUPS := ["cosmetic.category.locomotives", "cosmetic.category.wagons", "cosmetic.category.signals", "cosmetic.category.stations", "cosmetic.category.whistles", "cosmetic.category.hats"]
const ITEM_COUNTS := [16, 12, 10, 10, 8, 8]
const PALETTE := ["#e26e65", "#e3a854", "#577bae", "#73a55f", "#d987a2", "#9ec5d5", "#ba8850",
	"#5d9e83", "#aa82bd", "#9d6960", "#e8ba58", "#53537e", "#ed934a", "#7899c7", "#e58fa4", "#f1cf70"]
const AWARDS := {"0_4": 1, "0_7": 2, "0_5": 3, "0_6": 4, "3_7": 5, "0_15": 6, "3_9": 6}


static func item(id: String) -> Dictionary:
	var parts := id.split("_")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return {}
	var group := int(parts[0])
	var index := int(parts[1])
	if group < 0 or group >= ITEM_COUNTS.size() or index < 0 or index >= ITEM_COUNTS[group]:
		return {}
	return {"id": id, "name": "cosmetic.item.%d_%d" % [group, index], "group": group, "mark": index,
		"color": color(group, index), "price": 0 if AWARDS.has(id) else 65 + index * 6 + group * 5,
		"chapter": AWARDS.get(id, 0)}


static func color(group: int, index: int) -> Color:
	return Color.html(PALETTE[(index + group * 3) % PALETTE.size()])


static func group_items(group: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(ITEM_COUNTS[group]):
		result.append(item("%d_%d" % [group, index]))
	return result
