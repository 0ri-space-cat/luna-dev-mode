extends RefCounted
## Local cycle and portable artifact ownership; no rewind of global progress.
const PORTAL_MIN_SCALE := 0.5
const PORTAL_MAX_SCALE := 1.75
const PORTAL_COLORS := [Color("dfa5f7"), Color("9fdfea"), Color("e8be83"), Color("a5dbc5")]
const PORTAL_COLOR_NAMES := ["Лиловый", "Голубой", "Янтарный", "Мятный"]
const DEFAULT_PORTAL_SETTINGS := [{"scale": 1.0, "color": 0}, {"scale": 1.0, "color": 1}]

var elapsed := 0.0
var time_owned := false
var portal_owned := false
var workshop_aimed := false
var portal_a: Array = []
var portal_b: Array = []
var portal_settings: Array = DEFAULT_PORTAL_SETTINGS.duplicate(true)


func snapshot() -> Dictionary:
	return {"elapsed": elapsed, "time_owned": time_owned, "portal_owned": portal_owned, "workshop_aimed": workshop_aimed, "portal_a": portal_a.duplicate(), "portal_b": portal_b.duplicate(), "portal_settings": portal_settings.duplicate(true)}


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var expected := 5 + int(data.has("workshop_aimed")) + int(data.has("portal_settings"))
	if data.size() != expected or not data.get("time_owned") is bool or not data.get("portal_owned") is bool:
		return false
	var settings: Variant = data.get("portal_settings", DEFAULT_PORTAL_SETTINGS)
	if not settings is Array or settings.size() != 2 or not settings.all(_valid_portal_setting):
		return false
	if not data.get("workshop_aimed", false) is bool:
		return false
	var phase: Variant = data.get("elapsed")
	if typeof(phase) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(phase)) or float(phase) < 0.0 or float(phase) >= 72.0:
		return false
	if not _valid_anchor(data.get("portal_a")) or not _valid_anchor(data.get("portal_b")):
		return false
	if not data["portal_owned"] and (not data["portal_a"].is_empty() or not data["portal_b"].is_empty()):
		return false
	if data["portal_a"].size() == 2 and data["portal_b"].size() == 2:
		var a := Vector2(data["portal_a"][0], data["portal_a"][1])
		var b := Vector2(data["portal_b"][0], data["portal_b"][1])
		if a.distance_to(b) < 64.0:
			return false
	portal_a = data["portal_a"].duplicate()
	portal_b = data["portal_b"].duplicate()
	portal_settings = settings.duplicate(true)
	for setting: Dictionary in portal_settings:
		setting["color"] = int(setting["color"])
	elapsed = float(phase)
	time_owned = data["time_owned"]
	portal_owned = data["portal_owned"]
	workshop_aimed = data.get("workshop_aimed", false)
	return true


static func valid_portal_scale(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) \
		and float(value) >= PORTAL_MIN_SCALE and float(value) <= PORTAL_MAX_SCALE


static func valid_portal_color(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) \
		and float(value) == floorf(float(value)) and int(value) >= 0 and int(value) < PORTAL_COLORS.size()


static func _valid_portal_setting(value: Variant) -> bool:
	return value is Dictionary and value.size() == 2 \
		and valid_portal_scale(value.get("scale")) and valid_portal_color(value.get("color"))


static func _valid_anchor(value: Variant) -> bool:
	if not value is Array or value.size() not in [0, 2]:
		return false
	for coordinate in value:
		if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coordinate)) or absf(float(coordinate)) > 10000.0:
			return false
	return true
