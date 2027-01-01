extends RefCounted
## Existing canonical self-healing property. A phase belongs to the living
## bearer, not the bank token. The same personal/world clock drives potions,
## permanent modules and temporary stamps; no wall-clock healing.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const ABILITY:="REGENERATION"
const INTERVAL:=2.0
const PHASE:=&"meadow_regeneration_phase"
var world:Node
var modules:Node

func setup(owner:Node,runtime:Node)->void:
	world=owner
	modules=runtime

func _eligible(body:Body)->bool:
	return is_instance_valid(body) and modules.compatible(body,ABILITY,true,true) and body.uses_module(ABILITY) \
		and int(body.get_parameter("health"))>0 and int(body.get_parameter("health"))<int(body.get_parameter("max_health"))

func discard_phase(body:Body)->void:
	if is_instance_valid(body) and body.has_meta(PHASE):body.remove_meta(PHASE)

func tick_body(body:Body,elapsed:float)->void:
	# Fast ordinary path: most of the world has neither the property nor a
	# pending phase. Do not copy component dictionaries just to reject them.
	if not body.has_meta(PHASE) and body.temporary_ability!=ABILITY \
		and not body.record.has_enabled_ability_instance(ABILITY) and not body.record.lists_ability(ABILITY):return
	if not _eligible(body):
		discard_phase(body)
		return
	if elapsed<=0.0 or body.stowed:return
	var progress:=float(body.get_meta(PHASE,0.0))+elapsed
	var missing:=int(body.get_parameter("max_health"))-int(body.get_parameter("health"))
	var ticks:=mini(missing,floori((progress+0.000001)/INTERVAL))
	if ticks>0:
		body.heal_body(ticks)
		progress=maxf(0.0,progress-float(ticks)*INTERVAL)
	# No pre-charged next point while at full health; no resurrecting.
	if ticks>=missing or progress<=0.0:
		discard_phase(body)
	else:body.set_meta(PHASE,progress)

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if is_instance_valid(body) and body.has_meta(PHASE) and _eligible(body):
			result[id]=float(body.get_meta(PHASE))
	return result

# Preflight the same invariant against the ordinary profile's entity rows.
# Rejected data cannot replace a live world before this module notices it.
static func valid_state(raw:Variant,rows:Dictionary,marks:Dictionary,registry:RefCounted)->bool:
	if not raw is Dictionary or raw.size()>rows.size():return false
	for id in raw:
		var phase:Variant=raw[id]
		if not id is String or not rows.has(id) or not (phase is int or phase is float) or not is_finite(float(phase)) or float(phase)<=0.0 or float(phase)>=INTERVAL:return false
		var row:Dictionary=rows[id]
		var life:Variant=row.get("life")
		if not life is Dictionary or life.get("alive")!=true or row.get("category") in ["item","food","drink","potion","tool","prop","fridge","monolith","tree"]:return false
		var fallback:Variant=registry.get_spec(row.category,"health").get("default",0)
		var hp:Variant=life.get("health",fallback)
		var maximum:Variant=life.get("max_health",fallback)
		if not (hp is int or hp is float) or not (maximum is int or maximum is float) or not is_finite(float(hp)) or not is_finite(float(maximum)) or float(hp)<=0.0 or float(hp)>=float(maximum):return false
		var mark:Variant=marks.get(id,{})
		if mark is Dictionary and mark.get("ability")==ABILITY:continue
		if row.get("category") in ["player","luna"]:return false
		var set:Variant=row.get("components",{}).get("ABILITY_SET",{})
		if not set is Dictionary:return false
		var ids:Variant=set.get("ids",[])
		var instances:Variant=set.get("instances",{})
		if ids is Array and ids.has(ABILITY):continue
		if not instances is Dictionary or not instances.values().any(func(module):return module is Dictionary and module.get("enabled")==true and module.get("ability_id")==ABILITY):return false
	return true

func restore(raw:Variant)->bool:
	if not raw is Dictionary or raw.size()>world._entity_limit():return false
	# Called after the real temporary stamp leases and components are restored.
	for id in raw:
		var phase:Variant=raw[id]
		if not id is String or not (phase is int or phase is float) or not is_finite(float(phase)) or float(phase)<=0.0 or float(phase)>=INTERVAL:return false
		if not _eligible(world.entities.get_entity(id)):return false
	for id in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if is_instance_valid(body) and body.has_meta(PHASE):body.remove_meta(PHASE)
	for id in raw:
		world.entities.get_entity(id).set_meta(PHASE,float(raw[id]))
	return true
