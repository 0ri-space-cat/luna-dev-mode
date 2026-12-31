extends RefCounted
## Fixed catalogue: elemental and spatial/temporal spells, four physical slots.
## Values are DEV tuning, not a new consumable recipe catalogue.
const SUPERNOVA := 10
const HACK := 11
const LOVE := 12 # Explicit F6-only catalogue extension; legacy IDs never move.
const EARTH := 13
const WATER := 14
const FLORA := 15
const STARTER_ELEMENTS := [EARTH,WATER,0,3]
const HACK_EFFECT := "WAND_SIGNAL"
const SPELLS := [
	{"id": "FIREBALL", "name": "Огонь", "effect": "PYRO", "power": 8, "mana": 10.0, "cooldown": 1.0, "color": Color("f6a065")},
	{"id": "FREEZE", "name": "Лёд", "effect": "ICE", "power": 7, "mana": 8.0, "cooldown": 1.0, "color": Color("a6d9fc")},
	{"id": "LIGHTNING", "name": "Молния", "effect": "ELECTRO", "power": 8, "mana": 12.0, "cooldown": 1.5, "color": Color("f4e580")},
	{"id": "WIND", "name": "Воздух", "effect": "WIND", "power": 16, "mana": 6.0, "cooldown": 0.8, "color": Color("b1efcf")},
	{"id": "BLINK", "name": "Скачок", "power": 120, "mana": 12.0, "cooldown": 3.0},
	{"id": "SWAP", "name": "Обмен", "power": 120, "mana": 16.0, "cooldown": 4.0},
	{"id": "TIME_ECHO", "name": "Эхо времени", "power": 10, "mana": 18.0, "cooldown": 5.0},
	{"id": "STASIS", "name": "Стазис", "power": 3, "mana": 16.0, "cooldown": 6.0},
	{"id": "ILLUSION", "name": "Иллюзия", "power": 6, "mana": 10.0, "cooldown": 8.0},
	{"id": "PHANTOM", "name": "Фантом", "power": 5, "mana": 15.0, "cooldown": 8.0},
	{"id": "SUPERNOVA", "name": "Сверхновая", "power": 20, "mana": 24.0, "cooldown": 2.0},
	{"id": "HACK_SPELL", "name": "▓▒?░", "effect": HACK_EFFECT, "power": 1, "mana": 12.0, "cooldown": 2.0, "color": Color("d990f8")},
]
const Portion = preload("res://scripts/skeleton/flask_portion_2d.gd")
const Pair = preload("res://scripts/skeleton/wand_pair_2d.gd")
const POWER_LIMITS := [20, 40, 16, 24, 180, 180, 60, 5, 8, 5, 32, 1]
const POWER_DEFAULTS := [8, 7, 8, 16, 120, 120, 10, 3, 6, 5, 20, 1]
# The new F6 spell has no author-approved target effect yet. It has a
# fixed visual-only payload, not a secretly damaging or persistent entity.
const MEADOWS_SPELLS := SPELLS + [
	{"id":"LOVE_SPELL","name":"Love Spell","effect":"LOVE_VISUAL","power":1,"mana":8.0,"cooldown":.55,"color":Color("#ff8294")},
	{"id":"EARTH","name":"Земля","effect":"EARTH","power":8,"mana":10.0,"cooldown":1.0,"color":Color("#d9b48a")},
	{"id":"WATER","name":"Вода","effect":"WATER","power":8,"mana":10.0,"cooldown":1.0,"color":Color("#6ed8f5")},
	{"id":"FLORA","name":"Трава","effect":"FLORA","power":8,"mana":9.0,"cooldown":1.2,"color":Color("#87d384")},
]
const MEADOWS_POWER_LIMITS := POWER_LIMITS + [1,20,20,20]
const MEADOWS_POWER_DEFAULTS := POWER_DEFAULTS + [1,8,8,8]
var meadows_catalogue:=false
# Physical settings and selection belong to the wand. Spell recovery belongs
# to the caster and is deliberately shared across both instances.
var loadouts := {Pair.ORIGINAL: _defaults()}
var retained := Pair.ORIGINAL
var cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var selected: int:
	get:
		return int(loadouts[retained]["selected"])
var slots: Array:
	get:
		return loadouts[retained]["slots"]


func _init(enable_meadows:=false)->void:
	meadows_catalogue=enable_meadows
	if meadows_catalogue:
		loadouts={Pair.ORIGINAL:_defaults(true)}
		while cooldowns.size()<MEADOWS_SPELLS.size():cooldowns.append(0.0)

static func _defaults(meadows:=false) -> Dictionary:
	return {"slots":(STARTER_ELEMENTS if meadows else [0,1,2,3]).duplicate(),"selected":EARTH if meadows else 0,"powers":(MEADOWS_POWER_DEFAULTS if meadows else POWER_DEFAULTS).duplicate()}

func catalogue()->Array:
	return MEADOWS_SPELLS if meadows_catalogue else SPELLS

func catalogue_limits()->Array:
	return MEADOWS_POWER_LIMITS if meadows_catalogue else POWER_LIMITS


func sync_pair(identity: String, has_duplicate: bool) -> void:
	if has_duplicate and not loadouts.has(Pair.DUPLICATE):
		loadouts[Pair.DUPLICATE] = loadouts[Pair.ORIGINAL].duplicate(true)
	retained = identity


func select(slot: int) -> bool:
	if slot < 0 or slot >= slots.size() or slots[slot] < 0:
		return false
	loadouts[retained]["selected"] = slots[slot]
	return true


func select_spell(index: int) -> bool:
	return select(slots.find(index))


func cycle_slot(step: int) -> int:
	if step not in [-1, 1]:
		return -1
	var start := slots.find(selected)
	for offset in range(1, slots.size() + 1):
		var slot := posmod(start + offset * step, slots.size())
		if slots[slot] >= 0:
			return slot
	return -1


func power(index: int) -> int:
	return int(loadouts[retained]["powers"][index])


func set_enabled(identity: String, index: int, enabled: bool) -> bool:
	if not loadouts.has(identity) or index < 0 or index >= catalogue().size():
		return false
	var config: Dictionary = loadouts[identity]
	var positions: Array = config["slots"]
	var current := positions.find(index)
	if enabled:
		if current >= 0:
			return true
		var empty := positions.find(-1)
		if empty < 0:
			return false
		positions[empty] = index
		if config["selected"] < 0:
			config["selected"] = index
	elif current >= 0:
		positions[current] = -1
		if config["selected"] == index:
			config["selected"] = -1
			for spell in positions:
				if spell >= 0:
					config["selected"] = spell
					break
	return true


func set_power(identity: String, index: int, value: Variant) -> bool:
	if not loadouts.has(identity) or index < 0 or index >= catalogue().size() or not value is int \
			or value < 1 or value > catalogue_limits()[index]:
		return false
	loadouts[identity]["powers"][index] = value
	return true


func tick(delta: float) -> void:
	for index in cooldowns.size():
		cooldowns[index] = maxf(0.0, cooldowns[index] - delta)


func snapshot(shot: Dictionary) -> Dictionary:
	return {"selected": selected, "cooldowns": cooldowns.duplicate(), "shot": shot,
		"loadouts": loadouts.duplicate(true), "retained": retained}


static func projectile_index(effects: Array) -> int:
	if effects.size() != 1 or not effects[0] is Dictionary:
		return -1
	for index in [0, 1, 2, HACK]:
		if effects[0].get("id") == SPELLS[index]["effect"] and _integer_between(effects[0].get("value"), 1, POWER_LIMITS[index]):
			return index
	return -1


static func _integer_between(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) \
		and float(value) == floorf(float(value)) and float(value) >= low and float(value) <= high


static func _validated_config(raw: Variant, catalogue_size: int, meadows:=false) -> Dictionary:
	if not raw is Dictionary or raw.size() != 3:
		return {}
	var positions: Variant = raw.get("slots")
	var powers: Variant = raw.get("powers")
	var choice: Variant = raw.get("selected")
	if not positions is Array or positions.size() != 4 or not powers is Array or powers.size() != catalogue_size \
			or not _integer_between(choice, -1, catalogue_size - 1):
		return {}
	var result := {"slots": [], "powers": [], "selected": int(choice)}
	var seen := {}
	for position in positions:
		if not _integer_between(position, -1, catalogue_size - 1):
			return {}
		var index := int(position)
		if index >= 0:
			if seen.has(index):
				return {}
			seen[index] = true
		result["slots"].append(index)
	if (seen.is_empty() and choice != -1) or (not seen.is_empty() and not seen.has(int(choice))):
		return {}
	for index in powers.size():
		if not _integer_between(powers[index], 1, (MEADOWS_POWER_LIMITS if meadows else POWER_LIMITS)[index]):
			return {}
		result["powers"].append(int(powers[index]))
	for index in range(catalogue_size, MEADOWS_SPELLS.size() if meadows else SPELLS.size()):
		result["powers"].append((MEADOWS_POWER_DEFAULTS if meadows else POWER_DEFAULTS)[index])
	return result


func restore(raw: Variant) -> bool:
	if not raw is Dictionary or raw.size() not in [3, 5]:
		return false
	var slot: Variant = raw.get("selected")
	var times: Variant = raw.get("cooldowns")
	var shot: Variant = raw.get("shot")
	if not times is Array or times.size() not in ([4,10,12,13,16] if meadows_catalogue else [4,10,12]) or not shot is Dictionary:
		return false
	var catalogue_size: int = times.size()
	if not _integer_between(slot, -1, catalogue_size - 1) or (raw.size() == 3 and catalogue_size != 4):
		return false
	for index in times.size():
		var time: Variant = times[index]
		if typeof(time) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(time)) \
				or float(time) < 0.0 or float(time) > catalogue()[index]["cooldown"]:
			return false
	if not shot.is_empty():
		if not Portion.valid_snapshot(shot, true):
			return false
		var projectile := projectile_index(shot["effects"])
		if projectile < 0 or projectile >= catalogue_size or (shot["bounced"] and projectile != HACK):
			return false
	var next_loadouts := {}
	var next_retained := Pair.ORIGINAL
	if raw.size() == 3:
		if slot < 0:
			return false
		next_loadouts[Pair.ORIGINAL] = _defaults(meadows_catalogue)
		next_loadouts[Pair.ORIGINAL]["slots"] = [0,1,2,3]
		next_loadouts[Pair.ORIGINAL]["selected"] = int(slot)
	else:
		var records: Variant = raw.get("loadouts")
		if not records is Dictionary or records.size() not in [1, 2] or not records.has(Pair.ORIGINAL) \
				or raw.get("retained") not in [Pair.ORIGINAL, Pair.DUPLICATE] or not records.has(raw["retained"]):
			return false
		for identity in records:
			if identity not in [Pair.ORIGINAL, Pair.DUPLICATE]:
				return false
			var config := _validated_config(records[identity], catalogue_size,meadows_catalogue)
			if config.is_empty():
				return false
			next_loadouts[identity] = config
		next_retained = raw["retained"]
		if next_loadouts[next_retained]["selected"] != int(slot):
			return false
	loadouts = next_loadouts
	retained = next_retained
	for index in cooldowns.size():
		cooldowns[index] = float(times[index]) if index < catalogue_size else 0.0
	return true


func align_restored_pair(pair: Pair, legacy: bool) -> bool:
	if legacy:
		sync_pair(pair.retained, pair.duplicate != null)
		return true
	return retained == pair.retained and loadouts.has(Pair.DUPLICATE) == (pair.duplicate != null)
