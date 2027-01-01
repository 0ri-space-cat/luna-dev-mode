extends RefCounted
## Finite, typed subset of the F6 V2 notebook language. No host code execution.
const EVENTS=["JUMP","LAND","HURT","HEAL","SLEEP","WAKE","DROP","PICKUP","THROW"]
const CARRIER_EVENTS=["DROP","LAND","PICKUP","THROW"]
const NUM={"SIZE":"size","SCALE":"size","BODY_SIZE":"size","SPEED":"speed","MOVE_SPEED":"speed","GRAVITY_SCALE":"gravity_scale","MASS":"mass","HEALTH":"health"}
const BOOL={"ASLEEP":"asleep","IS_ASLEEP":"asleep","AI_ENABLED":"ai_enabled","PICKABLE":"pickable","RIDEABLE":"rideable","IS_ALIVE":"alive"}
const RESERVED=["LUNA","NAME","ON","NOTEBOOK","BIND","WHEN","EVERY","IF","END","TRUE","FALSE","GROUP","SCREEN","WORLD","SELF","SPAWN"]
static func parse(source:String, available:Dictionary)->Dictionary:
	if source.length()>18000:return _err(0,"Слишком длинная программа")
	var name_re:=RegEx.create_from_string('^NAME "([^"\\n]{0,48})"$')
	var bind_re:=RegEx.create_from_string('^BIND ([A-Z][A-Z0-9_]{0,31}) = "([A-Z0-9_]+)"$')
	var event_re:=RegEx.create_from_string('^WHEN ([A-Z][A-Z0-9_]*)\\.([A-Z]+)$')
	var timer_re:=RegEx.create_from_string('^EVERY ([0-9]+(?:\\.[0-9]+)?) (SECONDS|MINUTES)$')
	var test_re:=RegEx.create_from_string('^IF (.+)\\.([A-Z_]+) (<=|>=|!=|=|<|>) (.+)$')
	var set_re:=RegEx.create_from_string('^(.+)\\.([A-Z_]+) (=|\\+|\\-|\\*|/|\\+=|-=|\\*=|/=) (.+)$')
	var verb_re:=RegEx.create_from_string('^(.+)\\.(HEAL|SLEEP|WAKE)\\(([^)]*)\\)$')
	var binds:Dictionary={};var rules:Array=[];var title:="";var carrier:="NOTEBOOK";var title_seen:=false;var on:=false;var rule:Dictionary={};var cond:Dictionary={};var in_if:=false;var seen_if:=false;var closed_if:=false
	var lines:=source.split("\n")
	for i in lines.size():
		var s:=lines[i].strip_edges();if s.is_empty():continue
		var m:RegExMatch
		if not title_seen:
			m=name_re.search(s);if m==null:return _err(i,"Ожидается NAME")
			title=m.get_string(1);title_seen=true;continue
		if not on:
			if s.begins_with("ON "):
				carrier=s.trim_prefix("ON ")
				if carrier!="NOTEBOOK" and (not binds.has(carrier) or not carrier_value(available.get(binds[carrier]))):return _err(i,"Недоступный предмет-носитель")
				on=true;continue
			m=bind_re.search(s);if m==null:return _err(i,"Ожидается привязка или ON NOTEBOOK")
			var alias:=m.get_string(1);var id:=m.get_string(2)
			if alias in RESERVED or binds.has(alias) or not available.has(id) or binds.values().has(id):return _err(i,"Недопустимая или повторная привязка")
			binds[alias]=id;continue
		if rule.is_empty():
			if rules.size()>=5:return _err(i,"Не более пяти правил")
			m=event_re.search(s)
			if m!=null:
				var who:=m.get_string(1);var event:=m.get_string(2)
				var item:bool=who!="LUNA" and binds.has(who) and carrier_value(available.get(binds[who]))
				if event not in EVENTS or (who!="LUNA" and not binds.has(who)) or (item and (who!=carrier or event not in CARRIER_EVENTS)) or (not item and event in ["DROP","PICKUP","THROW"]) or (who=="LUNA" and event not in ["JUMP","LAND"]) or (who!="LUNA" and event=="JUMP"):return _err(i,"Недоступное событие")
				rule={"source":who,"event":event,"actions":[],"period":0.};continue
			m=timer_re.search(s)
			if m!=null:
				var period:=float(m.get_string(1))
				if not is_finite(period) or period<1. or period>1440. or not is_equal_approx(period,roundf(period)):return _err(i,"Интервал вне диапазона")
				rule={"source":"","event":"TIMER","actions":[],"period":period,"unit":m.get_string(2)};continue # F6: 1 sim second = 1 game minute
			return _err(i,"Ожидается WHEN или EVERY")
		if s=="END":
			if in_if:in_if=false;closed_if=true;continue
			if rule.actions.is_empty():return _err(i,"Пустое правило")
			rules.append(rule);rule={};cond={};seen_if=false;closed_if=false;continue
		m=test_re.search(s)
		if m!=null:
			if in_if or seen_if or not rule.actions.is_empty() or selector(m.get_string(1),binds).is_empty():return _err(i,"Недопустимое условие")
			var typed:=_typed(m.get_string(2),m.get_string(4))
			if not typed.ok or (typeof(typed.value)==TYPE_BOOL and m.get_string(3) not in ["=","!="]):return _err(i,"Недопустимое сравнение")
			cond={"target":m.get_string(1),"field":typed.field,"op":m.get_string(3),"value":typed.value};in_if=true;seen_if=true;continue
		if closed_if:return _err(i,"Действия после IF должны быть внутри него")
		if rule.actions.size()>=12:return _err(i,"Слишком много действий")
		m=set_re.search(s)
		var action:Dictionary={}
		if m!=null:
			var typed:=_typed(m.get_string(2),m.get_string(4));var op:=m.get_string(3).left(1)
			if not typed.ok or typed.field=="health" or (typeof(typed.value)==TYPE_BOOL and op!="=") or (op=="/" and is_zero_approx(float(typed.value))):return _err(i,"Недопустимое действие")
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
		var targets:=selector(action.target,binds)
		if targets.get("aliases",[]).any(func(a):return carrier_value(available.get(binds[a]))):return _err(i,"Предмет не является получателем действия")
		if targets.is_empty() or (not cond.is_empty() and selector(cond.target,binds)!=targets) or (not rule.actions.is_empty() and selector(rule.actions[0].target,binds)!=targets):return _err(i,"Действие требует одну цель правила")
		if rule.source in targets.aliases and ((rule.event=="HEAL" and action.op=="HEAL") or (rule.event in ["SLEEP","WAKE"] and action.field=="asleep")):return _err(i,"Циклическая реакция")
		action["condition"]=cond.duplicate();rule.actions.append(action)
	if not on or not rule.is_empty() or rules.is_empty():return _err(lines.size()-1,"Незавершённая программа")
	return {"ok":true,"name":title if not title.is_empty() else "Новый скрипт","bindings":binds,"carrier":carrier,"rules":rules,"source":source.strip_edges()}
static func carrier_value(v:Variant)->bool:
	return (typeof(v)==TYPE_STRING and v=="carrier") or (v is RigidBody3D and v.has_meta("pocket_id"))
static func _typed(field:String,raw:String)->Dictionary:
	if NUM.has(field) and raw.is_valid_float() and is_finite(float(raw)):return {"ok":true,"field":NUM[field],"value":float(raw)}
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
	var lines:PackedStringArray=['NAME "'+str(doc.name)+'"']
	for alias in doc.bindings:lines.append('BIND %s = "%s"'%[alias,doc.bindings[alias]])
	lines.append("ON "+str(doc.get("carrier","NOTEBOOK")))
	for rule in doc.rules:
		lines.append("")
		lines.append("EVERY %d %s"%[int(rule.period),rule.get("unit","SECONDS")] if rule.event=="TIMER" else "WHEN %s.%s"%[rule.source,rule.event])
		var active:Dictionary={}
		for action in rule.actions:
			var cond:Dictionary=action.condition
			if cond!=active:
				if not active.is_empty():lines.append("   END")
				active=cond
				if not cond.is_empty():lines.append("   IF %s.%s %s %s"%[cond.target,_field_name(cond.field),cond.op,_value(cond.value)])
			var command:="%s.%s %s %s"%[action.target,_field_name(action.field),action.op,_value(action.value)]
			if action.op=="HEAL":command="%s.HEAL(%d)"%[action.target,int(action.value)]
			lines.append(("   " if active.is_empty() else "      ")+command)
		if not active.is_empty():lines.append("   END")
		lines.append("END")
	return "\n".join(lines)
static func _field_name(field:String)->String:
	for key in NUM:
		if NUM[key]==field:return key
	for key in BOOL:
		if BOOL[key]==field:return key
	return ""
static func _value(v:Variant)->String:
	if typeof(v)==TYPE_BOOL:return "ON" if v else "OFF"
	return str(v)
