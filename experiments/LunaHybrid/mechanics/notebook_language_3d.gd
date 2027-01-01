extends RefCounted
## Finite, typed subset of the F6 V2 notebook language. No host code execution.
const EVENTS=["JUMP","LAND","HURT","HEAL","SLEEP","WAKE","DROP","PICKUP","THROW"]
const CARRIER_EVENTS=["DROP","LAND","PICKUP","THROW"]
const NUM={"SIZE":"size","SCALE":"size","BODY_SIZE":"size","SPEED":"speed","MOVE_SPEED":"speed","GRAVITY_SCALE":"gravity_scale","MASS":"mass","HEALTH":"health","HP":"health"}
const BOOL={"ASLEEP":"asleep","IS_ASLEEP":"asleep","AI_ENABLED":"ai_enabled","PICKABLE":"pickable","RIDEABLE":"rideable","IS_ALIVE":"alive","ALIVE":"alive","IS_AIRBORNE":"airborne"}
const RESERVED=["LUNA","NAME","ON","NOTEBOOK","BIND","WHEN","EVERY","IF","END","TRUE","FALSE","GROUP","SCREEN","WORLD","SELF","SPAWN","WAIT","REPEAT","ELSE","AND"]
const MAX_REPEAT:=10
static func parse(source:String, available:Dictionary)->Dictionary:
	if source.length()>18000:return _err(0,"Слишком длинная программа")
	var name_re:=RegEx.create_from_string('^NAME (.+)$')
	var bind_re:=RegEx.create_from_string('^BIND ([A-Z][A-Z0-9_]{0,31})\\s*=\\s*(.+)$')
	var event_re:=RegEx.create_from_string('^WHEN ([A-Z][A-Z0-9_]*)\\s*\\.\\s*([A-Z]+)$')
	var timer_re:=RegEx.create_from_string('^EVERY ([0-9]{1,4}) (SEC|SECONDS|MIN|MINUTES)$')
	var test_re:=RegEx.create_from_string('^(.+)\\s*\\.\\s*([A-Z_]+)\\s*(<=|>=|!=|=|<|>)\\s*(.+)$')
	var set_re:=RegEx.create_from_string('^(.+)\\s*\\.\\s*([A-Z_]+)\\s*(\\+=|-=|\\*=|/=|=|\\+|\\-|\\*|/)\\s*(.+)$')
	var verb_re:=RegEx.create_from_string('^(.+)\\s*\\.\\s*(HEAL|SLEEP|WAKE)\\s*\\(([^)]*)\\)$')
	var binds:Dictionary={};var rules:Array=[];var title:="";var carrier:="NOTEBOOK";var title_seen:=false;var on:=false;var rule:Dictionary={};var in_if:=false;var seen_if:=false;var closed_if:=false;var in_else:=false;var in_repeat:=false
	var lines:=source.split("\n")
	for i in lines.size():
		var s:=_normalize_line(lines[i]);if s.is_empty():continue
		var m:RegExMatch
		if not title_seen:
			m=name_re.search(s);if m==null:return _err(i,"Ожидается NAME")
			var name:Variant=JSON.parse_string(m.get_string(1))
			if not name is String or name.length()>48 or "\n" in name or "\r" in name:return _err(i,"Укажи название в кавычках")
			title=name;title_seen=true;continue
		if not on:
			if s.begins_with("ON "):
				carrier=s.trim_prefix("ON ")
				if carrier!="NOTEBOOK" and (not binds.has(carrier) or not carrier_value(available.get(binds[carrier]))):return _err(i,"Недоступный предмет-носитель")
				on=true;continue
			m=bind_re.search(s);if m==null:return _err(i,"Ожидается привязка или ON NOTEBOOK")
			var alias:=m.get_string(1);var id:Variant=JSON.parse_string(m.get_string(2))
			if not id is String:return _err(i,"Укажи настоящий ID в кавычках")
			if alias=="LUNA" and id=="LUNA":continue
			if alias in RESERVED or binds.has(alias) or not available.has(id) or binds.values().has(id):return _err(i,"Недопустимая или повторная привязка")
			binds[alias]=id;continue
		if rule.is_empty():
			if rules.size()>=5:return _err(i,"Не более пяти правил")
			m=event_re.search(s)
			if m!=null:
				var who:=m.get_string(1);var event:=m.get_string(2)
				if who=="SELF" and carrier!="NOTEBOOK":who=carrier
				var item:bool=who!="LUNA" and binds.has(who) and carrier_value(available.get(binds[who]))
				if event not in EVENTS or (who!="LUNA" and not binds.has(who)) or (item and (who!=carrier or event not in CARRIER_EVENTS)) or (not item and event in ["DROP","PICKUP","THROW"]) or (who=="LUNA" and event not in ["JUMP","LAND"]) or (who!="LUNA" and event=="JUMP"):return _err(i,"Недоступное событие")
				rule={"source":who,"event":event,"actions":[],"otherwise":[],"conditions":[],"period":0.,"target":""};continue
			m=timer_re.search(s)
			if m!=null:
				var period:=float(m.get_string(1))
				if not is_finite(period) or period<1. or period>1440. or not is_equal_approx(period,roundf(period)):return _err(i,"Интервал вне диапазона")
				rule={"source":"","event":"TIMER","actions":[],"otherwise":[],"conditions":[],"period":period,"unit":"SECONDS" if m.get_string(2) in ["SEC","SECONDS"] else "MINUTES","target":""};continue
			return _err(i,"Ожидается WHEN или EVERY")
		var branch:Array=rule.otherwise if in_else else rule.actions
		var repeat_key:="otherwise_repeat" if in_else else "repeat"
		if s=="END":
			if in_repeat:
				if branch.is_empty():return _err(i,"Добавь действие внутри REPEAT")
				in_repeat=false;continue
			if in_if:
				if in_else and rule.otherwise.is_empty():return _err(i,"Добавь действие после ELSE")
				in_if=false;closed_if=true;continue
			if rule.actions.is_empty() or rule.target.is_empty() or not _branch_valid(rule.actions) or (not rule.otherwise.is_empty() and not _branch_valid(rule.otherwise)):return _err(i,"Пустое или недопустимое правило")
			for action in rule.actions+rule.otherwise:
				action.target=rule.target;action.condition=rule.conditions[0].duplicate() if not rule.conditions.is_empty() else {}
			rules.append(rule);rule={};seen_if=false;closed_if=false;in_else=false;in_repeat=false;continue
		if closed_if:return _err(i,"Действия после IF должны быть внутри него")
		if s=="ELSE":
			if not in_if or in_else or in_repeat or rule.actions.is_empty():return _err(i,"ELSE возможен только после действий внутри IF")
			in_else=true;continue
		if s.begins_with("IF "):
			if in_if or seen_if or in_repeat or not rule.actions.is_empty() or rule.has("repeat"):return _err(i,"Условия должны стоять перед действиями")
			var fields:Dictionary={}
			for clause in s.trim_prefix("IF ").split(" AND "):
				m=test_re.search(clause)
				if m==null:return _err(i,"Недопустимое условие")
				var typed:=_typed(m.get_string(2),m.get_string(4))
				if not typed.ok or fields.has(typed.field) or (typeof(typed.value)==TYPE_BOOL and m.get_string(3) not in ["=","!="]) or not _attach(rule,m.get_string(1),binds,available):return _err(i,"Недопустимое сравнение")
				fields[typed.field]=true;rule.conditions.append({"target":rule.target,"field":typed.field,"op":m.get_string(3),"value":typed.value})
			in_if=true;seen_if=true;continue
		if s.begins_with("REPEAT "):
			var raw:=s.trim_prefix("REPEAT ")
			if in_repeat or rule.has(repeat_key) or not branch.is_empty() or not raw.is_valid_int() or int(raw)<1 or int(raw)>MAX_REPEAT:return _err(i,"REPEAT: один блок, от 1 до 10")
			rule[repeat_key]=int(raw);in_repeat=true;continue
		if rule.has(repeat_key) and not in_repeat:return _err(i,"Все действия ветки должны быть внутри REPEAT")
		if branch.size()>=12:return _err(i,"Слишком много действий")
		if s.begins_with("WAIT "):
			var parts:=s.split(" ",false)
			if parts.size()!=3 or not parts[1].is_valid_int() or parts[2] not in ["SEC","SECONDS"] or int(parts[1]) not in range(1,61) or branch.any(func(a):return a.op=="WAIT"):return _err(i,"WAIT: от 1 до 60 SECONDS, один раз в ветке")
			branch.append({"target":"","field":"wait","op":"WAIT","value":int(parts[1])});continue
		m=set_re.search(s)
		var action:Dictionary={}
		if m!=null:
			var typed:=_typed(m.get_string(2),m.get_string(4));var op:=m.get_string(3).left(1)
			if not typed.ok or typed.field in ["health","airborne"] or (typeof(typed.value)==TYPE_BOOL and op!="=") or (op!="=" and absf(float(typed.value))>1000000000.) or (op=="/" and is_zero_approx(float(typed.value))):return _err(i,"Недопустимое действие")
			action={"target":m.get_string(1),"field":typed.field,"op":op,"value":typed.value}
		else:
			m=verb_re.search(s);if m==null:return _err(i,"Неизвестное действие")
			var verb:=m.get_string(2);var raw:=m.get_string(3).strip_edges()
			if verb=="HEAL":
				if not raw.is_valid_int() or int(raw)<=0 or int(raw)>100:return _err(i,"Недопустимое лечение")
				action={"target":m.get_string(1),"field":"health","op":"HEAL","value":int(raw)}
			else:
				if not raw.is_empty():return _err(i,"Лишний аргумент")
				action={"target":m.get_string(1),"field":"asleep","op":"=","value":verb=="SLEEP"}
		if not _attach(rule,action.target,binds,available) or branch.any(func(a):return a.field==action.field):return _err(i,"Действие требует одну цель и неповторяющийся параметр")
		var targets:=selector(action.target,binds)
		if rule.source in targets.aliases and ((rule.event=="HEAL" and action.op=="HEAL") or (rule.event in ["SLEEP","WAKE"] and action.field=="asleep")):return _err(i,"Циклическая реакция")
		branch.append(action)
	if not on or not rule.is_empty() or rules.is_empty():return _err(lines.size()-1,"Незавершённая программа")
	return {"ok":true,"name":title if not title.is_empty() else "Новый скрипт","bindings":binds,"carrier":carrier,"rules":rules,"source":source.strip_edges()}
static func _attach(rule:Dictionary,raw:String,binds:Dictionary,available:Dictionary)->bool:
	var selected:=selector(raw,binds)
	if selected.is_empty() or selected.aliases.any(func(a):return carrier_value(available.get(binds[a]))):return false
	if not rule.target.is_empty() and selector(rule.target,binds)!=selected:return false
	if rule.target.is_empty():rule.target=raw.strip_edges()
	return true
static func _branch_valid(actions:Array)->bool:
	return not actions.is_empty() and actions.back().op!="WAIT"
static func guards(rule:Dictionary)->Array:
	if rule.has("conditions"):return rule.conditions
	var actions:Array=rule.get("actions",[])
	return [] if actions.is_empty() or actions[0].get("condition",{}).is_empty() else [actions[0].condition]
static func expanded(rule:Dictionary,passed:bool)->Array:
	var source:Array=rule.get("actions" if passed else "otherwise",[]);var result:Array=[]
	for i in int(rule.get("repeat" if passed else "otherwise_repeat",1)):result.append_array(source)
	return result
static func carrier_value(v:Variant)->bool:
	return (typeof(v)==TYPE_STRING and v=="carrier") or (v is RigidBody3D and v.has_meta("pocket_id"))
static func _normalize_line(raw:String)->String:
	var result:="";var quoted:=false;var escaped:=false;var space:=false
	for c in raw:
		if quoted:
			result+=c
			if escaped:escaped=false;continue
			if c=="\\":escaped=true
			elif c=='"':quoted=false
			continue
		if c=="#":break
		if c in [" ","\t","\r"]:space=true;continue
		if space and not result.is_empty():result+=" "
		space=false
		if c=='"':quoted=true;result+=c
		else:result+=c.to_upper()
	return result.strip_edges()
static func _typed(field:String,raw:String)->Dictionary:
	raw=raw.strip_edges()
	if field in ["HEALTH","HP"]:
		return {"ok":true,"field":"health","value":int(raw)} if raw.is_valid_int() else {"ok":false}
	if NUM.has(field) and RegEx.create_from_string("^[+-]?(?:[0-9]+(?:\\.[0-9]{1,4})?|\\.[0-9]{1,4})$").search(raw)!=null and raw.is_valid_float() and is_finite(float(raw)):return {"ok":true,"field":NUM[field],"value":float(raw)}
	if BOOL.has(field) and raw in ["ON","TRUE","1","OFF","FALSE","0"]:return {"ok":true,"field":BOOL[field],"value":raw in ["ON","TRUE","1"]}
	return {"ok":false}
static func _err(line:int,msg:String)->Dictionary:return {"ok":false,"reason":"Строка %d: %s"%[line+1,msg]}

const SPECIES=["FOX","TURTLE","AXOLOTL","CAT"]
static func selector(raw:String,bindings:Dictionary,depth:=0)->Dictionary:
	if depth>8:return {}
	raw=raw.strip_edges()
	if bindings.has(raw):return {"aliases":[raw],"scopes":[]}
	for scope in ["SCREEN","WORLD"]:
		if raw.begins_with(scope+"(") and raw.ends_with(")"):
			var species:=raw.substr(scope.length()+1,raw.length()-scope.length()-2).strip_edges()
			if species in SPECIES:return {"aliases":[],"scopes":[scope+"("+species+")"]}
			return {}
	if not raw.begins_with("GROUP(") or not raw.ends_with(")"):return {}
	var content:=raw.substr(6,raw.length()-7);var parts:Array=[];var level:=0;var start:=0
	for i in content.length():
		if content[i]=="(":level+=1
		elif content[i]==")":level-=1
		elif content[i]=="," and level==0:parts.append(content.substr(start,i-start));start=i+1
		if level<0:return {}
	if level!=0:return {}
	parts.append(content.substr(start));if parts.size()>32:return {}
	var result:Dictionary={"aliases":[],"scopes":[]}
	for part in parts:
		var one:=selector(part,bindings,depth+1)
		if one.is_empty():return {}
		for key in result:
			for entry in one[key]:
				if entry not in result[key]:result[key].append(entry)
	for key in result:result[key].sort()
	return result
static func encode(doc:Dictionary)->String:
	var lines:PackedStringArray=['NAME '+JSON.stringify(str(doc.name))]
	for alias in doc.bindings:lines.append('BIND %s = %s'%[alias,JSON.stringify(doc.bindings[alias])])
	lines.append("ON "+str(doc.get("carrier","NOTEBOOK")))
	for rule in doc.rules:
		lines.append("")
		lines.append("EVERY %d %s"%[int(rule.period),rule.get("unit","SECONDS")] if rule.event=="TIMER" else "WHEN %s.%s"%[rule.source,rule.event])
		var conditions:=guards(rule)
		if not conditions.is_empty():
			var clauses:PackedStringArray=[]
			for cond in conditions:clauses.append("%s.%s %s %s"%[cond.target,_field_name(cond.field),cond.op,_value(int(cond.value) if cond.field=="health" else cond.value)])
			lines.append("   IF "+" AND ".join(clauses))
		_encode_branch(lines,rule.actions,int(rule.get("repeat",1)),"   " if conditions.is_empty() else "      ")
		if not rule.get("otherwise",[]).is_empty():lines.append("   ELSE");_encode_branch(lines,rule.otherwise,int(rule.get("otherwise_repeat",1)),"      ")
		if not conditions.is_empty():lines.append("   END")
		lines.append("END")
	return "\n".join(lines)
static func _encode_branch(lines:PackedStringArray,actions:Array,count:int,indent:String):
	if count>1:lines.append(indent+"REPEAT %d"%count);indent+="   "
	for action in actions:
		var command:="%s.%s %s %s"%[action.target,_field_name(action.field),action.op,_value(action.value)]
		if action.op=="HEAL":command="%s.HEAL(%d)"%[action.target,int(action.value)]
		if action.field=="asleep" and action.op=="=":command="%s.%s()"%[action.target,"SLEEP" if action.value else "WAKE"]
		if action.op=="WAIT":command="WAIT %d SECONDS"%int(action.value)
		lines.append(indent+command)
	if count>1:lines.append(indent.trim_suffix("   ")+"END")
static func _field_name(field:String)->String:
	if field=="speed":return "MOVE_SPEED"
	for key in NUM:
		if NUM[key]==field:return key
	for key in BOOL:
		if BOOL[key]==field:return key
	return ""
static func _value(v:Variant)->String:
	if typeof(v)==TYPE_BOOL:return "ON" if v else "OFF"
	return str(v)
