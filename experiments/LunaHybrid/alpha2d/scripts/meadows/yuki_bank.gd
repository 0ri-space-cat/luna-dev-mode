extends RefCounted
## Meadows bindings live outside the text. ACTOR denotes each selected participant.
const V1 = preload("res://alpha2d/scripts/runtime2d/yuki_script_language_v1.gd")
# Two bounded branches share one rule; the old single-branch limit remains
# ample for either branch in isolation. The runtime queue has its own cap.
const MAX_RULE_SOURCE:=2*V1.MAX_SOURCE
const Parameters = preload("res://alpha2d/scripts/skeleton/entity_parameters_2d.gd")
const Hue = preload("res://alpha2d/scripts/meadows/remote_fox_palette.gd")
const Hud = preload("res://alpha2d/ui/meadows_slice/meadow_hud.gd")
const LABELS := {"color":"Цвет","alive":"Жизнь","asleep":"Сон","rideable":"Верхом","pickable":"Можно поднять",
	"edible":"Съедобность","control_source":"Управление","run_up_distance":"Разбег",
	"pounce_power":"Сила прыжка","follow_distance":"Дистанция","sense_range":"Зрение",
	"luna_relation":"Отношение","ai_enabled":"Своя воля","mana":"Мана","stamina":"Выносливость",
	"zoom":"Масштаб карты","slot_capacity":"Ячейки рюкзака","collision":"Твёрдая ячейка"}
const CHOICES := {"NONE":"Никто","PLAYER":"Игрок","IDLE":"Стоять","FOLLOW":"Следовать","FLEE":"Убегать",
	"CHASE":"Догонять","AUTO":"Авто","WANDER":"Гулять","LUNA":"Луна","ANY":"Любой","TREE":"Дерево",
	"FRIDGE":"Холодильник","NEUTRAL":"Нейтрально","FRIEND":"Дружба","HOSTILE":"Вражда","AFRAID":"Страх","LOVE":"Любовь"}
const HUD := {"mana":"MANA","stamina":"STAMINA"}
const HOST_EVENTS := ["DROPPED","THROWN","LANDS","PICKED_UP"]
const ACTOR_EVENTS := ["JUMPED","LANDS","HURT","HEALED","SLEPT","WOKE"]
const EVENT_NAMES := {"DROPPED":"Бросок завершён","THROWN":"Начало броска","PICKED_UP":"Подбор предмета","LANDS":"Касание земли","JUMPED":"Прыжок","HURT":"Потеря здоровья","HEALED":"Восстановление здоровья","SLEPT":"Засыпание","WOKE":"Пробуждение"}
const ACTIVE_ACTIONS := {"heal":"Восстановить здоровье","hop":"Подпрыгнуть","wait":"Подождать"}
const GUARDS := {"IS_ALIVE":"alive","IS_ASLEEP":"asleep","IS_AIRBORNE":"airborne","HP":"health","MOVE_SPEED":"speed","SIZE":"size","AI_ENABLED":"ai_enabled","PICKABLE":"pickable","RIDEABLE":"rideable","LUNA_RELATION":"luna_relation","BEHAVIOR_MODE":"behavior_mode","MASS":"mass","GRAVITY_SCALE":"gravity_scale"}
const COMPARISONS := ["=","!=","<","<=",">",">="]
const TOKENS := {"alive":"IS_ALIVE","asleep":"IS_ASLEEP","speed":"MOVE_SPEED"}
const FIELD_V1 := {"HEALTH":"HP", "BASE_COLOR":"COLOR", "ASLEEP":"IS_ASLEEP", "SCALE":"SIZE",
	"BODY_SIZE":"SIZE", "SPEED":"MOVE_SPEED", "ALIVE":"IS_ALIVE"}
var terminal := preload("res://alpha2d/scripts/meadows/eternia_terminal.gd").new()
var specs := {}

static func field_name(raw:String,guard:=false)->String:
	if raw=="HEALTH":return "HP" if guard else "HEALTH"
	return FIELD_V1.get(raw,raw)

var assignment := RegEx.new()
var _event := RegEx.new()
var _compare := RegEx.new()
var _verb := RegEx.new()
var _decimal := RegEx.create_from_string("^[+-]?(?:[0-9]+(?:\\.[0-9]{1,4})?|\\.[0-9]{1,4})$")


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
	specs.color = {"kind":"float","min":0,"max":1,"step":.01,"default":.6}
	assignment.compile("^SET (FOX|ACTOR) *\\. *([A-Z_]+) *([+*/-]?=) *([A-Z_]+[0-9]*|[+-]?(?:[0-9]+(?:\\.[0-9]{1,4})?|\\.[0-9]{1,4}))$")

	specs.heal = {"kind":"int","min":1,"max":100,"default":10,"step":1}
	specs.hop = {"kind":"bool","default":true}
	specs.wait = {"kind":"int","min":1,"max":60,"default":2,"step":1}
	_event.compile("^(?:WHEN (SELF|ACTOR)\\s*\\.\\s*([A-Z_]+)|EVERY ([0-9]{1,4}) (MIN|MINUTES|SEC|SECONDS))$")
	_compare.compile("^(ACTOR|FOX|LUNA)\\s*\\.\\s*([A-Z_]+)\\s*(<=|>=|!=|=|<|>)\\s*([A-Z_][A-Z_0-9]*|[+-]?(?:[0-9]+(?:\\.[0-9]{1,4})?|\\.[0-9]{1,4}))$")
	_verb.compile("^(HEAL (FOX|ACTOR) BY ([0-9]{1,3})|JUMP (FOX|ACTOR))$")


func title(key: String) -> String:
	return ACTIVE_ACTIONS.get(key,LABELS.get(key,specs.get(key,{}).get("display_name",key)))


func supports_species(view: Node, species: String, key: String) -> bool:
	# A species with no visible members can still be selected. Never offer an
	# operation without a real runtime implementation for that kind of body.
	if not specs.has(key):
		return false
	if key=="wait":return true
	if key == "heal":
		return species not in ["food","drink","prop"] and not view.parameters.get_spec(species,"health").is_empty()
	if key == "hop":
		return species in ["player","fox"]
	if species == "player":
		return key == "collision" or key in HUD or key == "max_health" or key in view.SELF_FIELDS or key == "color"
	if key in ["collision"] or key in HUD:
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
	if key=="wait":return true
	if key == "heal":
		return supports_species(view,body.record.category,key)
	if key == "hop":
		return body == view.actor or body.record.category == "fox"
	if body == view.actor:
		return key == "collision" or key in HUD or key == "max_health" or key in view.SELF_FIELDS or key == "color"
	if view._inventory_bodies.has(body.entity_id):
		return key == ("mass" if body.record.category == "prop" else "portions") and body.can_edit_parameter(key)
	if key == "color":
		return body.record.category in ["fox","turtle"]
	return key != "collision" and key not in HUD and body.can_edit_parameter(key) and not view.parameters.get_spec(body.record.category,key).is_empty()


func apply(view: Node, body: Node, key: String, value: Variant, animate := true) -> bool:
	if key=="wait" or not supports(view,body,key):
		return false
	if key == "heal":
		var hp := int(body.get_parameter("health"))
		if hp <= 0 or not body.get_parameter("alive") or hp >= int(body.get_parameter("max_health")):
			return false
		body.heal_body(clampi(int(value),1,100))
		return int(body.get_parameter("health")) > hp
	if key == "hop":
		if not body.get_parameter("alive") or not body.motion.grounded:
			return false
		body.jump()
		return not body.motion.grounded
	if key == "collision":
		var index := int(value.get_slice("_",1))-1
		return index >= 0 and index < view.hud.items.size() and view._apply_field("BACKPACK_SLOT_"+str(index),"COLLISION",value.begins_with("SOLID_"))
	if key in HUD:
		return view._apply_field(HUD[key],key.to_upper(),value)
	if key == "max_health" and body == view.actor:
		return view._apply_field("HEALTH", key, value)
	if key != "color":
		var before:float=body.get_parameter("size") if key=="size" else 0.0
		if not body.set_parameter(key,value):return false
		if key=="size" and animate:
			view._retarget_wand_size(body,body.get_parameter(key),before)
		return true
	if body == view.actor:
		var colors: Array = view.parameters.get_spec("player","color").choices
		return view._apply_field("LUNA","color",colors[roundi(value*(colors.size()-1))].value)
	if body.record.category in ["fox","turtle"]:
		return is_instance_valid(view.remote) and view.remote.apply_color(body,float(value))
	return false


func key_of(action: Dictionary) -> String:
	if action.kind=="WAIT":return "wait"
	if action.kind == "SPAWN":
		return "cats"
	if action.kind == "HEAL":
		return "heal"
	if action.kind == "JUMP":
		return "hop"
	return TOKENS.find_key(action.field) if action.field in TOKENS.values() else action.field.to_lower()


func actions(program: Dictionary) -> Array:
	return [program.action] + program.get("extras",[])


func otherwise(program:Dictionary)->Array:
	return program.get("otherwise",[])


func all_actions(program:Dictionary)->Array:
	return actions(program)+otherwise(program)

# A bounded repeat wraps one complete branch, not its condition or event.
# Keep the authored actions compact for cards and compatibility; only the
# runtime sees the expanded finite operation sequence.
const MAX_REPEAT:=10

func repetitions(program:Dictionary,passed:=true)->int:
	return int(program.get("repeat" if passed else "otherwise_repeat",1))

func expanded_actions(program:Dictionary,passed:=true)->Array:
	var base:=actions(program) if passed else otherwise(program)
	var count:=repetitions(program,passed)
	if count==1:return base
	var expanded:Array=[]
	for i in count:
		expanded.append_array(base)
	return expanded

func branch_cost(program:Dictionary,passed:=true)->int:
	return (actions(program).size() if passed else otherwise(program).size())*repetitions(program,passed)



func make(key: String,value: Variant,alias := "ACTOR") -> Dictionary:
	if key=="wait":return {"kind":"WAIT","target":alias,"value":int(value)}
	if key in ACTIVE_ACTIONS:
		return {"kind":"HEAL" if key == "heal" else "JUMP","target":alias,"value":value}
	return {"kind":"SET","field":TOKENS.get(key,key.to_upper()),"value":value,"target":alias}


const NUMERIC_OPERATORS := ["=","+=","-=","*=","/="]


func relative_allowed(key: String) -> bool:
	return specs.has(key) and specs[key].kind in ["int","float"] and key not in ["color","heal","mana","stamina","wait"]


func operand(key: String, raw: String, operation: String) -> Variant:
	if not specs.has(key) or operation not in NUMERIC_OPERATORS:
		return null
	if operation == "=":
		return _typed(specs[key],raw)
	if not relative_allowed(key) or _decimal.search(raw) == null or not raw.is_valid_float():
		return null
	var value := float(raw)
	if not is_finite(value) or absf(value) > 1000000000.0 or (operation == "/=" and is_zero_approx(value)):
		return null
	return value


func action_value(body: Node, action: Dictionary) -> Variant:
	var operation: String = action.get("operator","=")
	if operation == "=":
		return action.get("value")
	var key := key_of(action)
	if not relative_allowed(key):
		return null
	var current: Variant = body.get_parameter(key)
	if not (current is int or current is float):
		return null
	var result := float(current)
	var amount := float(action.value)
	match operation:
		"+=": result += amount
		"-=": result -= amount
		"*=": result *= amount
		"/=":
			if is_zero_approx(amount):
				return null
			result /= amount
		_: return null
	if not is_finite(result):
		return null
	var spec: Dictionary = specs[key]
	result = clampf(result,spec.min,spec.max)
	if spec.kind == "int":
		return roundi(result)
	var step := float(spec.get("step",0))
	return clampf(snappedf(result,step),spec.min,spec.max) if step > 0 else result


func _typed(spec: Dictionary,raw: String) -> Variant:
	match spec.kind:
		"slot":
			var index := int(raw.get_slice("_",1))
			if index > 0 and index <= Hud.BAG_MAX and raw in ["SOLID_"+str(index),"OPEN_"+str(index)]:
				return raw
		"bool":
			if raw in ["ON","TRUE","1","OFF","FALSE","0"]:
				return raw in ["ON","TRUE","1"]
		"enum":
			for item in spec.choices:
				if item.value == raw:
					return raw
		"int","float":
			if not raw.is_valid_float() or not is_finite(float(raw)) or float(raw) < spec.min or float(raw) > spec.max:
				return null
			if spec.kind == "int":
				return int(raw) if raw.is_valid_int() else null
			var step := float(spec.get("step",0))
			return snappedf(float(raw),step) if step > 0 else float(raw)
	return null


func guard_spec(field: String) -> Dictionary:
	match field:
		"HP": return {"kind":"int","min":0,"max":100000,"default":50,"step":1}
		"IS_ALIVE","IS_ASLEEP","IS_AIRBORNE": return {"kind":"bool","default":true}
	return specs.get(GUARDS.get(field,""),{})


func guard_supported(view: Node, body: Node, field: String) -> bool:
	if not is_instance_valid(body):
		return false
	match field:
		"IS_ALIVE","IS_AIRBORNE": return true
		"IS_ASLEEP": return supports(view,body,"asleep")
		"HP": return supports(view,body,"heal")
		_: return supports(view,body,GUARDS.get(field,""))


func guard_matches(view: Node, body: Node, check: Dictionary) -> bool:
	if not guard_supported(view,body,check.field):
		return false
	var left: Variant = not body.motion.grounded if check.field == "IS_AIRBORNE" else body.get_parameter(GUARDS[check.field])
	var right: Variant = check.value
	var op: String = check.get("op","=")
	if left is bool or left is String or left is StringName:
		return left != right if op == "!=" else left == right
	if not (left is float or left is int):
		return false
	var x := float(left)
	var y := float(right)
	match op:
		"=": return is_equal_approx(x,y)
		"!=": return not is_equal_approx(x,y)
		"<": return x < y
		"<=": return x <= y
		">": return x > y
		">=": return x >= y
	return false


func parse(text: String) -> Dictionary:
	var bad := {"ok":false}
	if text.length() > MAX_RULE_SOURCE:
		return bad
	var clean := " ".join(text.to_upper().replace("\t"," ").replace("\r"," ").replace("\n"," ").split(" ",false))
	var halves := clean.split(" THEN ")
	if halves.size() != 2:
		return bad
	var head := halves[0].split(" IF ", false, 1)
	var match_event := _event.search(head[0])
	if match_event == null:
		return bad
	var event := match_event.get_string(2)
	var who := match_event.get_string(1)
	var trigger: Dictionary
	if not match_event.get_string(3).is_empty():
		var minutes := int(match_event.get_string(3))
		if minutes < 1 or minutes > 1440:
			return bad
		trigger = {"kind":"EVERY","minutes":minutes}
		if match_event.get_string(4) in ["SEC","SECONDS"]:
			trigger.unit = "SECONDS"
	elif event in (HOST_EVENTS if who == "SELF" else ACTOR_EVENTS):
		trigger = {"kind":"WHEN","source":who,"event":event}
	else:
		return bad
	var result := {"ok":true,"program":{"version":V1.VERSION,"trigger":trigger,"condition":{}}}
	if head.size() == 2:
		var checks := []
		var fields := {}
		for clause in head[1].split(" AND "):
			var guard := _compare.search(clause)
			if guard == null:
				return bad
			var field := field_name(guard.get_string(2),true)
			var op := guard.get_string(3)
			var spec := guard_spec(field)
			if spec.is_empty() or fields.has(field) or (spec.kind in ["bool","enum"] and op not in ["=","!="]):
				return bad
			var value: Variant = _typed(spec,guard.get_string(4))
			if value == null:
				return bad
			var gate := {"target":guard.get_string(1),"field":field,"value":value}
			if op != "=":
				gate.op = op
			checks.append(gate)
			fields[field] = true
		result.program.condition = checks.pop_front()
		if checks:
			result.program.extra_conditions = checks
	var branches:=halves[1].split(" ELSE ")
	if branches.size()>2 or (branches.size()==2 and result.program.condition.is_empty()):
		return bad
	if halves[1] == "SPAWN CAT" or halves[1].begins_with("SPAWN CAT "):
		if trigger.kind != "EVERY" or branches.size()!=1:
			return bad
		result.program.action = {"kind":"SPAWN","species":"CAT"}
		if halves[1] != "SPAWN CAT":
			var count := halves[1].trim_prefix("SPAWN CAT ")
			if not count.is_valid_int() or int(count) not in range(1,7):
				return bad
			if int(count) != 1:
				result.program.action.count = int(count)
		return result
	var first:=_parse_branch(branches[0])
	if first.is_empty():return bad
	var list:Array=first.ops
	result.program.action=list.pop_front()
	if not list.is_empty():result.program.extras=list
	if first.count>1:result.program.repeat=first.count
	if branches.size()==2:
		var alternate:=_parse_branch(branches[1])
		if alternate.is_empty():return bad
		result.program.otherwise=alternate.ops
		if alternate.count>1:result.program.otherwise_repeat=alternate.count
	return result


func _parse_branch(text:String)->Dictionary:
	var count:=1
	var rest:=text
	if rest.begins_with("REPEAT "):
		var sep:=rest.find(" AND ")
		if sep<0:return {}
		var literal:=rest.substr(7,sep-7)
		if not literal.is_valid_int() or int(literal)<1 or int(literal)>MAX_REPEAT:return {}
		count=int(literal)
		rest=rest.substr(sep+5)
	var ops:=_parse_ops(rest)
	return {} if ops.is_empty() else {"ops":ops,"count":count}


func _parse_ops(text:String)->Array:
	var list:= []
	var seen := {}
	for line in text.split(" AND "):
		if line.begins_with("WAIT "):
			var parts:=line.split(" ",false)
			if seen.has("wait") or parts.size()!=3 or not parts[1].is_valid_int() or parts[2] not in ["SEC","SECONDS"] or int(parts[1]) not in range(1,61):return []
			seen.wait=true
			list.append(make("wait",int(parts[1])))
			continue
		var verb := _verb.search(line)
		if verb != null:
			var key := "hop" if not verb.get_string(4).is_empty() else "heal"
			var value: Variant = true if key == "hop" else _typed(specs.heal,verb.get_string(3))
			if value == null or seen.has(key):
				return []
			seen[key] = true
			list.append(make(key,value,verb.get_string(4) if key == "hop" else verb.get_string(2)))
			continue
		var hit := assignment.search(line)
		if hit == null:
			return []
		var field := field_name(hit.get_string(2))
		var key: String = TOKENS.find_key(field) if field in TOKENS.values() else field.to_lower()
		if not specs.has(key) or key in ACTIVE_ACTIONS or seen.has(key) or TOKENS.get(key,field) != field:
			return []
		var operation := hit.get_string(3)
		var value: Variant = operand(key,hit.get_string(4),operation)
		if value == null:
			return []
		seen[key] = true
		var action := make(key,value,hit.get_string(1))
		if operation != "=":
			action.operator = operation
		list.append(action)
	if not list.is_empty() and list.back().kind=="WAIT":return []
	if seen.has("wait"):
		for op in list:
			if op.kind!="WAIT":
				for delay in list:
					if delay.kind=="WAIT":delay.target=op.target
				break
	return list


func conditions(program: Dictionary) -> Array:
	var first: Dictionary = program.get("condition", {})
	return [] if first.is_empty() else [first] + program.get("extra_conditions", [])


func format_program(program: Dictionary) -> String:
	var trigger: Dictionary = program.trigger
	var line := "EVERY %d %s" % [trigger.minutes,trigger.get("unit","MIN")] if trigger.kind == "EVERY" else "WHEN %s.%s" % [trigger.source,trigger.event]
	var first := true
	for check in conditions(program):
		line += "\n   %s %s.%s %s %s" % ["IF" if first else "AND",check.target,check.field,check.get("op","="),V1._value_text(check.value)]
		first = false
	line += _format_ops(actions(program),"THEN",repetitions(program))
	if not otherwise(program).is_empty():line+=_format_ops(otherwise(program),"ELSE",repetitions(program,false))
	return line


func _format_ops(ops:Array,branch:String,repeat_count:=1)->String:
	var line:="" if repeat_count==1 else "\n   "+branch+" REPEAT %d"%repeat_count
	var first:=repeat_count==1
	for op in ops:
		var word := branch+" " if first else "AND "
		match op.kind:
			"WAIT":line+="\n   "+word+"WAIT %d SECONDS"%int(op.value)
			"SPAWN": line += "\n   " + word + "SPAWN CAT" + (" %d" % op.count if op.has("count") else "")
			"HEAL": line += "\n   " + word + ("HEAL %s BY %d" % [op.target,int(op.value)])
			"JUMP": line += "\n   " + word + ("JUMP %s" % op.target)
			_: line += "\n   " + word + ("SET %s.%s %s %s" % [op.target,op.field,op.get("operator","="),String.num(float(op.value),4) if op.has("operator") else V1._value_text(op.value)])
		first = false
	return line
