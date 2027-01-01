extends RefCounted
## Finite, typed subset of the F6 V2 notebook language. No host code execution.
const EVENTS=["JUMP","LAND","HURT","HEAL","SLEEP","WAKE"]
const NUM={"SIZE":"size","SCALE":"size","BODY_SIZE":"size","SPEED":"speed","MOVE_SPEED":"speed","GRAVITY_SCALE":"gravity_scale","MASS":"mass","HEALTH":"health"}
const BOOL={"ASLEEP":"asleep","IS_ASLEEP":"asleep","AI_ENABLED":"ai_enabled","PICKABLE":"pickable","RIDEABLE":"rideable","IS_ALIVE":"alive"}
const RESERVED=["LUNA","NAME","ON","NOTEBOOK","BIND","WHEN","EVERY","IF","END","TRUE","FALSE","GROUP","SCREEN","WORLD","SELF","SPAWN"]
static func parse(source:String, available:Dictionary)->Dictionary:
	if source.length()>18000:return _err(0,"Слишком длинная программа")
	var name_re:=RegEx.create_from_string('^NAME "([^"\\n]{1,48})"$')
	var bind_re:=RegEx.create_from_string('^BIND ([A-Z][A-Z0-9_]{0,31}) = "([A-Z0-9_]+)"$')
	var event_re:=RegEx.create_from_string('^WHEN ([A-Z][A-Z0-9_]*)\\.([A-Z]+)$')
	var timer_re:=RegEx.create_from_string('^EVERY ([0-9]+(?:\\.[0-9]+)?) (SECONDS|MINUTES)$')
	var test_re:=RegEx.create_from_string('^IF ([A-Z][A-Z0-9_]*)\\.([A-Z_]+) (<=|>=|!=|=|<|>) (.+)$')
	var set_re:=RegEx.create_from_string('^([A-Z][A-Z0-9_]*)\\.([A-Z_]+) (=|\\+|\\-|\\*|/|\\+=|-=|\\*=|/=) (.+)$')
	var verb_re:=RegEx.create_from_string('^([A-Z][A-Z0-9_]*)\\.(HEAL|SLEEP|WAKE)\\(([^)]*)\\)$')
	var binds:Dictionary={};var rules:Array=[];var title:="";var on:=false;var rule:Dictionary={};var cond:Dictionary={};var in_if:=false
	var lines:=source.split("\n")
	for i in lines.size():
		var s:=lines[i].strip_edges();if s.is_empty():continue
		var m:RegExMatch
		if title.is_empty():
			m=name_re.search(s);if m==null:return _err(i,"Ожидается NAME")
			title=m.get_string(1);continue
		if not on:
			if s=="ON NOTEBOOK":on=true;continue
			m=bind_re.search(s);if m==null:return _err(i,"Ожидается привязка или ON NOTEBOOK")
			var alias:=m.get_string(1);var id:=m.get_string(2)
			if alias in RESERVED or binds.has(alias) or not available.has(id) or binds.values().has(id):return _err(i,"Недопустимая или повторная привязка")
			binds[alias]=id;continue
		if rule.is_empty():
			if rules.size()>=5:return _err(i,"Не более пяти правил")
			m=event_re.search(s)
			if m!=null:
				var who:=m.get_string(1);var event:=m.get_string(2)
				if event not in EVENTS or (who!="LUNA" and not binds.has(who)) or (who=="LUNA" and event not in ["JUMP","LAND"]) or (who!="LUNA" and event=="JUMP"):return _err(i,"Недоступное событие")
				rule={"source":who,"event":event,"actions":[],"period":0.};continue
			m=timer_re.search(s)
			if m!=null:
				var period:=float(m.get_string(1))
				if not is_finite(period) or period<1. or period>1440. or not is_equal_approx(period,roundf(period)):return _err(i,"Интервал вне диапазона")
				rule={"source":"","event":"TIMER","actions":[],"period":period};continue # F6: 1 sim second = 1 game minute
			return _err(i,"Ожидается WHEN или EVERY")
		if s=="END":
			if in_if:in_if=false;cond={};continue
			if rule.actions.is_empty():return _err(i,"Пустое правило")
			rules.append(rule);rule={};continue
		m=test_re.search(s)
		if m!=null:
			if in_if or not binds.has(m.get_string(1)):return _err(i,"Недопустимое условие")
			var typed:=_typed(m.get_string(2),m.get_string(4))
			if not typed.ok or (typeof(typed.value)==TYPE_BOOL and m.get_string(3) not in ["=","!="]):return _err(i,"Недопустимое сравнение")
			cond={"target":m.get_string(1),"field":typed.field,"op":m.get_string(3),"value":typed.value};in_if=true;continue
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
		if not binds.has(action.target) or (not cond.is_empty() and cond.target!=action.target) or (not rule.actions.is_empty() and rule.actions[0].target!=action.target):return _err(i,"Действие требует именованную цель")
		if rule.source==action.target and ((rule.event=="HEAL" and action.op=="HEAL") or (rule.event in ["SLEEP","WAKE"] and action.field=="asleep")):return _err(i,"Циклическая реакция")
		action["condition"]=cond.duplicate();rule.actions.append(action)
	if not on or not rule.is_empty() or rules.is_empty():return _err(lines.size()-1,"Незавершённая программа")
	return {"ok":true,"name":title,"bindings":binds,"rules":rules,"source":source.strip_edges()}
static func _typed(field:String,raw:String)->Dictionary:
	if NUM.has(field) and raw.is_valid_float() and is_finite(float(raw)):return {"ok":true,"field":NUM[field],"value":float(raw)}
	if BOOL.has(field) and raw in ["ON","TRUE","1","OFF","FALSE","0"]:return {"ok":true,"field":BOOL[field],"value":raw in ["ON","TRUE","1"]}
	return {"ok":false}
static func _err(line:int,msg:String)->Dictionary:return {"ok":false,"reason":"Строка %d: %s"%[line+1,msg]}
