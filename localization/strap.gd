class_name Strap
extends RefCounted

const LANGUAGE_FILE := "res://localization/languages.tsv"
const BASE_FILE := "res://localization/en.tsv"
const ACCENT_LOCALE := "en_XA"
const ACCENTS := {"a": "á", "e": "ë", "i": "ï", "o": "ø", "u": "ú",
	"A": "Á", "E": "Ë", "I": "Ï", "O": "Ø", "U": "Ú"}

const HIDDEN_RELEASE_LOCALES := ["fr", "en_XA"]

static var locale := "en"
static var _languages: Dictionary[String, String] = {}
static var _base: Dictionary[String, String] = {}
static var _accents: Dictionary[String, String] = {}


static func languages() -> Dictionary[String, String]:
	if _languages.is_empty():
		_install()
	return _languages


static func selectable_languages() -> Dictionary[String, String]:
	var all := languages()
	var qa_enabled := OS.is_debug_build() or "--qa-locales" in OS.get_cmdline_user_args()
	if qa_enabled:
		return all
	var filtered: Dictionary[String, String] = {}
	for code: String in all:
		if code not in HIDDEN_RELEASE_LOCALES:
			filtered[code] = all[code]
	return filtered


static func is_rtl() -> bool:
	return locale == "fa"


static func default_locale() -> String:
	var os_lang := OS.get_locale_language().to_lower()
	return os_lang if selectable_languages().has(os_lang) else "en"


static func use(next: String, allow_hidden := false) -> void:
	var pool := languages() if (allow_hidden or OS.is_debug_build() or "--qa-locales" in OS.get_cmdline_user_args()) else selectable_languages()
	locale = next if pool.has(next) else default_locale()
	TranslationServer.set_locale("en" if locale == ACCENT_LOCALE else locale)


static func ui(key: String) -> String:
	return content(key, _base.get(key, key))


static func content(key: String, source: String) -> String:
	if locale == ACCENT_LOCALE:
		return _expanded(source)
	var translated := String(TranslationServer.translate(StringName(key)))
	return source if translated == key else translated


static func yard(definition: Dictionary, field: String) -> String:
	return content("%s.%s" % [definition["locale_id"], field], definition[field])


static func station(definition: Dictionary, stop: String) -> String:
	return content("%s.station.%s" % [definition["locale_id"], stop], definition["stations"][stop])


static func voice_languages() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	for code: String in languages():
		if ResourceLoader.exists(ValleyStory.VOICES % [code, 1, 1]):
			result[code] = _languages[code].get_slice(" (", 0)
	return result


static func count(key: String, amount: int) -> String:
	var plural_key := key + ".plural"
	var translated := String(TranslationServer.translate_plural(StringName(key), StringName(plural_key), amount))
	if translated in [key, plural_key] or locale == ACCENT_LOCALE:
		translated = _base.get(key if amount == 1 else plural_key, key)
		if locale == ACCENT_LOCALE:
			translated = _expanded(translated)
	return translated.format({"n": number(amount)})


static func number(value: int, digits := 1) -> String:
	return TranslationServer.format_number(str(value).pad_zeros(digits), TranslationServer.get_locale())


static func _install() -> void:
	_base = _read_messages(BASE_FILE)
	for row: String in FileAccess.get_file_as_string(LANGUAGE_FILE).split("\n", false):
		var fields := row.strip_edges().split("\t", true)
		if fields.size() < 2 or row.begins_with("#"):
			continue
		var code := fields[0]
		_languages[code] = fields[1]
		if code != ACCENT_LOCALE:
			var translations := _base if code == "en" else _read_messages("res://localization/%s.tsv" % code)
			_register(code, translations)


static func _read_messages(path: String) -> Dictionary[String, String]:
	var rows: Dictionary[String, String] = {}
	for raw: String in FileAccess.get_file_as_string(path).split("\n", false):
		var pair := raw.strip_edges().split("\t", true, 1)
		if pair.size() == 2 and not raw.begins_with("#"):
			rows[pair[0]] = pair[1].replace("\\n", "\n")
	return rows


static func _register(code: String, messages: Dictionary[String, String]) -> void:
	var translation := Translation.new()
	translation.locale = code
	for key: String in messages:
		if key.ends_with(".plural") or key.contains(".plural."):
			continue
		if messages.has(key + ".plural"):
			var forms := PackedStringArray([messages[key], messages[key + ".plural"]])
			while messages.has("%s.plural.%d" % [key, forms.size()]):
				forms.append(messages["%s.plural.%d" % [key, forms.size()]])
			translation.add_plural_message(StringName(key), forms)
		else:
			translation.add_message(StringName(key), StringName(messages[key]))
	TranslationServer.add_translation(translation)


static func _expanded(source: String) -> String:
	if _accents.has(source):
		return _accents[source]
	var output := ""
	var placeholder := false
	var spec := false
	for letter: String in source:
		if letter == "{" or placeholder:
			placeholder = letter != "}"
			output += letter
		elif letter == "%" or spec:
			spec = not spec or letter in ["0", ".", "1", "2", "3", "4", "5", "6", "7", "8", "9"]
			output += letter
		else:
			output += String(ACCENTS.get(letter, letter))
	if source.length() > 14:
		output += " " + "·".repeat(clampi(roundi(source.length() * 0.17), 2, 36))
	_accents[source] = output
	return output
