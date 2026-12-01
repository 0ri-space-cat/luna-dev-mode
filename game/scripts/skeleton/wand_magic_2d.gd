extends RefCounted
## First elemental slice, with one shared physical reaction pipeline.
## Values are DEV tuning, not a new consumable recipe catalogue.
const SPELLS := [
	{"id": "FIREBALL", "name": "Огонь", "effect": "PYRO", "power": 8, "mana": 10.0, "cooldown": 1.0, "color": Color("f6a065")},
	{"id": "FREEZE", "name": "Лёд", "effect": "ICE", "power": 7, "mana": 8.0, "cooldown": 1.0, "color": Color("a6d9fc")},
	{"id": "LIGHTNING", "name": "Молния", "effect": "ELECTRO", "power": 8, "mana": 12.0, "cooldown": 1.5, "color": Color("f4e580")},
	{"id": "WIND", "name": "Ветер", "effect": "WIND", "power": 16, "mana": 6.0, "cooldown": 0.8, "color": Color("b1efcf")},
]
const Portion = preload("res://scripts/skeleton/flask_portion_2d.gd")
var selected := 0
var cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]


func select(index: int) -> bool:
	if index < 0 or index >= SPELLS.size():
		return false
	selected = index
	return true


func tick(delta: float) -> void:
	for index in cooldowns.size():
		cooldowns[index] = maxf(0.0, cooldowns[index] - delta)


func snapshot(shot: Dictionary) -> Dictionary:
	return {"selected": selected, "cooldowns": cooldowns.duplicate(), "shot": shot}


static func projectile_index(effects: Array) -> int:
	if effects.size() != 1 or not effects[0] is Dictionary:
		return -1
	for index in 3:
		if effects[0].get("id") == SPELLS[index]["effect"] and effects[0].get("value") == SPELLS[index]["power"]:
			return index
	return -1


func restore(raw: Variant) -> bool:
	if not raw is Dictionary or raw.size() != 3:
		return false
	var slot: Variant = raw.get("selected")
	var times: Variant = raw.get("cooldowns")
	var shot: Variant = raw.get("shot")
	if typeof(slot) not in [TYPE_INT, TYPE_FLOAT] or float(slot) not in [0.0, 1.0, 2.0, 3.0] \
			or not times is Array or times.size() != SPELLS.size() or not shot is Dictionary:
		return false
	for index in times.size():
		var time: Variant = times[index]
		if typeof(time) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(time)) \
				or float(time) < 0.0 or float(time) > SPELLS[index]["cooldown"]:
			return false
	if not shot.is_empty() and (not Portion.valid_snapshot(shot) or shot["bounced"] or projectile_index(shot["effects"]) < 0):
		return false
	selected = int(slot)
	for index in times.size():
		cooldowns[index] = float(times[index])
	return true
