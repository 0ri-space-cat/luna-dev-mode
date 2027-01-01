extends RefCounted
## Editor document. A rule's explicit selectors define who each unqualified operation acts on.
## Internal participant aliases belong to the runtime AST and never leak into this notation.
const CHARACTER_LIMIT := 18000
const NEST := "   "
const EVENTS := {
	"THROWN":["SELF","THROWN"], "DROPPED":["SELF","DROPPED"],
	"PICKED_UP":["SELF","PICKED_UP"], "ITEM_LANDS":["SELF","LANDS"],
	"JUMPED":["ACTOR","JUMPED"], "LANDS":["ACTOR","LANDS"], "HURT":["ACTOR","HURT"],"HEALED":["ACTOR","HEALED"],"SLEPT":["ACTOR","SLEPT"],"WOKE":["ACTOR","WOKE"],
}
var _bare := RegEx.create_from_string("^[A-Za-z0-9_][A-Za-z0-9_.:-]*$")
var _predicate := RegEx.create_from_string("^[A-Z_]+ *[!=<>]+ *[A-Z_0-9.+-]+$")
var _assignment := RegEx.create_from_string("^SET [A-Z_]+ *[+*/-]?= *[A-Z_0-9.+-]+$")


# The public document has named bindings, event verbs and object operations.
# V1 remains importable; the runtime continues to receive its validated AST.
const EVENT_V2 := {"THROWN":"THROW","DROPPED":"DROP","PICKED_UP":"PICKUP",
	"LANDS":"LAND","JUMPED":"JUMP","HURT":"HURT","HEALED":"HEAL","SLEPT":"SLEEP","WOKE":"WAKE"}
const FIELD_V2 := {"HP":"HEALTH", "COLOR":"BASE_COLOR", "IS_ASLEEP":"ASLEEP"}
const Bank = preload("res://alpha2d/scripts/meadows/yuki_bank.gd")
const RESERVED := ["NAME","SCRIPT","ON","OFF","TRUE","FALSE","NOTEBOOK","BIND","GROUP","SCREEN","WORLD","WHEN","EVERY","IF","ELSE","WAIT","REPEAT","AND","END","TARGET","SELF","SPAWN","CAT"]

var _player_id := "LUNA"
var _alias_name := RegEx.create_from_string("^[A-Z_][A-Z_0-9]*$")
var _invalid_alias := RegEx.create_from_string("[^A-Z_0-9]")
var _member := RegEx.create_from_string("^(.+)\\.([A-Z_][A-Z_0-9]*)$")
var _check := RegEx.create_from_string("^(.+)\\.([A-Z_]+)\\s*(!=|<=|>=|=|<|>)\\s*([A-Z_0-9.+-]+)$")
var _set := RegEx.create_from_string("^(.+)\\.([A-Z_]+)\\s*([+*/-]=?|=)\\s*([A-Z_0-9.+-]+)$")
var _draft_check := RegEx.create_from_string("^([A-Z_]+)\\s*(!=|<=|>=|=|<|>)\\s*([A-Z_0-9.+-]+)$")
var _draft_set := RegEx.create_from_string("^([A-Z_]+)\\s*([+*/-]=?|=)\\s*([A-Z_0-9.+-]+)$")
var _draft_call := RegEx.create_from_string("^([A-Z_]+)\\(([^()]*)\\)$")
var _call := RegEx.create_from_string("^(.+)\\.([A-Z_]+)\\(([^()]*)\\)$")


func _effect_lines(ops:Array,target:String,indent:String,repeat_count:=1)->PackedStringArray:
	var lines:=PackedStringArray()
	var outer:=indent
	if repeat_count>1:
		lines.append(outer+"REPEAT %d"%repeat_count)
		indent+=NEST
	var i:=0
	while i<ops.size():
		var op:Dictionary=ops[i]
		var effect:=_effect_v2(op,target)
		if op.get("field")=="TARGET_GROUP" and i+1<ops.size() and ops[i+1].get("field")=="BEHAVIOR_MODE" and ops[i+1].value in ["FOLLOW","CHASE","FLEE"]:
			var verb:String="RUN_AWAY" if ops[i+1].value=="FLEE" else ops[i+1].value
			effect=(target+"." if not target.is_empty() else "")+verb+"("+str(op.value)+")"
			i+=1
		lines.append(indent+effect)
		i+=1
	if repeat_count>1:lines.append(outer+"END")
	return lines


func _alias_for(id: String, bindings: Dictionary) -> String:
	if bindings.has(id):
		return bindings[id]
	var base := "LUNA" if id == _player_id else _invalid_alias.sub(id.to_upper().trim_prefix("MEADOWS_"),"_",true)
	if base.is_empty() or _alias_name.search(base) == null or base in RESERVED:
		base = "OBJECT_" + base
	var label := base
	var i := 2
	while label in bindings.values():
		label = base + "_" + str(i)
		i += 1
	bindings[id] = label
	return label


func _selector(row: Dictionary, bindings: Dictionary) -> String:
	var members: Array[String] = []
	for id: String in ([row.target] + row.others if not row.target.is_empty() else []):
		members.append(_alias_for(id,bindings))
	for scope: Dictionary in row.scopes:
		members.append("%s(%s)" % [str(scope.scope).to_upper(),str(scope.species).to_upper()])
	return "GROUP(" + ", ".join(members) + ")" if members.size() > 1 else (members[0] if members else "")


func encode(name: String, host: String, rows: Array, bank, entity_name: Callable, _species_name: Callable, player_id := "LUNA") -> String:
	_player_id = player_id
	var bindings := {_player_id:"LUNA"}
	var carrier := "NOTEBOOK" if host.is_empty() else _alias_for(host,bindings)
	var body: PackedStringArray = []
	for row: Dictionary in rows:
		var program: Dictionary = bank.parse(row.source).get("program",{})
		var target := _selector(row,bindings)
		var explicit := str(row.get("event_id",""))
		var event_owner := _alias_for(explicit,bindings) if not explicit.is_empty() else target
		body.append("")
		if program.is_empty() or not row.when:
			body.append("WHEN")
		elif program.trigger.kind == "EVERY":
			body.append("EVERY %d %s" % [program.trigger.minutes,program.trigger.get("unit","MINUTES")])
		else:
			var token: String = EVENT_V2.get(program.trigger.event,program.trigger.event)
			var owner := (carrier if not host.is_empty() else "SELF") if program.trigger.source == "SELF" else event_owner
			body.append("WHEN " + (owner + "." if not owner.is_empty() else "") + token)
		if not program.is_empty():
			var guards: Array = bank.conditions(program)
			# Only draft rows need an explicit target marker without a command.
			if not target.is_empty() and not row.action and guards.is_empty() \
					and (not row.when or program.trigger.kind == "EVERY" or program.trigger.get("source") == "SELF" or not explicit.is_empty()):
				body.append(NEST + "TARGET " + target)
			if not guards.is_empty():
				var subject := "LUNA" if program.action.kind == "SPAWN" else target
				var conditions: Array[String] = []
				for gate: Dictionary in guards:
					conditions.append("%s%s %s %s" % [subject + "." if not subject.is_empty() else "",FIELD_V2.get(gate.field,gate.field),gate.get("op","="),_value(gate.value)])
				body.append(NEST + "IF " + " AND ".join(conditions))
			if row.action:
				body.append_array(_effect_lines(bank.actions(program),target,NEST + (NEST if not guards.is_empty() else ""),bank.repetitions(program)))
				var alternate:Array=bank.otherwise(program)
				if not alternate.is_empty():
					body.append(NEST+"ELSE")
					body.append_array(_effect_lines(alternate,target,NEST+NEST,bank.repetitions(program,false)))
			if not guards.is_empty():
				body.append(NEST + "END")
		body.append("END")
	var lines: PackedStringArray = ["NAME " + JSON.stringify(name)]
	for id: String in bindings:
		if id == _player_id:
			continue
		lines.append("BIND " + bindings[id] + " = " + JSON.stringify(id) + _comment(entity_name.call(id)))
	lines.append("ON " + carrier)
	lines.append_array(body)
	return "\n".join(lines)


func _effect_v2(action: Dictionary, target: String) -> String:
	if action.kind=="WAIT":return "WAIT %d SECONDS"%int(action.value)
	var prefix := target + "." if not target.is_empty() else ""
	match action.kind:
		"SPAWN": return "SPAWN(CAT, %d)" % action.get("count",1)
		"HEAL": return prefix + "HEAL(%d)" % int(action.value)
		"JUMP": return prefix + "JUMP()"
		_:
			if action.field == "IS_ASLEEP":
				return prefix + ("SLEEP()" if action.value else "WAKE()")
			if action.field == "BEHAVIOR_MODE" and action.value in ["IDLE","WANDER"]:
				return prefix + ("STOP()" if action.value == "IDLE" else "WANDER()")
			var operation: String = action.get("operator","=")
			return prefix + "%s %s %s" % [FIELD_V2.get(action.field,action.field),operation if operation == "=" else operation.trim_suffix("="),_value(action.value) if operation == "=" else String.num(float(action.value),4)]


func _parts(raw: String) -> Array[String]:
	var result: Array[String] = []
	var depth := 0
	var left := 0
	for i in raw.length():
		if raw[i] == "(":
			depth += 1
		elif raw[i] == ")":
			depth -= 1
		elif raw[i] == "," and depth == 0:
			result.append(raw.substr(left,i-left).strip_edges())
			left = i+1
		if depth < 0:
			return []
	if depth != 0:
		return []
	result.append(raw.substr(left).strip_edges())
	return result


func _resolve(raw: String, bindings: Dictionary, depth := 0) -> Dictionary:
	if depth > 8:
		return {}
	raw = raw.strip_edges().to_upper()
	if bindings.has(raw):
		return {"ids":[bindings[raw]],"scopes":[]}
	for scope in ["SCREEN","WORLD"]:
		if raw.begins_with(scope+"(") and raw.ends_with(")"):
			var species := raw.substr(scope.length()+1,raw.length()-scope.length()-2)
			if _alias_name.search(species) != null:
				return {"ids":[],"scopes":[{"scope":scope.to_lower(),"species":species.to_lower()}]}
	if raw.begins_with("GROUP(") and raw.ends_with(")"):
		var result := {"ids":[],"scopes":[]}
		var values := _parts(raw.substr(6,raw.length()-7))
		if values.is_empty() or values.size() > 32:
			return {}
		for value in values:
			var found := _resolve(value,bindings,depth+1)
			if found.is_empty():
				return {}
			for id in found.ids:
				if id not in result.ids:
					result.ids.append(id)
			for group in found.scopes:
				if group not in result.scopes:
					result.scopes.append(group)
		return result
	return {}


func _attach_selector(section: Dictionary, selector: Dictionary) -> bool:
	if selector.is_empty():
		return false
	if section.ids.is_empty() and section.scopes.is_empty():
		section.ids = selector.ids
		section.scopes = selector.scopes
		return true
	return section.ids == selector.ids and section.scopes == selector.scopes


func _field(raw: String, guard := false) -> String:
	return Bank.field_name(raw,guard)


func decode(text: String, validate: Callable, max_rules: int, player_id := "LUNA") -> Dictionary:
	_player_id = player_id
	if text.strip_edges().to_upper().begins_with("SCRIPT "):
		return _decode_legacy(text,validate,max_rules)
	if text.length() > CHARACTER_LIMIT:
		return _fault(1,"Слишком длинный скрипт")
	var name := ""
	var host := ""
	var header := 0
	var bindings := {"LUNA":_player_id}
	var sections: Array[Dictionary] = []
	var section := {}
	var in_if := false
	var seen_if := false
	var in_else:=false
	var in_repeat:=false
	var lines := text.replace("\r","").split("\n")
	for index in lines.size():
		var n := index + 1
		var raw := _strip_comment(lines[index])
		if raw.is_empty():
			continue
		var line := raw.to_upper()
		var verb := line.get_slice(" ",0)
		var rest := raw.substr(verb.length()).strip_edges()
		if header == 0:
			var value: Variant = _name(rest,true) if verb == "NAME" else null
			if value == null or value.length() > 48 or "\n" in value or "\r" in value:
				return _fault(n,'Укажи название: NAME "Мой скрипт"')
			name = value
			header = 1
			continue
		if header == 1:
			if verb == "BIND":
				var eq := rest.find("=")
				var symbol := rest.left(eq).strip_edges().to_upper() if eq >= 0 else ""
				var id: Variant = _name(rest.substr(eq+1).strip_edges(),true) if eq >= 0 else null
				if symbol == "LUNA" and id == _player_id:
					continue
				if _alias_name.search(symbol) == null or symbol in RESERVED or bindings.has(symbol) or id == null or id.is_empty() or id in bindings.values():
					return _fault(n,"Укажи уникальное имя и настоящий ID объекта")
				bindings[symbol] = id
				continue
			if verb != "ON" or (rest.to_upper() != "NOTEBOOK" and not bindings.has(rest.to_upper())):
				return _fault(n,"Укажи носитель: ON NOTEBOOK или имя из BIND")
			host = str(bindings.get(rest.to_upper(),""))
			header = 2
			continue
		if section.is_empty():
			if verb not in ["WHEN","EVERY"]:
				return _fault(n,"Начни правило с WHEN или EVERY")
			if sections.size() >= max_rules:
				return _fault(n,"Слишком много правил")
			section = _new_rule(n)
			section.event_selector = {}
			section.guard_selector = {}
			section.event_id = ""
			in_if = false
			seen_if = false
			in_else=false
			in_repeat=false
			if verb == "EVERY":
				section.trigger = "EVERY " + rest.to_upper()
			elif not rest.is_empty():
				var m := _member.search(rest.to_upper())
				var owner := m.get_string(1).strip_edges() if m else ""
				var event := m.get_string(2) if m else rest.to_upper()
				var old: String = {"DROP":"DROPPED","THROW":"THROWN","PICKUP":"PICKED_UP","LAND":"LANDS","JUMP":"JUMPED","HURT":"HURT","HEAL":"HEALED","SLEEP":"SLEPT","WAKE":"WOKE"}.get(event,"")
				if old.is_empty():
					return _fault(n,"Неизвестное событие")
				var self_event: bool = old in ["DROPPED","THROWN","PICKED_UP"] or (old == "LANDS" and not owner.is_empty() and (owner == "SELF" or (bindings.has(owner) and bindings[owner] == host)))
				if self_event:
					if owner != "SELF" and (owner.is_empty() or str(bindings.get(owner,"")) != host or host.is_empty()):
						return _fault(n,"Событие предмета должно относиться к носителю ON")
					section.trigger = "WHEN SELF." + old
				else:
					section.trigger = "WHEN ACTOR." + old
					if not owner.is_empty():
						section.event_selector = _resolve(owner,bindings)
						if section.event_selector.is_empty():
							return _fault(n,"Неизвестный участник события")
			continue
		if verb == "END":
			if not rest.is_empty():
				return _fault(n,"После END не нужно ничего писать")
			if in_repeat:
				if (section.otherwise if in_else else section.actions).is_empty():return _fault(n,"Добавь действие внутри REPEAT")
				in_repeat=false
				continue
			if in_if:
				if in_else and section.otherwise.is_empty():return _fault(n,"Добавь действие после ELSE")
				in_if = false
				continue
			var spawn: bool = section.actions.size() == 1 and str(section.actions[0]).begins_with("SPAWN CAT")
			if not section.guard_selector.is_empty():
				if spawn and section.guard_selector.ids == [_player_id] and section.guard_selector.scopes.is_empty():
					section.luna_guard = true
				elif not _attach_selector(section,section.guard_selector):
					return _fault(section.line,"Условие и действия относятся к одной цели")
			if not section.event_selector.is_empty():
				if section.ids.is_empty() and section.scopes.is_empty():
					_attach_selector(section,section.event_selector)
				elif section.ids != section.event_selector.ids or section.scopes != section.event_selector.scopes:
					if section.event_selector.ids.size() != 1 or not section.event_selector.scopes.is_empty():
						return _fault(section.line,"Отдельный источник события должен быть одним конкретным существом")
					section.event_id = section.event_selector.ids[0]
			sections.append(section)
			section = {}
			continue
		if verb=="ELSE":
			if not in_if or in_else or in_repeat or not rest.is_empty() or section.actions.is_empty():
				return _fault(n,"ELSE возможен только после действий внутри IF")
			in_else=true
			continue
		if verb == "TARGET":
			if in_repeat:return _fault(n,"Цель указывается перед REPEAT")
			if not _attach_selector(section,_resolve(rest,bindings)):
				return _fault(n,"Неизвестная или другая цель")
			continue
		if verb == "IF":
			if seen_if or in_repeat or section.has("repeat") or not section.actions.is_empty():
				return _fault(n,"Условия должны стоять перед действиями")
			in_if = true
			seen_if = true
			for clause in rest.to_upper().split(" AND "):
				var match_check := _check.search(clause)
				if match_check == null:
					var draft := _draft_check.search(clause)
					if draft == null:
						return _fault(n,"Укажи условие, например FOX.HEALTH < 35")
					section.guards.append("%s %s %s" % [_field(draft.get_string(1),true),draft.get_string(2),draft.get_string(3)])
					continue
				var target := match_check.get_string(1).strip_edges()
				var property := _field(match_check.get_string(2),true)
				var selector := _resolve(target,bindings)
				if target == "LUNA" and not bindings.has("LUNA") and section.trigger.begins_with("EVERY"):
					section.luna_guard = true
				elif selector.is_empty() or (not section.guard_selector.is_empty() and section.guard_selector != selector):
					return _fault(n,"Условия относятся к одной цели правила")
				else:
					section.guard_selector = selector
				section.guards.append("%s %s %s" % [property,match_check.get_string(3),match_check.get_string(4)])
			continue
		if seen_if and not in_if:
			return _fault(n,"Действия после IF должны находиться внутри него")
		var destination:Array=section.otherwise if in_else else section.actions
		var repeat_key:="otherwise_repeat" if in_else else "repeat"
		if verb=="REPEAT":
			if in_repeat or section.has(repeat_key) or not destination.is_empty() or not rest.is_valid_int() or int(rest)<1 or int(rest)>Bank.MAX_REPEAT:
				return _fault(n,"REPEAT: один блок, от 1 до %d"%Bank.MAX_REPEAT)
			section[repeat_key]=int(rest)
			in_repeat=true
			continue
		if section.has(repeat_key) and not in_repeat:
			return _fault(n,"Все действия ветки должны быть внутри REPEAT")
		if verb=="WAIT":
			var units:=rest.to_upper().split(" ",false)
			if units.size()!=2 or not units[0].is_valid_int() or units[1] not in ["SEC","SECONDS"] or int(units[0]) not in range(1,61):
				return _fault(n,"WAIT: от 1 до 60 SECONDS")
			destination.append("WAIT %d SECONDS"%int(units[0]))
			continue
		var compact := line.replace(" ","").replace("\t","")
		if compact.begins_with("SPAWN(") and compact.ends_with(")"):
			if in_else or in_repeat:return _fault(n,"SPAWN не поддерживает ELSE или REPEAT")
			var args := _parts(compact.substr(6,compact.length()-7))
			if args.size() not in [1,2] or args[0] != "CAT" or (args.size() == 2 and (not args[1].is_valid_int() or int(args[1]) not in range(1,7))):
				return _fault(n,"SPAWN(CAT, число от 1 до 6)")
			destination.append("SPAWN CAT" + (" "+args[1] if args.size()==2 and args[1]!="1" else ""))
			continue
		var assigned := _set.search(line)
		var called := _call.search(line)
		var actor := assigned.get_string(1) if assigned else (called.get_string(1) if called else "")
		var field := ""
		var operation := "="
		var value := ""
		var command := ""
		var args := ""
		if assigned or called:
			if not _attach_selector(section,_resolve(actor,bindings)):
				return _fault(n,"Укажи одну цель правила (имя из BIND или GROUP)")
			if assigned:
				field = assigned.get_string(2)
				operation = assigned.get_string(3)
				value = assigned.get_string(4)
			else:
				command = called.get_string(2)
				args = called.get_string(3).strip_edges()
		else:
			var draft_set := _draft_set.search(line)
			var draft_call := _draft_call.search(line)
			if draft_set:
				field = draft_set.get_string(1)
				operation = draft_set.get_string(2)
				value = draft_set.get_string(3)
			elif draft_call:
				command = draft_call.get_string(1)
				args = draft_call.get_string(2).strip_edges()
			else:
				return _fault(n,"Нужно действие над объектом")
		if not field.is_empty():
			destination.append("SET %s %s %s" % [_field(field),operation if operation.ends_with("=") else operation+"=",value])
		elif command in ["JUMP","SLEEP","WAKE"] and args.is_empty():
			destination.append("JUMP" if command == "JUMP" else ("SET IS_ASLEEP = ON" if command == "SLEEP" else "SET IS_ASLEEP = OFF"))
		elif command == "HEAL" and args.is_valid_int():
			destination.append("HEAL BY "+args)
		elif command in ["FOLLOW","RUN_AWAY","CHASE"] and args in ["LUNA","ANY","TREE","FRIDGE"]:
			destination.append("SET TARGET_GROUP = " + args)
			destination.append("SET BEHAVIOR_MODE = " + ("FLEE" if command == "RUN_AWAY" else command))
		elif command in ["WANDER","STOP"] and args.is_empty():
			destination.append("SET BEHAVIOR_MODE = " + ("IDLE" if command == "STOP" else command))
		else:
			return _fault(n,"Неизвестное или неподдерживаемое действие")
	if not section.is_empty():
		return _fault(lines.size(),"Закрой правило END")
	if sections.is_empty():
		return _fault(lines.size(),"Добавь хотя бы одно правило")
	return _build_result(name,host,sections,validate)


func _value(value: Variant) -> String:
	return ("ON" if value else "OFF") if value is bool else str(value)


func _effect(action: Dictionary) -> String:
	match action.kind:
		"SPAWN": return "SPAWN CAT"
		"HEAL": return "HEAL BY %d" % int(action.value)
		"JUMP": return "JUMP"
		_: return "SET %s = %s" % [action.field,_value(action.value)]


func _comment(label: String) -> String:
	return "" if label.is_empty() else "  # " + label.replace("\n"," ").replace("\r"," ")


func _strip_comment(line: String) -> String:
	var quoted := false
	var escaped := false
	for i in line.length():
		var char := line[i]
		if escaped:
			escaped = false
			continue
		if quoted and char == "\\":
			escaped = true
		elif char == "\"":
			quoted = not quoted
		elif not quoted and char == "#":
			return line.left(i).strip_edges()
	return line.strip_edges()


func _name(raw: String, require_quotes := false) -> Variant:
	if raw.begins_with("\""):
		var value: Variant = JSON.parse_string(raw)
		return value if value is String else null
	return raw if not require_quotes and _bare.search(raw) != null else null


func _fault(line: int, reason: String) -> Dictionary:
	return {"ok":false,"line":line,"reason":reason}


func _new_rule(line: int) -> Dictionary:
	return {"line":line,"ids":[],"scopes":[],"trigger":"","guards":[],"actions":[],"otherwise":[],"part":0}


func _decode_legacy(text: String, validate: Callable, max_rules: int) -> Dictionary:
	if text.length() > CHARACTER_LIMIT:
		return _fault(1,"Слишком длинный скрипт")
	var name := ""
	var host := ""
	var header := 0
	var rules: Array[Dictionary] = []
	var rule := {}
	var raw_lines := text.replace("\r","").split("\n")
	for index in raw_lines.size():
		var line := _strip_comment(raw_lines[index])
		if line.is_empty():
			continue
		var n := index + 1
		var verb := line.get_slice(" ",0).to_upper()
		var rest := line.substr(verb.length()).strip_edges()
		if header == 0:
			var value: Variant = _name(rest,true) if verb == "SCRIPT" else null
			if value == null:
				return _fault(n,"Начни с SCRIPT и названия в кавычках")
			if value.length() > 48 or "\n" in value or "\r" in value:
				return _fault(n,"Название должно умещаться в одну строку (до 48 знаков)")
			name = value
			header = 1
			continue
		if header == 1:
			if verb != "CARRIER":
				return _fault(n,"Укажи CARRIER NOTEBOOK или CARRIER ENTITY и ID предмета")
			if rest.to_upper() != "NOTEBOOK":
				var value: Variant = _name(rest.substr(7).strip_edges()) if rest.to_upper().begins_with("ENTITY ") else null
				if value == null or value.is_empty():
					return _fault(n,"После CARRIER ENTITY нужен ID предмета")
				host = value
			header = 2
			continue
		if verb == "RULE":
			if rest != str(rules.size()+1):
				return _fault(n,"Нумеруй правила подряд, начиная с 1")
			if rules.size() >= max_rules:
				return _fault(n,"В одном скрипте не больше %d правил" % max_rules)
			rule = _new_rule(n)
			rules.append(rule)
			continue
		if rule.is_empty():
			return _fault(n,"После носителя добавь RULE 1")
		match verb:
			"TARGET":
				var kind := rest.get_slice(" ",0).to_lower()
				var value: Variant = _name(rest.substr(kind.length()).strip_edges())
				if rule.part != 0 or value == null or value.is_empty():
					return _fault(n,"Укажи цель перед событием: TARGET ENTITY, SCREEN или WORLD")
				if kind == "entity":
					if value in rule.ids:
						return _fault(n,"Эта цель уже указана")
					rule.ids.append(value)
				elif kind in ["screen","world"]:
					var scope := {"species":str(value).to_lower(),"scope":kind}
					if scope in rule.scopes:
						return _fault(n,"Эта группа уже указана")
					rule.scopes.append(scope)
				else:
					return _fault(n,"Доступные цели: ENTITY, SCREEN и WORLD")
			"WHEN","EVERY":
				if rule.part != 0 or not rule.trigger.is_empty():
					return _fault(n,"У правила должно быть одно событие")
				if verb == "WHEN":
					if not EVENTS.has(rest.to_upper()):
						return _fault(n,"Неизвестное событие: " + rest)
					var e: Array = EVENTS[rest.to_upper()]
					rule.trigger = "WHEN %s.%s" % e
				else:
					rule.trigger = "EVERY " + rest.to_upper()
				rule.part = 1
			"IF","AND","THEN":
				rest = " ".join(rest.to_upper().replace("\t"," ").split(" ",false))
				if verb == "IF" and rule.part > 1 or verb == "THEN" and rule.part > 2 or verb == "AND" and rule.part < 2:
					return _fault(n,"Порядок блока: событие, IF с условиями, THEN с действиями")
				if verb == "IF" or (verb == "AND" and rule.part == 2):
					if _predicate.search(rest) == null:
						return _fault(n,"Укажи проверку свойства, например HP < 35")
					rule.part = 2
					rule.guards.append(rest)
				else:
					if _assignment.search(rest) == null and rest not in ["JUMP","SPAWN CAT"] and not rest.begins_with("HEAL BY ") and not rest.begins_with("WAIT ") and not rest.begins_with("REPEAT "):
						return _fault(n,"Нужно действие, например SET SIZE = 1.2")
					rule.part = 3
					rule.actions.append(rest)
			_:
				return _fault(n,"Неизвестная строка: " + verb)
	if rules.is_empty():
		return _fault(raw_lines.size(),"Добавь хотя бы RULE 1")

	return _build_result(name,host,rules,validate)


func _legacy_ops(commands:Array)->Array:
	var ops:Array=[]
	for command:String in commands:
		match command:
			"SPAWN CAT":ops.append(command)
			"JUMP":ops.append("JUMP ACTOR")
			_:
				if command.begins_with("SPAWN CAT ") or command.begins_with("WAIT ") or command.begins_with("REPEAT "):ops.append(command)
				elif command.begins_with("HEAL BY "):ops.append("HEAL ACTOR "+command.substr(5))
				elif command.begins_with("SET "):ops.append("SET ACTOR."+command.substr(4))
	return ops


func _build_result(name: String, host: String, rules: Array[Dictionary], validate: Callable) -> Dictionary:
	var rows: Array[Dictionary] = []
	for section in rules:
		var action: bool = not section.actions.is_empty()
		var timed: bool = not section.trigger.is_empty()
		var spawn: bool = section.actions.size() == 1 and str(section.actions[0]).begins_with("SPAWN CAT")
		var legacy: String = section.trigger if timed else ("EVERY 1 MIN" if spawn else "WHEN SELF.DROPPED")
		var alias := "LUNA" if spawn else "ACTOR"
		if section.get("luna_guard",false) and not spawn:
			return _fault(section.line,"Условие LUNA относится только к спавну")
		if not section.guards.is_empty():
			legacy += " IF " + (" AND ".join(section.guards.map(func(gate): return alias + "." + gate)))
		var ops:=_legacy_ops(section.actions)
		if section.has("repeat"):ops.push_front("REPEAT %d"%section.repeat)
		legacy += " THEN " + (" AND ".join(ops) if action else "SET ACTOR.IS_ASLEEP = ON")
		if not section.otherwise.is_empty():
			var alternative:=_legacy_ops(section.otherwise)
			if section.has("otherwise_repeat"):alternative.push_front("REPEAT %d"%section.otherwise_repeat)
			legacy+=" ELSE "+" AND ".join(alternative)
		var program: Dictionary = validate.call(legacy,str(section.get("event_id","")))
		if program.is_empty():
			return _fault(section.line,"Проверь совместимость события, условий и действий в правиле")
		var ids: Array = section.ids
		rows.append({"line":section.line,"program":program,"when":timed,"action":action,"target":ids[0] if ids else "",
			"others":ids.slice(1),"scopes":section.scopes,"event_id":section.get("event_id","")})
	return {"ok":true,"name":name,"host":host,"rows":rows}
