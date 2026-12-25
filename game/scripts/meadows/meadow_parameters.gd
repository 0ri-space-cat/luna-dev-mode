extends "res://scripts/skeleton/entity_parameters_2d.gd"
## Only the Meadow fauna can grow to giant sizes. Keep story,
## inventory props and Luna on the existing bounds.
const GIANT_SIZE := 7.5
const GIANT_FAUNA := ["fox","turtle"]


func _init() -> void:
	super._init()
	register_parameter({"id":"see_invisible","label":"SEE_INVISIBLE","display_name":"Восприятие невидимого","kind":"bool","default":false,"categories":["player"],"hint":"Восприятие невидимого мира"})


func get_spec(category: String, key: String) -> Dictionary:
	var spec := super.get_spec(category,key)
	if key == "size" and category in GIANT_FAUNA and not spec.is_empty():
		spec["max"] = GIANT_SIZE
	if key == "health" and category in GIANT_FAUNA and not spec.is_empty():
		spec["min"] = 0.0 # Only natural Meadow wildlife may reach zero from fire.
	return spec


func normalize(category: String, key: String, proposed: Variant) -> Dictionary:
	if key == "health" and category in GIANT_FAUNA:
		return _normalize_using_spec(get_spec(category,key),proposed)
	if key != "size" or category not in GIANT_FAUNA:
		return super.normalize(category,key,proposed)
	var spec := get_spec(category,key)
	if not (proposed is float or proposed is int) or not is_finite(float(proposed)) \
			or float(proposed) < float(spec["min"]) or float(proposed) > GIANT_SIZE:
		return {"ok":false,"error":"Outside the supported size range"}
	return _normalize_using_spec(spec,proposed)
