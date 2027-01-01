extends RefCounted
## Transferable self-return. Historical position comes from the same
## immutable checkpoint as the wand's TIME_ECHO; never a second timeline.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const Spatial=preload("res://alpha2d/scripts/meadows/meadow_wand_spatial.gd")
const ABILITY:="TIME_JUMP"
const LOOKBACK:=3.0
const RECOVERY:=5.0
var world:Node
var modules:Node
var states:Dictionary={}
signal jumped(identity:String,from:Vector3,to:Vector3)

func setup(owner:Node,runtime:Node)->void:
	world=owner
	modules=runtime

func remaining(body:Body)->float:
	if not is_instance_valid(body):return 0.
	var row:Dictionary=states.get(body.entity_id,{})
	return float(row.remaining) if not row.is_empty() and row.body.get_ref()==body else 0.

func request(body:Body)->bool:
	if not modules.active(body,ABILITY) or not Travel.available(world,body,true) or not body._can_act() or body.is_squeezed() or remaining(body)>0.:return false
	if not world.pause_world.mode.is_empty() or not world._profile_quiet() or world.world_clock.superposition_active():return false
	var origin:=Spatial._point(body)
	var destination:=Spatial.echo_landing(world,body,LOOKBACK)
	if not destination.is_finite():return false
	# All gates, floor, walls and occupancy were validated against the
	# CURRENT body and world. Only position/velocity is changed.
	if not Travel._place(world,body,Vector2(destination.x,destination.y),destination.z,body.location_id):return false
	body._stop_active_motion()
	if body==world.actor:
		world.click_walk.cancel()
		world.swim_control.clear()
		world._landing_jump_until=-1
	states[body.entity_id]={"body":weakref(body),"remaining":RECOVERY}
	jumped.emit(body.entity_id,origin,destination)
	return true

func tick(dt:float)->void:
	if states.is_empty() or not world.pause_world.mode.is_empty():return
	for id:String in states.keys():
		var row:Dictionary=states[id]
		var body:Body=row.body.get_ref()
		if not is_instance_valid(body) or world.entities.get_entity(id)!=body:
			states.erase(id)
			continue
		if body.stowed or body.magic_stasis_remaining>0. or body.has_meta(&"temporal_discrete"):continue
		var clock:float=world.world_clock.luna_delta(dt) if body==world.actor else world.world_clock.sim_delta(dt)
		row.remaining=maxf(0.,float(row.remaining)-clock*body.local_time_scale())
		if row.remaining<=.000001:states.erase(id)

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id:String in states:
		var row:Dictionary=states[id]
		var body:Body=row.body.get_ref()
		if is_instance_valid(body) and world.entities.get_entity(id)==body:result[id]=row.remaining
	return result

static func valid_state(raw:Variant,ids:Dictionary)->bool:
	if not raw is Dictionary or raw.size()>ids.size():return false
	for id in raw:
		if not id is String or not ids.has(id):return false
		var value:Variant=raw[id]
		if not (value is int or value is float) or not is_finite(float(value)) or float(value)<=0. or float(value)>RECOVERY:return false
		var row:Dictionary=ids[id]
		if row.get("category") in ["item","food","drink","potion","tool","prop","fridge","monolith","tree"]:return false
	return true

func restore(raw:Dictionary)->void:
	states.clear()
	for id:String in raw:
		var body:Body=world.entities.get_entity(id)
		states[id]={"body":weakref(body),"remaining":float(raw[id])}
