extends "res://alpha2d/scripts/skeleton/entity_parameters_2d.gd"
## Only the Meadow fauna can grow to giant sizes. Keep story,
## inventory props and Luna on the existing bounds.
const GIANT_SIZE := 8.0
const GIANT_FAUNA := ["fox","turtle"]
const WAND_LEVEL := {"id":"access_level","label":"ACCESS_LEVEL","display_name":"Уровень доступа","kind":"enum","default":"PLAYFUL","choices":[{"name":"ORDINARY","value":"ORDINARY"},{"name":"PLAYFUL","value":"PLAYFUL"},{"name":"DEVELOPER","value":"DEVELOPER"}],"hint":"Уровень конкретной палочки."}

func hidden_assignment(category: String,key: String,source: Variant) -> Dictionary:
	if not source is String: return {"ok":false}
	var parts: PackedStringArray=source.to_upper().strip_edges().split("=",true)
	if parts.size()!=2 or parts[0].strip_edges()!=get_spec(category,key).get("label",""):return {"ok":false}
	var value: Variant=parts[1].strip_edges()
	if key=="see_invisible":
		if value in ["ON","TRUE","1"]:value=true
		elif value in ["OFF","FALSE","0"]:value=false
		else:return {"ok":false}
	return normalize(category,key,value)


func _init() -> void:
	super._init()
	register_parameter({"id":"see_invisible","label":"SEE_INVISIBLE","display_name":"Восприятие невидимого","kind":"bool","default":false,"categories":["player"],"hint":"Восприятие невидимого мира"})


static func supports_attack(category:String)->bool:
	return not category.begins_with("hero_") and category not in ["player","food","drink","prop","plant","fridge","administrator","wand"]

func get_spec(category: String, key: String) -> Dictionary:
	if category=="wand" and key=="access_level":return WAND_LEVEL.duplicate(true)
	var spec := super.get_spec(category,key)
	if key=="behavior_mode" and supports_attack(category) and not spec.is_empty():
		spec["choices"].append({"name":"ATTACK","value":"ATTACK"})
	if key == "size" and category in GIANT_FAUNA and not spec.is_empty():
		spec["max"] = GIANT_SIZE if category=="fox" else 7.5
	if key == "health" and category in GIANT_FAUNA+["player"] and not spec.is_empty():
		spec["min"] = 0.0 # F6 resolved lethal damage; ordinary editor access is unchanged.
	return spec


func normalize(category: String, key: String, proposed: Variant) -> Dictionary:
	if category=="wand" and key=="access_level":return _normalize_using_spec(WAND_LEVEL,proposed)
	if key=="behavior_mode" and supports_attack(category):return _normalize_using_spec(get_spec(category,key),proposed)
	if key == "health" and category in GIANT_FAUNA+["player"]:
		return _normalize_using_spec(get_spec(category,key),proposed)
	if key != "size" or category not in GIANT_FAUNA:
		return super.normalize(category,key,proposed)
	var spec := get_spec(category,key)
	if not (proposed is float or proposed is int) or not is_finite(float(proposed)) \
			or float(proposed) < float(spec["min"]) or float(proposed) > float(spec["max"]):
		return {"ok":false,"error":"Outside the supported size range"}
	return _normalize_using_spec(spec,proposed)
