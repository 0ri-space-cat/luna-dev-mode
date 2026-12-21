extends RefCounted
## Editor document. A rule's explicit selectors define who each unqualified operation acts on.
## Internal participant aliases belong to the runtime AST and never leak into this notation.
const CHARACTER_LIMIT := 18000
const NEST := "   "
const EVENTS := {
	"THROWN":["SELF","THROWN"], "DROPPED":["SELF","DROPPED"],
	"PICKED_UP":["SELF","PICKED_UP"], "ITEM_LANDS":["SELF","LANDS"],
	"JUMPED":["ACTOR","JUMPED"], "LANDS":["ACTOR","LANDS"], "HURT":["ACTOR","HURT"],
}
var _bare := RegEx.create_from_string("^[A-Za-z0-9_][A-Za-z0-9_.:-]*$")
var _predicate := RegEx.create_from_string("^[A-Z_]+ *[!=<>]+ *[A-Z_0-9.+-]+$")
var _assignment := RegEx.create_from_string("^SET [A-Z_]+ *= *[A-Z_0-9.+-]+$")


func encode(name: String, host: String, rows: Array, bank, entity_name: Callable, species_name: Callable) -> String:
	var carrier := "NOTEBOOK" if host.is_empty() else "ENTITY " + JSON.stringify(host) + _comment(entity_name.call(host))
	var lines: PackedStringArray = ["SCRIPT " + JSON.stringify(name), "CARRIER " + carrier]
	for i in rows.size():
		var row: Dictionary = rows[i]
		var program: Dictionary = bank.parse(row.source).get("program",{})
		lines.append("")
		lines.append("RULE %d" % (i+1))
		for id in ([row.target] + row.others if not row.target.is_empty() else []):
			lines.append(NEST + "TARGET ENTITY " + JSON.stringify(id) + _comment(entity_name.call(id)))
		for scope in row.scopes:
			var title: String = species_name.call(scope.species)
			var note := title + (" · текущий сектор" if scope.scope == "screen" else " · вся Этерния")
			lines.append(NEST + "TARGET " + str(scope.scope).to_upper() + " " + str(scope.species) + _comment(note))
		if program.is_empty():
			continue
		if row.when:
			var event: Dictionary = program.trigger
			if event.kind == "EVERY":
				lines.append(NEST + "EVERY %d MIN" % event.minutes)
			else:
				var token: String = "ITEM_LANDS" if event.event == "LANDS" and event.source == "SELF" else event.event
				lines.append(NEST + "WHEN " + token)
		var first := true
		for gate in bank.conditions(program):
			var label := "IF " if first else "AND "
			lines.append(NEST + label + ("%s %s %s" % [gate.field,gate.get("op","="),_value(gate.value)]))
			first = false
		if row.action:
			first = true
			for action in bank.actions(program):
				lines.append(NEST + ("THEN " if first else "AND ") + _effect(action))
				first = false
	return "\n".join(lines)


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
	return {"line":line,"ids":[],"scopes":[],"trigger":"","guards":[],"actions":[],"part":0}


func decode(text: String, validate: Callable, max_rules: int) -> Dictionary:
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
					if _assignment.search(rest) == null and rest not in ["JUMP","SPAWN CAT"] and not rest.begins_with("HEAL BY "):
						return _fault(n,"Нужно действие, например SET SIZE = 1.2")
					rule.part = 3
					rule.actions.append(rest)
			_:
				return _fault(n,"Неизвестная строка: " + verb)
	if rules.is_empty():
		return _fault(raw_lines.size(),"Добавь хотя бы RULE 1")

	var rows: Array[Dictionary] = []
	for section in rules:
		var action: bool = not section.actions.is_empty()
		var timed: bool = not section.trigger.is_empty()
		var legacy: String = section.trigger if timed else ("EVERY 1 MIN" if section.actions == ["SPAWN CAT"] else "WHEN SELF.DROPPED")
		var alias := "LUNA" if section.actions == ["SPAWN CAT"] else "ACTOR"
		if not section.guards.is_empty():
			legacy += " IF " + (" AND ".join(section.guards.map(func(gate): return alias + "." + gate)))
		var ops: Array = []
		for command: String in section.actions:
			match command:
				"SPAWN CAT": ops.append(command)
				"JUMP": ops.append("JUMP ACTOR")
				_:
					if command.begins_with("HEAL BY "):
						ops.append("HEAL ACTOR " + command.substr(5))
					elif command.begins_with("SET "):
						ops.append("SET ACTOR." + command.substr(4))
		legacy += " THEN " + (" AND ".join(ops) if action else "SET ACTOR.IS_ASLEEP = ON")
		var program: Dictionary = validate.call(legacy)
		if program.is_empty():
			return _fault(section.line,"Проверь совместимость события, условий и действий в правиле")
		var ids: Array = section.ids
		rows.append({"line":section.line,"program":program,"when":timed,"action":action,"target":ids[0] if ids else "",
			"others":ids.slice(1),"scopes":section.scopes})
	return {"ok":true,"name":name,"host":host,"rows":rows}
