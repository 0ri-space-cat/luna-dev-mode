extends RefCounted
## One reusable danger-driven physical form; not a potion, species swap or
## record SIZE rewrite. All actual resizing uses the existing collision law.
signal transformed(identity:String,factor:float)
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const ABILITY:="TURNING_RED"
const DURATION:=8.0
const RECOVERY:=14.0
const MIN_GROWTH:=1.12
var world:Node
var modules:Node
var _retry:Dictionary={}

func setup(owner:Node,runtime:Node)->void:
	world=owner
	modules=runtime

func on_threat(source:Body,target:Body)->bool:
	if not is_instance_valid(source) or not is_instance_valid(target) or source==target:return false
	if world.entities.get_entity(source.entity_id)!=source or world.entities.get_entity(target.entity_id)!=target:return false
	if not modules.living(source) or not modules.active(target,ABILITY) or not modules._eligible(target) or source.stowed:return false
	if source.get_world_location_id()!=target.get_world_location_id() or source.world_motion_scale<=0.0 or target.world_motion_scale<=0.0 or not world.pause_world.mode.is_empty():return false
	if target.turning_red_recovery>0.0:return false
	target.turning_red_remaining=DURATION
	target.turning_red_recovery=RECOVERY
	_try_grow(target)
	_retry[target.entity_id]=.15
	return true

func _try_grow(body:Body)->void:
	if body.turning_red_factor>=Body.REACTION_MAX_FACTOR or not modules._eligible(body) or not body.motion.grounded:return
	var baseline:float=body.get_parameter("size")
	if baseline>=Body.REACTION_MAX_SIZE:return
	# Largest safe growth at this exact point, limited by existing bodies,
	# the actual walls and the stable recovery anchor. No teleportation.
	var old:=body.turning_red_factor
	var hi:=minf(Body.REACTION_MAX_FACTOR,Body.REACTION_MAX_SIZE/maxf(.1,baseline))
	if hi<=old+.01:return
	var lo:=old
	if _fits(body,hi,baseline):lo=hi
	else:
		for i in 10:
			var probe:=(lo+hi)*.5
			if _fits(body,probe,baseline):lo=probe
			else:hi=probe
	if lo<MIN_GROWTH or lo-old<.04:return
	var target_size:float=body.body_size
	body.turning_red_factor=lo
	target_size=body._active_body_size(baseline)
	if not body._try_resize(target_size,false):
		body.turning_red_factor=old
		return
	transformed.emit(body.entity_id,lo)

func _fits(body:Body,factor:float,baseline:float)->bool:
	var original:=body.turning_red_factor
	body.turning_red_factor=factor
	var size:=body._active_body_size(baseline)
	body.turning_red_factor=original
	return is_equal_approx(size,body.body_size) or body._can_resize(size)

func end_form(body:Body)->void:
	body.turning_red_remaining=0.0
	_retry.erase(body.entity_id)
	if body.turning_red_factor<=1.0:return
	body.turning_red_factor=1.0
	body._apply_body_size(body._active_body_size(float(body.get_parameter("size"))))
	transformed.emit(body.entity_id,1.0)

func reconcile()->void:
	for id in _retry.keys():
		if not is_instance_valid(world.entities.get_entity(id)):_retry.erase(id)
	for candidate:Node in world.entities.live_entities_in_order():
		var body:=candidate as Body
		if not is_instance_valid(body):continue
		# With no changed form or remaining lease there is nothing to
		# reconcile. An effect applied this tick is still seen immediately.
		if body.turning_red_remaining<=0.0 and body.turning_red_factor<=1.0:continue
		if body.turning_red_remaining<=0.0 or not modules.active(body,ABILITY):end_form(body)

func tick(dt:float)->void:
	if not world.pause_world.mode.is_empty():return
	reconcile()
	for candidate:Node in world.entities.live_entities_in_order():
		var body:=candidate as Body
		if not is_instance_valid(body) or body.stowed or (body.turning_red_remaining<=0.0 and body.turning_red_recovery<=0.0):continue
		var id:String=body.entity_id
		var elapsed:=dt*body.motion_time_scale()
		if elapsed<=0.0:continue
		body.turning_red_recovery=maxf(0.0,body.turning_red_recovery-elapsed)
		if body.turning_red_remaining<=0.0:continue
		body.turning_red_remaining=maxf(0.0,body.turning_red_remaining-elapsed)
		if body.turning_red_remaining<=0.0:end_form(body)
		elif body.turning_red_factor<Body.REACTION_MAX_FACTOR:
			_retry[id]=maxf(0.0,float(_retry.get(id,0.0))-elapsed)
			if _retry[id]<=0.0:
				_try_grow(body)
				_retry[id]=.15

static func save_body(body:Body)->Dictionary:
	return {"remaining":body.turning_red_remaining,"recovery":body.turning_red_recovery,"factor":body.turning_red_factor}

static func load_body(body:Body,row:Variant)->bool:
	if not row is Dictionary or row.size()!=3:return false
	var time:Variant=row.get("remaining")
	var recovery:Variant=row.get("recovery")
	var factor:Variant=row.get("factor")
	if not _number(time,0.0,DURATION) or not _number(recovery,0.0,RECOVERY) or not _number(factor,1.0,Body.REACTION_MAX_FACTOR) or time>recovery or (time<=0.0 and factor!=1.0):return false
	body.turning_red_remaining=float(time)
	body.turning_red_recovery=float(recovery)
	body.turning_red_factor=float(factor)
	return true

static func _number(value:Variant,lo:float,hi:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=lo and float(value)<=hi

func validate_restored()->bool:
	for id in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if is_instance_valid(body) and body.turning_red_remaining>0.0 and (not modules.active(body,ABILITY) or body.stowed):return false
	return true
