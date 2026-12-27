extends RefCounted
## Single-line entry into the notebook's parameter bank. System verbs are
## deliberately separate from the enumerable fields exposed by the editor.
const Travel = preload("res://scripts/meadows/meadow_travel.gd")
const Clock = preload("res://scripts/runtime2d/world_clock_2d.gd")
const Dial = preload("res://scripts/meadows/meadow_arcade_dial.gd")
const Scope = preload("res://scripts/meadows/yuki_target_scope.gd")
const PHASES := {"MORNING":360,"DAY":720,"EVENING":1080,"NIGHT":0}
const ALIASES := {"TIME":"WORLD_TIME","TIMESPEED":"TIME_SPEED","WAND_MODE":"WAND_LEVEL"}
const TYPES := {"ENTITY.FOX":"fox","ENTITY.TURTLE":"turtle"}
# Explicit global allowlist; the entire script/editor registry is not exposed.
const FIELDS := {"SIZE":"size","MOVE_SPEED":"speed","MASS":"mass","GRAVITY_SCALE":"gravity_scale","BOUNCINESS":"bounciness","LUNA_RELATION":"luna_relation"}
const ENUM_FIELDS := ["LUNA_RELATION"]
const SYSTEM := {"WORLD_TIME":"clock","TIME_SPEED":"pace","WAND_LEVEL":"wand","DISPLAY_MODE":"display"}
var _spawn := RegEx.create_from_string("^SPAWN (FOX|TURTLE|CAT)(?: ([0-9]{1,2})|\\(([0-9]{1,2})\\))?$")
var _number := RegEx.create_from_string("^[0-9]+(?:\\.[0-9]{1,4})?$")
var defaults := {}

func parse(line:String, bank) -> Dictionary:
	if line.length()>128 or "\n" in line or "\r" in line:return {}
	var tokens:=line.to_upper().replace("\t"," ").split(" ",false)
	if tokens.size()==2 and tokens[0]=="GAMEMODE" and tokens[1] in ["CREATIVE","SPECTATOR","ADVENTURE","SURVIVAL","HARDCORE"]:
		return {"kind":"gamemode","value":tokens[1]}
	if tokens.size()==2 and tokens[0] in ["TELEPORT","TP"]:
		return {"kind":"ADDRESS","destination":tokens[1]}
	if tokens.size()==3 and tokens[0] in ["TELEPORT","TP"]:
		return {"kind":"TELEPORT","source":tokens[1],"destination":tokens[2]}
	var anchor:=""
	if tokens.size() in [4,5] and tokens[0]=="SPAWN" and tokens[-2]=="AT":
		anchor=tokens[-1]
		tokens.resize(tokens.size()-2)
	var spawn:=_spawn.search(" ".join(tokens))
	if spawn:
		var raw:=spawn.get_string(2)+spawn.get_string(3)
		var count:=1 if raw.is_empty() else int(raw)
		if count<1 or count>20:return {}
		return {"kind":"SPAWN","species":spawn.get_string(1),"count":count,"anchor":anchor}
	if tokens.size()==3 and tokens[0]=="GET":
		var key:String=bank.field_name(tokens[1])
		if not TYPES.has(tokens[2]) or not FIELDS.has(key):return {}
		return {"kind":"GET","field":key,"species":TYPES[tokens[2]]}
	if tokens.size()==4 and tokens[0]=="SET":
		if tokens[1]=="ACCESS_LEVEL" and tokens[2]=="WAND":
			return {"kind":"wand","value":tokens[3]}
		var field:String=bank.field_name(tokens[1])
		if not TYPES.has(tokens[2]) or not FIELDS.has(field):return {}
		if ENUM_FIELDS.has(field):
			if bank.operand(FIELDS[field],tokens[3],"=")==null:return {}
			return {"kind":"SET","field":field,"species":TYPES[tokens[2]],"value":tokens[3],"literal":tokens[3]}
		if not _number.search(tokens[3]):return {}
		var value:=float(tokens[3])
		if not is_finite(value) or value>Dial.RESPONSE_END:return {}
		return {"kind":"SET","field":field,"species":TYPES[tokens[2]],"value":value,"literal":tokens[3]}
	if tokens.size()==3 and tokens[0]=="SET":tokens.remove_at(0)
	elif tokens.size()!=2 or tokens[0] not in ["TIME","WORLD_TIME","TIMESPEED"]:return {}
	var field:String=ALIASES.get(tokens[0],tokens[0])
	if not SYSTEM.has(field):return {}
	var value:Variant=tokens[1]
	match SYSTEM[field]:
		"clock":
			var minute:int=PHASES.get(value,Clock.exact_time(value))
			if minute<0:return {}
			value="%02d:%02d"%[minute/60,minute%60]
		"pace":
			if Clock.SCALES.has(value):value=Clock.SCALES[value]
			elif _number.search(value):value=float(value)
			else:return {}
			if value<=0.0 or value>Clock.MAX_PACE_SCALE:return {}
		"display":
			if value not in ["WINDOWED","FULLSCREEN"]:return {}
	return {"kind":SYSTEM[field],"value":value}

func execute(line:String, console:Control) -> String:
	if not is_instance_valid(console) or not console._eligible():return ""
	var view:Node=console.world
	var bank=console.notebook._language
	if bank.terminal!=self:return ""
	var op:=parse(line,bank)
	if op.is_empty():return ""
	return _execute_op(view,bank,op)

## An ancient console is not a notebook and grants no per-body editing.
## Both surfaces share the actual world operations, not each other's access.
func execute_ancient(line:String, console:Control) -> String:
	if not is_instance_valid(console) or not console.eligible():return ""
	var view:Node=console.world
	if view.ancient_console!=console:return ""
	var bank=view.terminal_bank
	if bank.terminal!=self:return ""
	if line.length()>128 or "\n" in line or "\r" in line:return ""
	var tokens:=line.to_upper().replace("\t"," ").split(" ",false)
	if tokens.size()==2:
		if tokens[0]=="TIME_OF_DAY":tokens[0]="TIME"
	var op:=parse(" ".join(tokens),bank)
	if op.is_empty() or op.kind not in ["clock","pace","display","ADDRESS","SPAWN","gamemode"]:return ""
	if op.kind=="SPAWN" and not op.anchor.is_empty():return ""
	return _execute_op(view,bank,op)

func _execute_op(view:Node,bank,op:Dictionary)->String:
	match op.kind:
		"gamemode":
			if view.game_mode.set_mode(op.value):return "GAMEMODE = "+view.game_mode.mode
		"clock":
			if view._apply_field("CLOCK","TIME",op.value):return "WORLD_TIME = "+op.value
		"pace":
			if not view.world_clock.superposition_active() and view.world_clock.set_pace_scale(op.value):
				return "TIME_SPEED = "+String.num(view.world_clock.scale(),4)
		"wand":
			if view.access.set_wand_mode(op.value):
				if is_instance_valid(view.meta_host):view.meta_host.refresh_cursor_limit()
				return "WAND_LEVEL = "+view.access.wand_mode
		"display":
			if is_instance_valid(view.meta_host) and view.meta_host.set_display_mode(op.value):
				return "DISPLAY_MODE = "+view.meta_host.display_mode
		"ADDRESS":
			if Travel.move_to_address(view,view.actor,op.destination):return "TELEPORT"
		"TELEPORT":
			var source:=Travel.resolve(view,op.source,true)
			if view.route.locations.has(op.destination):
				if Travel.move_to_address(view,source,op.destination):return "TELEPORT"
			else:
				var target:=Travel.resolve(view,op.destination,true)
				if Travel.move_near(view,source,target):return "TELEPORT"
		"SPAWN":
			var anchor:=Travel.resolve(view,op.anchor) if not op.anchor.is_empty() else view.actor as Travel.Body
			if not is_instance_valid(anchor):return ""
			var count:int=view.utility_artifacts.summons.spawn_plain(op.species.to_lower(),op.count,defaults,anchor)
			if count>0:return "SPAWN %s × %d"%[op.species,count]
		"GET":
			var key:String=FIELDS[op.field]
			var rule:=Dial.rule(view.parameters.get_spec(op.species,key))
			if ENUM_FIELDS.has(op.field):
				var labels:Array[String]=[]
				for id in Scope.candidates(view,op.species):
					var body=view.entities.get_entity(id)
					if not bank.supports(view,body,key):return ""
					var label:String=body.get_parameter(key)
					if label not in labels:labels.append(label)
				labels.sort()
				return op.field+" = "+" / ".join(labels) if not labels.is_empty() else ""
			if rule.is_empty():return ""
			var readings:PackedFloat64Array=[]
			for id in Scope.candidates(view,op.species):
				var body=view.entities.get_entity(id)
				if not bank.supports(view,body,key):return ""
				var actual:float=body.get_parameter(key)
				var saved:Dictionary=body.get_meta(&"meadow_arcade_dials",{}).get(key,{})
				readings.append(Dial.numeric(saved.dial) if is_equal_approx(saved.get("actual",-1.0),actual) else Dial.reading(actual,rule))
			if not readings.is_empty():
				readings.sort()
				var label:=String.num(readings[0],4)
				if not is_equal_approx(readings[0],readings[-1]):label+=" … "+String.num(readings[-1],4)
				return op.field+" = "+label
		"SET":
			if _set_species(view,bank,op):return "%s = %s"%[op.field,op.literal]
	return ""

func _set_species(view:Node,bank,op:Dictionary)->bool:
	var key:String=FIELDS[op.field]
	var spec:Dictionary=view.parameters.get_spec(op.species,key)
	var rule:=Dial.rule(spec)
	var enum_field:bool=ENUM_FIELDS.has(op.field)
	if enum_field:
		if not view.parameters.normalize(op.species,key,op.value).get("ok",false):return false
	elif rule.is_empty() or op.value<rule.lo:return false
	var pending:=[]
	for id in Scope.candidates(view,op.species):
		var body=view.entities.get_entity(id)
		if not bank.supports(view,body,key) or body.is_attached() or body.has_passenger() or body.has_meta(&"temporal_discrete"):return false
		var value:Variant=op.value if enum_field else (view._resolve_wand_size(body,op.value,rule,spec) if key=="size" else Dial.response(op.value,rule))
		if not view.parameters.normalize(op.species,key,value).get("ok",false):return false
		pending.append({"body":body,"before":body.get_parameter(key),"value":value})
	if pending.is_empty():return false
	# A prior growth can take the room another member would need. Recheck
	# in commit order and restore exact sizes before publishing any springs.
	var done:=[]
	for change in pending:
		if not bank.apply(view,change.body,key,change.value,false):
			done.reverse()
			for prior in done:
				if key=="size":prior.body.apply_precise_size(prior.before)
				else:prior.body.set_parameter(key,prior.before)
			return false
		done.append(change)
	for change in done:
		var body:Node=change.body
		if enum_field:continue
		var actual:float=body.get_parameter(key)
		var dials:Dictionary=body.get_meta(&"meadow_arcade_dials",{})
		dials[key]={"dial":op.literal,"actual":actual}
		body.set_meta(&"meadow_arcade_dials",dials)
		if key=="size":view._retarget_wand_size(body,actual,change.before)
	if not defaults.has(op.species):defaults[op.species]={}
	defaults[op.species][key]=op.value
	return true

func valid_defaults(view:Node,data:Variant)->bool:
	if not data is Dictionary:return false
	for species in data:
		if species not in TYPES.values() or not data[species] is Dictionary:return false
		for key in data[species]:
			if key not in FIELDS.values():return false
			var value:Variant=data[species][key]
			if ENUM_FIELDS.has(FIELDS.find_key(key)):
				if not value is String or not view.parameters.normalize(species,key,value).get("ok",false):return false
			else:
				var rule:=Dial.rule(view.parameters.get_spec(species,key))
				if rule.is_empty() or typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)):return false
				if value<rule.lo or value>Dial.RESPONSE_END:return false
	return true
