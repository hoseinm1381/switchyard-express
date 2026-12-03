class_name ValleyStory
extends RefCounted

const SCRIPT := "res://campaign/story.txt"
const BEATS := "res://campaign/story_beats.txt"
const COLORS := {"W": "#daa674", "P": "#df8667", "N": "#eb9a54", "B": "#9db5ba",
	"S": "#a9b492", "E": "#cab3ce"}
const VOICES := "res://audio/voice/%s/%02d_%d.ogg"
const CAST := "res://art/valley_cast.png"
const ORDER := ["W", "P", "N", "B", "S", "E"]

var lines: Array[Dictionary] = []


func _init() -> void:
	for raw: String in FileAccess.get_file_as_string(SCRIPT).split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("#") or line.is_empty():
			continue
		var parts := line.split("|")
		var stage := {"intro": [], "outro": []}
		var number := int(parts[0])
		for index in range(1, parts.size()):
			var cell: String = parts[index].strip_edges()
			var key := "intro" if index <= 2 else "outro"
			stage[key].append(_entry(cell, number, index, key))
		lines.append(stage)
	for raw: String in FileAccess.get_file_as_string(BEATS).split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("#") or line.is_empty():
			continue
		var parts := line.split("|")
		var number := int(parts[0])
		var phase := parts[2].strip_edges()
		var key := "intro" if phase == "opening" else phase
		var entry := _entry(parts[3].strip_edges(), number, int(parts[1]), key)
		if phase == "opening":
			lines[number - 1][key].push_front(entry)
		else:
			lines[number - 1][key].append(entry)


static func _entry(cell: String, number: int, index: int, phase: String) -> Dictionary:
	return {"speaker": cell[0], "text": cell.substr(2).strip_edges(),
		"mission": number, "line": index, "id": "%02d_%d" % [number, index],
		"expression": "attentive" if phase == "intro" else "warm", "skippable": true}


func section(mission: int, key: String) -> Array:
	if mission < 0 or mission >= lines.size():
		return []
	return lines[mission][key]


static func voice(line: Dictionary, language: String) -> AudioStream:
	var track := VOICES % [language, line["mission"], line["line"]]
	if not ResourceLoader.exists(track):
		track = VOICES % ["en", line["mission"], line["line"]]
	return load(track) as AudioStream if ResourceLoader.exists(track) else null


static func speaker_name(speaker: String) -> String:
	return Strap.ui("speaker." + speaker.to_lower())


static func subtitle(line: Dictionary) -> String:
	return Strap.content("dialogue." + line["id"], line["text"])


static func portrait(speaker: String) -> Texture2D:
	if not ResourceLoader.exists(CAST):
		return null
	var source := load(CAST) as Texture2D
	var cell := source.get_size() / Vector2(3, 2)
	var index := ORDER.find(speaker)
	var texture := AtlasTexture.new()
	texture.atlas = source
	texture.region = Rect2(Vector2(index % 3, index / 3) * cell, cell)
	texture.filter_clip = true
	return texture


static func portrait_view(side: float) -> TextureRect:
	var portrait_rect := TextureRect.new()
	portrait_rect.custom_minimum_size = Vector2.ONE * side
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait_rect
