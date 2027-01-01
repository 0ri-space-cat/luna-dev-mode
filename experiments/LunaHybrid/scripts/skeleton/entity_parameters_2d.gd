extends "res://scripts/core/parameter_registry.gd"
## Canonical editor identifiers resolve to the existing serialized keys.
## Each slice exposes only the fields with a live adapter in this runtime.

const STORAGE_ALIASES := {
	"is_alive": "alive",
	"autonomy": "ai_enabled",
	"move_speed": "speed",
	"scale": "size",
	"base_color": "color",
	"restitution": "bounciness",
}
const ADMIN_RELATION := {
	"id": "luna_relation", "label": "LUNA_RELATION", "kind": "enum", "default": "ANGER",
	"choices": [{"name": "ANGER", "value": "ANGER"}, {"name": "MERCY", "value": "MERCY"}],
	"hint": "Отношение к Луне.",
}

const PHYSICS_FIELDS := ["mass", "bounciness"]
const BEHAVIOR_FIELDS := ["behavior_mode", "target_group", "sense_range", "follow_distance", "luna_relation"]
const ATTACHMENT_FIELDS := ["rideable", "pickable"]
const FOX_FIELDS := ["run_up_distance", "pounce_power"]
const EDITOR_TABS := {
	"Общее": ["alive", "max_health", "asleep", "rideable", "pickable", "edible", "portions"],
	"Облик": ["size", "color"],
	"Физика": ["mass", "bounciness", "gravity_scale"],
	"Разум": ["ai_enabled", "control_source", "sense_range"],
	"Поведение": ["speed", "behavior_mode", "target_group", "follow_distance", "run_up_distance", "pounce_power"],
	"Отношения": ["luna_relation"],
}


func _init() -> void:
	super()
	var health := super.get_spec("player", "health")
	register_parameter({"id": "max_health", "label": "MAX_HEALTH", "display_name": "Максимальное здоровье",
		"kind": "int", "min": health["min"], "max": health["max"], "step": 1.0,
		"default": health["default"], "hint": "Предел здоровья, а не лечение."})
	register_parameter({
		"id": "mass", "label": "MASS", "display_name": "Вес", "kind": "float",
		"tab": "PHYSICS", "min": 0.05, "max": 1000.0, "step": 0.0, "default": 1.0,
		"hint": "Меняет отклик на внешний импульс.",
	})
	register_parameter({
		"id": "bounciness", "label": "BOUNCINESS", "display_name": "Прыгучесть", "kind": "float",
		"tab": "PHYSICS", "min": 0.0, "max": 1.0, "step": 0.0, "default": 0.0,
		"hint": "Меняет отскок от опор и стен.",
	})
	register_parameter({"id": "gravity_scale", "display_name": "Гравитация", "label": "GRAVITY_SCALE", "kind": "float", "min": 0.0, "max": 3.0, "step": 0.02, "default": 1.0, "hint": "Сила гравитации"})
	register_parameter({"id": "edible", "label": "EDIBLE", "kind": "bool", "default": true, "categories": ["food", "drink"], "hint": "Можно съесть или выпить"})
	register_parameter({"id": "asleep", "display_name": "Спит", "label": "ASLEEP", "kind": "bool", "default": false, "hint": "Сон"})
	register_parameter({"id": "rideable", "label": "RIDEABLE", "kind": "bool", "default": false, "hint": "Можно оседлать"})
	register_parameter({"id": "pickable", "label": "PICKABLE", "kind": "bool", "default": false, "hint": "Можно поднять"})
	register_parameter({"id": "control_source", "label": "CONTROL_SOURCE", "kind": "enum", "default": "NONE", "choices": [{"name": "NONE", "value": "NONE"}, {"name": "PLAYER", "value": "PLAYER"}], "hint": "Источник управления"})

	register_parameter({"id":"run_up_distance", "label":"RUN_UP_DISTANCE", "kind":"float",
		"min":6.0, "max":44.0, "step":1.0, "default":20.0, "categories":["fox"],
		"hint":"Сколько лисичка пробегает перед прыжком."})
	register_parameter({"id":"pounce_power", "label":"POUNCE_POWER", "kind":"float",
		"min":0.0, "max":1.5, "step":.05, "default":1.0, "categories":["fox"],
		"hint":"С какой силой отталкивается от земли. Ноль — не прыгает."})


static func storage_id(parameter_id: String) -> String:
	var key := parameter_id.to_lower()
	return STORAGE_ALIASES.get(key, key)


func get_spec(category: String, parameter_id: String) -> Dictionary:
	if category == "administrator" and parameter_id == "luna_relation":
		return ADMIN_RELATION.duplicate(true)
	var spec:=super.get_spec(category, parameter_id)
	if parameter_id=="behavior_mode" and category in ["fox","turtle","axolotl","cat"] and not spec.is_empty():
		spec["choices"].append({"name":"ATTACK","value":"ATTACK"})
	return spec


func normalize(category: String, parameter_id: String, proposed: Variant) -> Dictionary:
	if category == "administrator" and parameter_id == "luna_relation":
		return _normalize_using_spec(ADMIN_RELATION, proposed)
	if parameter_id=="behavior_mode" and category in ["fox","turtle","axolotl","cat"]:return _normalize_using_spec(get_spec(category,parameter_id),proposed)
	if parameter_id in PHYSICS_FIELDS or parameter_id in FOX_FIELDS or parameter_id in ["size", "speed", "sense_range", "follow_distance", "gravity_scale"]:
		var spec := get_spec(category, parameter_id)
		if spec.is_empty():
			return {"ok": false, "error": "Unsupported parameter for this entity"}
		if typeof(proposed) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(proposed)):
			return {"ok": false, "error": "Expected a finite number"}
		if float(proposed) < spec["min"] or float(proposed) > spec["max"]:
			return {"ok": false, "error": "Outside the supported physics range"}
	if parameter_id == "max_health":
		var spec := get_spec(category, parameter_id)
		if typeof(proposed) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(proposed)) \
				or float(proposed) < spec["min"] or float(proposed) > spec["max"] \
				or floorf(float(proposed)) != float(proposed):
			return {"ok": false, "error": "Unsupported health capacity"}
	if parameter_id == "color":
		for choice in PALETTE:
			if proposed is Color and proposed == choice["value"]:
				return {"ok": true, "value": proposed}
		return {"ok": false, "error": "Unknown palette color"}
	return super.normalize(category, parameter_id, proposed)
