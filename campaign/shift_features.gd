extends RefCounted

# Authored local events for the campaign shifts whose yard needed a stronger payoff.
# Calls use the same service serials and ordered stop IDs as the timetable.
const FEATURES := {
	4: {"scene": &"keeper", "calls": ["01/M"], "icon": "clock"},
	5: {"scene": &"sorting", "calls": ["01/U", "02/M", "03/L"], "icon": "cargo"},
	8: {"scene": &"ghost", "calls": ["02/M"], "sites": ["U"], "icon": "signal"},
	11: {"scene": &"silver_pier", "calls": ["02/M"], "icon": "route"},
	15: {"scene": &"night_mail", "calls": ["02/U", "04/U"], "icon": "brief"},
	25: {"scene": &"pigeon", "calls": ["06/U"], "icon": "pennant"},
	29: {"scene": &"bakery", "calls": ["06/M"], "icon": "cargo", "detour": {"service": "06", "track": "E/H"}},
	34: {"scene": &"clinic", "calls": ["02/M"], "icon": "repair"},
	39: {"scene": &"school", "calls": ["01/U", "01/M"], "icon": "passenger"},
	45: {"scene": &"inspection", "calls": ["01/M", "02/L", "04/U"], "icon": "medal",
		"detour": {"service": "01", "track": "D/E"}},
}

# The shift report previews the next shift where the current ending needs a handoff.
const NEXT_DEPARTURES := [5, 6, 12, 16, 26, 30, 35, 40, 46]


static func brief(mission: Dictionary) -> String:
	return copy(mission, "plan")


static func copy(mission: Dictionary, kind: String) -> String:
	return Strap.ui("ui.feature_%02d_%s" % [int(mission["id"]) + 1, kind])
