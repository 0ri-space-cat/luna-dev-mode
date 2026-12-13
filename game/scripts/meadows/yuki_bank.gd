extends RefCounted
## Meadows bindings live outside the text. ACTOR denotes each selected participant.
const V1 = preload("res://scripts/runtime2d/yuki_script_language_v1.gd")
const Parameters = preload("res://scripts/skeleton/entity_parameters_2d.gd")
const Hue = preload("res://scripts/meadows/remote_fox_palette.gd")
const Hud = preload("res://ui/meadows_slice/meadow_hud.gd")
const LABELS := {"color":"Цвет","alive":"Жизнь","asleep":"Сон","rideable":"Верхом","pickable":"Можно поднять",
	"edible":"Съедобность","control_source":"Управление","run_up_distance":"Разбег",
	"pounce_power":"Сила прыжка","follow_distance":"Дистанция","sense_range":"Зрение",
	"luna_relation":"Отношение","ai_enabled":"Своя воля","mana":"Мана","stamina":"Выносливость",
	"zoom":"Масштаб карты","slot_capacity":"Ячейки рюкзака","collision":"Твёрдая ячейка"}
const CHOICES := {"NONE":"Никто","PLAYER":"Игрок","IDLE":"Стоять","FOLLOW":"Следовать","FLEE":"Убегать",
	"CHASE":"Догонять","AUTO":"Авто","WANDER":"Гулять","LUNA":"Луна","ANY":"Любой","TREE":"Дерево",
	"FRIDGE":"Холодильник","NEUTRAL":"Нейтрально","FRIEND":"Дружба","HOSTILE":"Вражда","AFRAID":"Страх","LOVE":"Любовь"}
const HUD := {"mana":"MANA","stamina":"STAMINA","zoom":"MINIMAP","slot_capacity":"BACKPACK"}
const TOKENS := {"alive":"IS_ALIVE","asleep":"IS_ASLEEP","speed":"MOVE_SPEED"}
var parser := V1.new()
var specs := {}
var assignment := RegEx.new()


func setup(view: Node) -> void:
	for group in Parameters.EDITOR_TABS.values():
		for key in group:
			if key == "run_up_distance":
				continue
			for category in ["fox","player","food"]:
				var data: Dictionary = view.parameters.get_spec(category,key)
				if not data.is_empty():
					specs[key] = data
					break
	for key in HUD:
		var high: int = {"zoom":3,"slot_capacity":Hud.BAG_MAX}.get(key,view.RESOURCE_MAX)
		specs[key] = {"kind":"int","min":0,"max":high,"default":high,"step":1}
	specs.collision = {"kind":"slot","default":"SOLID_1"}
	specs.color = {"kind":"float","min":0,"max":1,"step":.01,"default":.6}
	assignment.compile("^SET (FOX|ACTOR) *\\. *([A-Z_]+) *= *([A-Z_]+[0-9]*|[+-]?(?:[0-9]+(?:\\.[0-9]{1,4})?|\\.[0-9]{1,4}))$")


func title(key: String) -> String:
	return LABELS.get(key,specs[key].get("display_name",key))


func supports_species(view: Node, species: String, key: String) -> bool:
	# A species with no visible members can still be selected. Never offer an
	# operation without a real runtime implementation for that kind of body.
	if not specs.has(key):
		return false
	if species == "player":
		return key == "collision" or key in HUD or key == "health" or key in view.SELF_FIELDS or key == "size"
	if key in ["collision","health"] or key in HUD:
		return false
	if key == "color":
		return species in ["fox","turtle"]
	if key in ["asleep","rideable","pounce_power"]:
		return species in ["fox","turtle"] if key == "asleep" else species == "fox"
	if key in ["alive","size"] and species == "cat":
		return key == "size"
	return not view.parameters.get_spec(species,key).is_empty()


func supports(view: Node, body: Node, key: String) -> bool:
	if not is_instance_valid(body) or not specs.has(key):
		return false
	if body == view.actor:
		return key == "collision" or key in HUD or key == "health" or key in view.SELF_FIELDS or key == "size"
	if view._inventory_bodies.has(body.entity_id):
		return key == ("mass" if body.record.category == "prop" else "portions") and body.can_edit_parameter(key)
	if key == "color":
		return body in [view._fox,view._turtle]
	return key != "collision" and key not in HUD and body.can_edit_parameter(key) and not view.parameters.get_spec(body.record.category,key).is_empty()


func apply(view: Node, body: Node, key: String, value: Variant) -> bool:
	if not supports(view,body,key):
		return false
	if key == "collision":
		var index := int(value.get_slice("_",1))-1
		return index >= 0 and index < view.hud.items.size() and view._apply_field("BACKPACK_SLOT_"+str(index),"COLLISION",value.begins_with("SOLID_"))
	if key in HUD:
		return view._apply_field(HUD[key],key.to_upper(),value)
	if key == "health":
		if not body.record.set_parameter(key,value):
			return false
		view._health_capacity = maxf(view._health_capacity,float(value))
		return true
	if key != "color":
		if not body.set_parameter(key,value):
			return false
		if key == "size" and body.record.category == "cat":
			var art: Sprite2D = view._visual_for_target(body.entity_id)
			if is_instance_valid(art):
				var scale_base: Vector2 = art.get_meta("notebook_base_scale",art.scale)
				var position_base: Vector2 = art.get_meta("notebook_base_position",art.position)
				art.set_meta("notebook_base_scale",scale_base)
				art.set_meta("notebook_base_position",position_base)
				art.scale = scale_base * float(value)
				art.position = position_base * float(value)
		return true
	if body == view.actor:
		var colors: Array = view.parameters.get_spec("player","color").choices
		return view._apply_field("LUNA","color",colors[roundi(value*(colors.size()-1))].value)
	if body == view._fox:
		var art = view._fox_cel
		if not art.coat_palettes.has(&"remote_0"):
			Hue.install(art)
		if Hue.apply(art,value):
			view.remote.fox_hue = value
			return true
	if body == view._turtle:
		var mix: Dictionary = view.TurtleCoat.spectrum_at(value)
		view._turtle_cel.set_coat_palette_mix(mix.from,mix.to,mix.t)
		return true
	return false


func key_of(action: Dictionary) -> String:
	if action.kind == "SPAWN":
		return "cats"
	return TOKENS.find_key(action.field) if action.field in TOKENS.values() else action.field.to_lower()


func actions(program: Dictionary) -> Array:
	return [program.action] + program.get("extras",[])


func make(key: String,value: Variant,alias := "ACTOR") -> Dictionary:
	return {"kind":"SET","field":TOKENS.get(key,key.to_upper()),"value":value,"target":alias}


func _typed(spec: Dictionary,raw: String) -> Variant:
	match spec.kind:
		"slot":
			var index := int(raw.get_slice("_",1))
			if index > 0 and index <= Hud.BAG_MAX and raw in ["SOLID_"+str(index),"OPEN_"+str(index)]:
				return raw
		"bool":
			if raw in ["ON","OFF"]:
				return raw == "ON"
		"enum":
			for item in spec.choices:
				if item.value == raw:
					return raw
		"int","float":
			if not raw.is_valid_float() or float(raw) < spec.min or float(raw) > spec.max:
				return null
			if spec.kind == "int":
				return int(raw) if raw.is_valid_int() else null
			var step := float(spec.get("step",0))
			return snappedf(float(raw),step) if step > 0 else float(raw)
	return null


func parse(text: String) -> Dictionary:
	var bad := {"ok":false}
	if text.length() > V1.MAX_SOURCE:
		return bad
	var clean := " ".join(text.to_upper().replace("\t"," ").replace("\r"," ").replace("\n"," ").split(" ",false))
	var halves := clean.split(" THEN ")
	if halves.size() != 2:
		return bad
	var head := halves[0].split(" IF ", false, 1)
	var result := parser.parse(head[0] + " THEN SPAWN CAT")
	if not result.ok:
		return bad
	if head.size() == 2:
		var checks := []
		var fields := {}
		for clause in head[1].split(" AND "):
			var parsed := parser.parse(head[0] + " IF " + clause + " THEN SPAWN CAT")
			if not parsed.ok or parsed.program.condition.is_empty():
				return bad
			var check: Dictionary = parsed.program.condition
			if check.field not in ["IS_ALIVE", "IS_ASLEEP"] or fields.has(check.field):
				return bad
			fields[check.field] = true
			checks.append(check)
		result.program.condition = checks.pop_front()
		if checks:
			result.program.extra_conditions = checks
	if halves[1] == "SPAWN CAT":
		return result
	var list := []
	var seen := {}
	for line in halves[1].split(" AND "):
		var hit := assignment.search(line)
		if hit == null:
			return bad
		var field := hit.get_string(2)
		var key: String = TOKENS.find_key(field) if field in TOKENS.values() else field.to_lower()
		if not specs.has(key) or seen.has(key) or TOKENS.get(key,field) != field:
			return bad
		var value: Variant = _typed(specs[key],hit.get_string(3))
		if value == null:
			return bad
		seen[key] = true
		list.append(make(key,value,hit.get_string(1)))
	result.program.action = list.pop_front()
	if list:
		result.program.extras = list
	return result


func conditions(program: Dictionary) -> Array:
	var first: Dictionary = program.get("condition", {})
	return [] if first.is_empty() else [first] + program.get("extra_conditions", [])


func format_program(program: Dictionary) -> String:
	var text := V1.format_program(program)
	var extra: Array = program.get("extra_conditions", [])
	if extra:
		var split := text.split("\n   THEN ", false, 1)
		text = split[0]
		for check in extra:
			text += "\n   AND %s.%s = %s" % [check.target, check.field, V1._value_text(check.value)]
		text += "\n   THEN " + split[1]
	for op in program.get("extras",[]):
		text += "\n   AND SET %s.%s = %s" % [op.target,op.field,V1._value_text(op.value)]
	return text
