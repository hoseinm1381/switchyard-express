class_name Commendations
extends RefCounted

const RULES := [
	["first", "achievement.first.title", "achievement.first.description", "clears", 1],
	["perfect", "achievement.perfect.title", "achievement.perfect.description", "perfect", 1],
	["rookie", "achievement.rookie.title", "achievement.rookie.description", "clears", 4],
	["chapter1", "achievement.chapter1.title", "achievement.chapter1.description", "chapters", 1],
	["chapter2", "achievement.chapter2.title", "achievement.chapter2.description", "chapters", 2],
	["chapter3", "achievement.chapter3.title", "achievement.chapter3.description", "chapters", 3],
	["chapter4", "achievement.chapter4.title", "achievement.chapter4.description", "chapters", 4],
	["chapter5", "achievement.chapter5.title", "achievement.chapter5.description", "chapters", 5],
	["chapter6", "achievement.chapter6.title", "achievement.chapter6.description", "chapters", 6],
	["no_stop", "achievement.no_stop.title", "achievement.no_stop.description", "no_stop", 1],
	["choice", "achievement.choice.title", "achievement.choice.description", "challenges", 1],
	["star20", "achievement.star20.title", "achievement.star20.description", "stars", 20],
	["star60", "achievement.star60.title", "achievement.star60.description", "stars", 60],
	["star100", "achievement.star100.title", "achievement.star100.description", "stars", 100],
	["repair", "achievement.repair.title", "achievement.repair.description", "repairs", 1],
	["repair12", "achievement.repair12.title", "achievement.repair12.description", "repairs", 12],
	["runaway", "achievement.runaway.title", "achievement.runaway.description", "runaway", 1],
	["bright", "achievement.bright.title", "achievement.bright.description", "restoration", 1],
	["midnight", "achievement.midnight.title", "achievement.midnight.description", "midnight", 1],
	["shopping", "achievement.shopping.title", "achievement.shopping.description", "purchases", 1],
	["collection", "achievement.collection.title", "achievement.collection.description", "owned", 10],
	["collection2", "achievement.collection2.title", "achievement.collection2.description", "owned", 30],
	["wear", "achievement.wear.title", "achievement.wear.description", "equipped", 1],
	["favorite", "achievement.favorite.title", "achievement.favorite.description", "favorites", 1],
	["ten", "achievement.ten.title", "achievement.ten.description", "streak", 10],
	["twenty", "achievement.twenty.title", "achievement.twenty.description", "streak", 25],
	["endless", "achievement.endless.title", "achievement.endless.description", "maps", 1],
	["world", "achievement.world.title", "achievement.world.description", "maps", 5],
	["freight", "achievement.freight.title", "achievement.freight.description", "deliveries", 100],
	["finish", "achievement.finish.title", "achievement.finish.description", "last", 1],
]


static func earned(stats: Dictionary, existing: Array) -> Array[String]:
	var additions: Array[String] = []
	for row: Array in RULES:
		if not existing.has(row[0]) and int(stats.get(row[3], 0)) >= int(row[4]):
			additions.append(row[0])
	return additions
