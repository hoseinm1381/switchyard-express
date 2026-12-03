class_name DispatchKeys
extends RefCounted

enum { PLAY, EMERGENCY, HINT, SLOW, NORMAL, FAST, FIRST_POINT, FIRST_SIGNAL = 12 }

const DEFAULTS := [KEY_SPACE, KEY_E, KEY_H, KEY_1, KEY_2, KEY_3,
	KEY_D, KEY_F, KEY_G, KEY_J, KEY_K, KEY_L, KEY_Q, KEY_W, KEY_R, KEY_T]
const CAPTIONS := ["ui.key_play", "ui.key_emergency", "ui.key_hint",
	"ui.key_slow", "ui.key_normal", "ui.key_fast"]


static func accepts(code: int) -> bool:
	return code == KEY_SPACE or (code >= KEY_A and code <= KEY_Z) or (code >= KEY_0 and code <= KEY_9)


static func validate(keys: Variant) -> Array:
	if typeof(keys) != TYPE_ARRAY or keys.size() != DEFAULTS.size():
		return DEFAULTS.duplicate()
	var used := {}
	for code: Variant in keys:
		if typeof(code) != TYPE_INT or not accepts(code) or used.has(code):
			return DEFAULTS.duplicate()
		used[code] = true
	return keys


static func caption(index: int) -> String:
	if index < FIRST_POINT:
		return Strap.ui(CAPTIONS[index])
	if index < FIRST_SIGNAL:
		return Strap.ui("ui.key_point").format({"n": Strap.number(index - FIRST_POINT + 1)})
	return Strap.ui("ui.key_signal").format({"n": Strap.number(index - FIRST_SIGNAL + 1)})


static func key_label(code: int) -> String:
	if code == KEY_SPACE:
		return Strap.ui("ui.key_space")
	if DisplayServer.get_name() in ["Windows", "macOS", "X11", "Wayland"]:
		var layout_code := DisplayServer.keyboard_get_label_from_physical(code)
		if layout_code != KEY_NONE:
			return OS.get_keycode_string(layout_code)
	return OS.get_keycode_string(code)
