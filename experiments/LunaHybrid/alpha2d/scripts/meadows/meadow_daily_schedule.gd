extends RefCounted
## A calendar plan is an authored home-region intent, never a new brain,
## teleport, permanent AI setting, or a flag needed to unlock knowledge.
const LampRound=preload("res://alpha2d/scripts/meadows/meadow_lamp_round.gd")
const AutonomousRoute=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const META:=&"meadow_daily_schedule_state"
const DRIVE:=&"meadow_daily_schedule_drive"
const AGE:=&"meadow_daily_schedule_probe"
const REST_LEASE:=8.0
const WAKE_DELAY:=7.0
const PROBE_INTERVAL:=.25
const ARRIVAL:=8.0

static func _numeric(v:Variant,lo:float,hi:float)->bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi

static func valid_state(row:Variant,plan:Array)->bool:
	if not row is Dictionary:return false
	if row.is_empty():return true
	if plan.is_empty() or row.size() not in [3,4,5] or not _numeric(row.get("phase"),0,plan.size()-1) or int(row.phase)!=float(row.phase) or not row.get("rest_owned") is bool or not _numeric(row.get("wake_delay"),0.,WAKE_DELAY):return false
	var phase:Dictionary=plan[int(row.phase)]
	var path:Array=phase.get("path3d",[])
	if row.has("route_leg"):
		if path.is_empty() or not _numeric(row.route_leg,0,path.size()-1) or int(row.route_leg)!=float(row.route_leg):return false
		if row.rest_owned and int(row.route_leg)!=path.size()-1:return false
	elif row.size()!=3 or (not path.is_empty() and row.rest_owned):return false
	if row.has("lamp_wait"):
		if not row.has("route_leg") or not phase.get("lamp_stops",{}).has(int(row.route_leg)) or row.rest_owned or not _numeric(row.lamp_wait,0.,LampRound.PAUSE):return false
		if float(row.lamp_wait)==0. and int(row.route_leg)!=path.size()-1:return false
	if not row.keys().all(func(k):return k in ["phase","rest_owned","wake_delay","route_leg","lamp_wait"]):return false
	return not row.rest_owned or phase.action=="REST"


static func state(body:Node)->Dictionary:
	return body.get_meta(META,{})

static func restore(body:Node,row:Dictionary)->void:
	if row.is_empty():
		if body.has_meta(META):body.remove_meta(META)
	else:
		var normalized:Dictionary={"phase":int(row.phase),"rest_owned":bool(row.rest_owned),"wake_delay":float(row.wake_delay)}
		if row.has("route_leg"):normalized.route_leg=int(row.route_leg)
		if row.has("lamp_wait"):normalized.lamp_wait=float(row.lamp_wait)
		body.set_meta(META,normalized)

static func phase_for(plan:Array,minute:float)->int:
	if plan.is_empty():return -1
	var index:=plan.size()-1
	for i in plan.size():
		if minute<float(plan[i].at):break
		index=i
	return index

static func _stop_drive(body:Node)->void:
	AutonomousRoute.stop(body,DRIVE)
	if body.has_meta(AGE):body.remove_meta(AGE)


static func _drive(body:Node,point:Vector2)->void:
	body.autonomous_destination=point
	body.set_meta(DRIVE,point)

static func _wake_owned(body:Node,current:Dictionary)->void:
	if current.rest_owned:
		body.wake_voluntary_rest()
		current.rest_owned=false

static func _can_schedule(body:Node,spec:Dictionary,home_only:=true,allow_passenger:=false)->bool:
	if (home_only and body.location_id!=spec.location) or not body.get_parameter("alive") or body.stowed or not body.get_parameter("ai_enabled") or body.get_parameter("control_source")!="NONE":return false
	if body.get_parameter("behavior_mode")!="WANDER" or body.get_parameter("luna_relation")!="NEUTRAL" or body.has_directed_relation() or not body.companion_owner.is_empty():return false
	if body.is_attached() or (body.has_passenger() and not allow_passenger) or body.vortex_captured or body.magic_stasis_remaining>0.0 or body.paralysis_remaining>0.0 or body.root_remaining>0.0 or body.is_squeezed():return false
	if body.magic_illusion_target.is_finite() or body.profile_interest.is_finite() or body.music_interest.is_finite() or body._uses_alchemy_social_motion() or body.sensed_angel()!=null:return false
	if body.record.get_parameter("asleep") or (body.record.category=="fox" and body.spell_flee_remaining>0.0):return false
	return true

static func _line_clear(body:Node,target:Vector2,height:float)->bool:
	if body.motion._support_exit(body.position,target,body.surfaces)<1.0 or not body._clear_step(target,height):return false
	var count:=maxi(1,ceili(body.position.distance_to(target)/12.0))
	for step in range(count+1):
		var point:Vector2=body.position.lerp(target,float(step)/count)
		if not body.motion._has_support(point,height,body.surfaces,true) or not body._is_dry(point,height) or not body.fits_walls_at(point,height,body.foot_radius()):return false
	return true

## Returns true only when this schedule owns the creature's ordinary drive.
## Route paths are real same-height dry waypoints; choose the furthest reachable
## waypoint toward the goal. The current body may be too big for today's path.
static func tick(world:Node,body:Node,spec:Dictionary,dt:float)->bool:
	var plan:Array=spec.get("daily_schedule",[])
	if plan.is_empty():return false
	if body.stowed:return false # no calendar wake while physically stored
	if body.magic_stasis_remaining>0.0 or body.has_meta(&"temporal_discrete"):return true
	var phase:=phase_for(plan,world.world_clock.precise_minute_of_day())
	var current:=state(body)
	if current.is_empty():current={"phase":phase,"rest_owned":false,"wake_delay":0.0}
	if int(current.phase)!=phase:
		_wake_owned(body,current)
		_stop_drive(body)
		current={"phase":phase,"rest_owned":false,"wake_delay":0.0}
	# A physical wake (impact, player, script) isn't immediately undone.
	if current.rest_owned and (not body.voluntary_rest or body.sleep_remaining<=0.0):
		current.rest_owned=false
		current.wake_delay=WAKE_DELAY
	current.wake_delay=maxf(0.,float(current.wake_delay)-dt*body.local_time_scale())
	body.set_meta(META,current)
	var action:String=plan[phase].action
	if action=="WANDER" or not _can_schedule(body,spec):
		_wake_owned(body,current)
		_stop_drive(body)
		return false
	if body.get_parameter("asleep") and not current.rest_owned:
		_stop_drive(body)
		return false # imposed/manual or independent voluntary sleep wins
	var route3d:Array=plan[phase].get("path3d",[])
	if not route3d.is_empty():
		return _tick_height_route(world,body,current,route3d,action,dt,plan[phase].get("lamp_stops",{}))
	if not body.motion.grounded or not is_equal_approx(body.motion.elevation,float(spec.height)):
		_wake_owned(body,current)
		_stop_drive(body)
		return false
	var path:Array=plan[phase].path
	var goal:Vector2=path.back()
	if body.position.distance_to(goal)<=ARRIVAL:
		_drive(body,body.position)
		if action=="REST" and float(current.wake_delay)<=0.0:
			if current.rest_owned:
				# Refresh the voluntary lease before natural expiration.
				if body.sleep_remaining<2.0:body.try_fall_asleep(REST_LEASE,true)
			elif body.try_fall_asleep(REST_LEASE,true):
				current.rest_owned=true
		return true
	_wake_owned(body,current)
	var age:float=float(body.get_meta(AGE,0.0))-dt
	if age>0.0:
		body.set_meta(AGE,age)
		return body.has_meta(DRIVE)
	body.set_meta(AGE,PROBE_INTERVAL)
	for i in range(path.size()-1,-1,-1):
		if _line_clear(body,path[i],float(spec.height)):
			_drive(body,path[i])
			return true
	# Avoid holding a follower at an unreachable point through a wall/abyss.
	_stop_drive(body)
	body.set_meta(AGE,PROBE_INTERVAL)
	return false


# Ordered actual XYZ goals share the patrol follower. A saved cursor is
# meaningful (which authored place has been visited), unlike the graph cache.
static func _tick_height_route(world:Node,body:Body,current:Dictionary,route:Array,action:String,dt:float,stops:Dictionary={})->bool:
	if not body.motion.grounded:
		_wake_owned(body,current)
		_stop_drive(body)
		return false
	if not current.has("route_leg"):current.route_leg=0
	var leg:=int(current.route_leg)
	var goal:Vector3=route[leg]
	if AutonomousRoute.arrived(body,goal):
		AutonomousRoute.stop(body,DRIVE)
		_drive(body,body.position)
		if stops.has(leg):
			if not current.has("lamp_wait"):current.lamp_wait=LampRound.PAUSE
			var before:=float(current.lamp_wait)
			if before>0.:
				if body.world_motion_scale<=0. or not body._can_act() or body.ghost_phased or body.sink_remaining>0.:return true
				current.lamp_wait=maxf(0.,before-dt*body.local_time_scale())
				if float(current.lamp_wait)>0.:return true
				LampRound.apply_visit(world,body,stops[leg])
		if leg<route.size()-1:
			current.erase("lamp_wait")
			current.route_leg=leg+1
			_wake_owned(body,current)
		elif action=="REST" and float(current.wake_delay)<=0.:
			if current.rest_owned:
				if body.sleep_remaining<2.0:body.try_fall_asleep(REST_LEASE,true)
			elif body.try_fall_asleep(REST_LEASE,true):current.rest_owned=true
		return true
	_wake_owned(body,current)
	world.autonomous_routes.follow(body,goal,DRIVE,dt*body.local_time_scale())
	return true
