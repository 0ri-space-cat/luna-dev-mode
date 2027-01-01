extends RefCounted
## A bounded list of data operations. The editor and the saved item use this schema.

const FLIGHT_LIMIT := 45
const JET_LIMIT := 45
const GLIDE_LIMIT := 60
const WIND_LIMIT := 24
const STONE_LIMIT := 35
const TITAN_LIMIT := 35
const SIZE_POTION_LIMIT := 35
const TEMPO_LIMIT := 32
const WORLD_HASTE_LIMIT := 60
const DISPOSITION_LIMIT := 40
const SLEEP_LIMIT := 40
const DISPOSITION_EFFECTS := ["CHARM", "RAGE", "COMPANION", "UMBRELLA"]
const SIZE_EFFECTS := ["COSMO", "SHRINK", "GROW", "TITAN"]
const GLOW_LIMIT := 35
const SWIM_LIMIT := 30
const FREEZE_LIMIT := 40
const CHILL_LIMIT := 18
const ICE_LIMIT := 90
const MIST_LIMIT := 25
const DORMANT_LIMIT := 60
const ANIMATED_ITEM_LIMIT := DORMANT_LIMIT
const ELECTRO_LIMIT := 16
const HYDRO_LIMIT := 24
const PYRO_LIMIT := 20
const ENERGY_LIMIT := 30
const VORTEX_LIMIT := 18
const SINK_LIMIT := 20
const SUPPORT_LIMIT := 60
const SUPPORT_EFFECTS := ["MAGMA", "TREE_SUPPORT", "GRASS_BRIDGE"]
const GHOST_LIMIT := 45
const GARDEN_LIMIT := 40
const ROOT_LIMIT := 20
const MAGNET_LIMIT := 30
const ANGEL_LIMIT := 30
const REGEN_LIMIT := 30
const MAX_EFFECTS := 6
const EFFECTS := {
	"HYDRO": {"argument": "SECONDS", "max": HYDRO_LIMIT, "food": false},
	"PYRO": {"argument": "SECONDS", "max": PYRO_LIMIT, "food": false},
	"CHILL": {"argument": "SECONDS", "max": CHILL_LIMIT, "food": false},
	"ICE": {"argument": "SECONDS", "max": ICE_LIMIT, "food": false},
	"MIST": {"argument": "SECONDS", "max": MIST_LIMIT, "food": false},
	"ELECTRO": {"argument": "POWER", "max": ELECTRO_LIMIT, "food": false},
	"ENERGY": {"argument": "SECONDS", "max": ENERGY_LIMIT, "food": false},
	"VORTEX": {"argument": "SECONDS", "max": VORTEX_LIMIT, "food": false},
	"SINK": {"argument": "SECONDS", "max": SINK_LIMIT, "food": false},
	"MAGMA": {"argument": "SECONDS", "max": SUPPORT_LIMIT, "food": false},
	"TREE_SUPPORT": {"argument": "SECONDS", "max": SUPPORT_LIMIT, "food": false},
	"GRASS_BRIDGE": {"argument": "SECONDS", "max": SUPPORT_LIMIT, "food": false},
	"GHOST": {"argument": "SECONDS", "max": GHOST_LIMIT, "food": false},
	"GARDEN": {"argument": "SECONDS", "max": GARDEN_LIMIT, "food": false},
	"ROOTS": {"argument": "SECONDS", "max": ROOT_LIMIT, "food": false},
	"MAGNET": {"argument": "SECONDS", "max": MAGNET_LIMIT, "food": false},
	"ANGEL_AURA": {"argument": "SECONDS", "max": ANGEL_LIMIT, "food": false},
	"REGEN": {"argument": "SECONDS", "max": REGEN_LIMIT, "food": false},
	"HEAL": {"argument": "AMOUNT", "max": 100, "food": true},
	"FLY": {"argument": "SECONDS", "max": FLIGHT_LIMIT, "food": true},
	"JET": {"argument": "SECONDS", "max": JET_LIMIT, "food": false},
	"GLIDE": {"argument": "SECONDS", "max": GLIDE_LIMIT, "food": false},
	"WIND": {"argument": "POWER", "max": WIND_LIMIT, "food": false},
	"STONE": {"argument": "SECONDS", "max": STONE_LIMIT, "food": false},
	"TITAN": {"argument": "SECONDS", "max": TITAN_LIMIT, "food": false},
	"COSMO": {"argument": "SECONDS", "max": SIZE_POTION_LIMIT, "food": false},
	"SHRINK": {"argument": "SECONDS", "max": SIZE_POTION_LIMIT, "food": false},
	"GROW": {"argument": "SECONDS", "max": SIZE_POTION_LIMIT, "food": false},
	"SHIFT": {"argument": "", "max": 0, "food": false},
	"PHASE_SHIFT": {"argument": "", "max": 0, "food": false},
	"TEMPO": {"argument": "SECONDS", "max": TEMPO_LIMIT, "food": false},
	"WORLD_HASTE": {"argument": "SECONDS", "max": WORLD_HASTE_LIMIT, "food": false},
	"CHARM": {"argument": "SECONDS", "max": DISPOSITION_LIMIT, "food": false},
	"RAGE": {"argument": "SECONDS", "max": DISPOSITION_LIMIT, "food": false},
	"ANIMATE_COMPANION": {"argument": "SECONDS", "max": ANIMATED_ITEM_LIMIT, "food": false},
	"ANIMATE_UMBRELLA": {"argument": "SECONDS", "max": ANIMATED_ITEM_LIMIT, "food": false},
	"GLOW": {"argument": "SECONDS", "max": GLOW_LIMIT, "food": true},
	"SWIM": {"argument": "SECONDS", "max": SWIM_LIMIT, "food": false},
	"FREEZE_WATER": {"argument": "SECONDS", "max": FREEZE_LIMIT, "food": false},
	"CLEAR": {"argument": "", "max": 0, "food": false},
	"NIGHT": {"argument": "", "max": 0, "food": false},
	"MORI": {"argument": "", "max": 0, "food": false},
	"DORMANT": {"argument": "SECONDS", "max": DORMANT_LIMIT, "food": false},
	"SLEEP": {"argument": "SECONDS", "max": SLEEP_LIMIT, "food": false},
}
const RECIPES := {
	"ALC-R01": [{"id": "STONE", "value": 18}],
	"ALC-R02": [{"id": "HYDRO", "value": 10}],
	"ALC-R03": [{"id": "PYRO", "value": 8}],
	"ALC-R04": [{"id": "WIND", "value": 16}],
	"ALC-R05": [{"id": "CHILL", "value": 8}],
	"ALC-R06": [{"id": "ROOTS", "value": 8}],
	"ALC-R07": [{"id": "ELECTRO", "value": 8}],
	"ALC-R08": [{"id": "GLOW", "value": GLOW_LIMIT}],
	"ALC-R09": [{"id": "CLEAR"}],
	"ALC-R10": [{"id": "TEMPO", "value": 14}],
	"ALC-R11": [{"id": "COSMO", "value": 14}],
	"ALC-R12": [{"id": "HEAL", "value": 25}, {"id": "REGEN", "value": 12}],
	"ALC-R13": [{"id": "MORI"}],
	"ALC-R14": [{"id": "CHARM", "value": 22}],
	"ALC-R15": [{"id": "RAGE", "value": 18}],
	"ALC-R31": [{"id": "ANIMATE_COMPANION", "value": ANIMATED_ITEM_LIMIT}],
	"ALC-R32": [{"id": "ANIMATE_UMBRELLA", "value": ANIMATED_ITEM_LIMIT}],
	"ALC-R16": [{"id": "SINK", "value": 8}],
	"ALC-R17": [{"id": "MAGMA", "value": 24}],
	"ALC-R18": [{"id": "TREE_SUPPORT", "value": 26}],
	"ALC-R19": [{"id": "MAGNET", "value": 14}],
	"ALC-R20": [{"id": "ICE", "value": FREEZE_LIMIT}],
	"ALC-R21": [{"id": "SWIM", "value": SWIM_LIMIT}],
	"ALC-R22": [{"id": "ENERGY", "value": 16}],
	"ALC-R23": [{"id": "MIST", "value": 14}],
	"ALC-R24": [{"id": "JET", "value": 12}],
	"ALC-R25": [{"id": "GLIDE", "value": 14}],
	"ALC-R26": [{"id": "TITAN", "value": 16}],
	"ALC-R27": [{"id": "WORLD_HASTE", "value": WORLD_HASTE_LIMIT}],
	"ALC-R28": [{"id": "DORMANT", "value": DORMANT_LIMIT}],
	"ALC-R29": [{"id": "GHOST", "value": 12}],
	"ALC-R30": [{"id": "NIGHT"}],
	"ALC-R33": [{"id": "GARDEN", "value": 24}],
	"ALC-R34": [{"id": "JET", "value": 30}],
	"ALC-R35": [{"id": "GLIDE", "value": 36}],
	"ALC-R36": [{"id": "PHASE_SHIFT"}],
	"ALC-R37": [{"id": "ICE", "value": 75}],
	"ALC-R38": [{"id": "GLOW", "value": 18}, {"id": "REGEN", "value": 18}, {"id": "ANGEL_AURA", "value": 18}],
	"ALC-R39": [{"id": "GHOST", "value": 32}],
	"ALC-R40": [{"id": "GRASS_BRIDGE", "value": 30}],
	"ALC-R41": [{"id": "SHIFT"}],
	"ALC-R42": [{"id": "VORTEX", "value": 9}],
	"ALC-R43": [{"id": "SHRINK", "value": 18}],
	"ALC-R44": [{"id": "GROW", "value": 18}],
	"ALC-R45": [{"id": "SLEEP", "value": 20}],
}


static func valid_effects(effects: Variant, food: bool) -> bool:
	if not effects is Array or effects.size() > MAX_EFFECTS:
		return false
	var used := {}
	var has_size_effect := false
	var has_support_effect := false
	for effect in effects:
		if not effect is Dictionary:
			return false
		var id: Variant = effect.get("id")
		if not id is String or not EFFECTS.has(id) or used.has(id):
			return false
		if id in SUPPORT_EFFECTS:
			if has_support_effect:
				return false
			has_support_effect = true
		if id in SIZE_EFFECTS:
			if has_size_effect:
				return false
			has_size_effect = true
		var spec: Dictionary = EFFECTS[id]
		if food and not spec["food"]:
			return false
		if spec["max"] == 0:
			if effect.size() != 1:
				return false
		elif effect.size() != 2 or not whole_in_range(effect.get("value"), 1, spec["max"]):
			return false
		used[id] = true
	if used.has("VORTEX") and used.size() != 1:
		return false
	if used.has("SINK") and (has_size_effect or used.has("SHIFT") or used.has("PHASE_SHIFT")):
		return false
	if used.has("SLEEP") and (used.has("DORMANT") or used.has("SINK") or used.has("GHOST") \
			or used.has("SHIFT") or used.has("PHASE_SHIFT")):
		return false
	return not used.has("MORI") or used.size() == 1


static func valid_profile(profile: Dictionary, food: bool) -> bool:
	if not valid_effects(profile.get("effects"), food):
		return false
	if not food:
		return profile.size() == 1
	return profile.size() == 3 and profile.get("edible") is bool \
		and whole_in_range(profile.get("portions"), 0, 16)


static func whole_in_range(value: Variant, minimum: int, maximum: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
		return false
	return float(value) == floorf(float(value)) and float(value) >= minimum and float(value) <= maximum


static func parse(source: String, food: bool) -> Dictionary:
	if source.length() > 1200:
		return {"error": "Слишком длинная запись"}
	var profile := {"effects": []}
	var lines := source.split("\n")
	for index in lines.size():
		var line: String = lines[index].replace("\t", " ").strip_edges()
		if line.is_empty():
			continue
		var parts := line.split(" ", false)
		var key := parts[0].to_upper()
		if food and key == "EDIBLE" and parts.size() == 2 and not profile.has("edible"):
			if parts[1].to_lower() not in ["true", "false"]:
				return _line_error(index, "EDIBLE принимает true или false")
			profile["edible"] = parts[1].to_lower() == "true"
		elif food and key == "PORTIONS" and parts.size() == 2 and not profile.has("portions"):
			if not parts[1].is_valid_int() or not whole_in_range(int(parts[1]), 0, 16):
				return _line_error(index, "PORTIONS принимает целое от 0 до 16")
			profile["portions"] = int(parts[1])
		else:
			if not EFFECTS.has(key) or (food and not EFFECTS[key]["food"]):
				return _line_error(index, "Неизвестное или несовместимое поле «%s»" % key)
			var maximum: int = EFFECTS[key]["max"]
			var effect := {"id": key}
			if maximum > 0:
				if parts.size() != 2 or not parts[1].is_valid_int() or not whole_in_range(int(parts[1]), 1, maximum):
					return _line_error(index, "%s принимает целое от 1 до %d" % [key, maximum])
				effect["value"] = int(parts[1])
			elif parts.size() != 1:
				return _line_error(index, "%s не принимает аргумент" % key)
			profile["effects"].append(effect)
			if not valid_effects(profile["effects"], food):
				return _line_error(index, "Эффект повторяется, несовместим с другим действием или превышен предел")
	if not valid_profile(profile, food):
		return {"error": "Для еды нужны поля EDIBLE и PORTIONS"}
	return {"profile": profile}


static func format(profile: Dictionary) -> String:
	var lines := PackedStringArray()
	if profile.has("edible"):
		lines.append("EDIBLE %s" % str(profile["edible"]))
		lines.append("PORTIONS %d" % int(profile["portions"]))
	for effect: Dictionary in profile["effects"]:
		var id: String = effect["id"]
		lines.append("%s %d" % [id, int(effect["value"])] if effect.has("value") else id)
	return "\n".join(lines)


static func _line_error(index: int, message: String) -> Dictionary:
	return {"error": "Строка %d. %s" % [index + 1, message]}
