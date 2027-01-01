extends RefCounted
## Hidden workers use the ordinary movement/attachment/placement contract.
## Only explicitly authored litter is eligible; never consume or move loot
## by rewriting its position or spawning a replacement.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Forms=preload("res://alpha2d/scripts/meadows/meadow_prop_forms.gd")
const Route=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
const Schedule=preload("res://alpha2d/scripts/meadows/meadow_daily_schedule.gd")
const DRIVE:=&"meadow_tidy_round_drive"
const RANGE:=280.
const HOME_TOLERANCE:=12.
const MAX_WORKERS:=16
const MAX_TARGETS:=8

static func prepare(raw:Variant)->Array[String]:
	var ids:Array[String]=[]
	if not raw is Array or raw.is_empty() or raw.size()>MAX_TARGETS:return ids
	for id:Variant in raw:
		if not id is String or not id.begins_with("LEVEL_") or id.length()>96 or not id.is_valid_identifier() or id in ids:return []
		ids.append(id)
	return ids

static func validate_catalog(population:Dictionary)->bool:
	var owners:Dictionary={}
	var workers:=0
	for spec:Dictionary in population.values():
		var ids:Array=spec.get("tidy_targets",[])
		if ids.is_empty():continue
		workers+=1
		if workers>MAX_WORKERS or spec.get("fountain_source",false):return false
		for id:String in ids:
			var target:Dictionary=population.get(id,{})
			# Props must be explicitly placed, normally portable, and on
			# the same floor. Their authored position is the real return spot.
			if owners.has(id) or target.get("location")!=spec.location or not Forms.known(target.get("form")) or not Forms.FORMS[target.form].pickable:return false
			if not is_equal_approx(float(target.height),float(spec.height)) or target.point.distance_to(spec.point)>RANGE-24.:return false
			owners[id]=spec.id
	return true

static func _can_work(body:Body,spec:Dictionary,carrying:bool)->bool:
	return body.has_meta(&"antimemetic_physical") and body._can_act() and body.motion.grounded and body.world_motion_scale>0. and not body.has_meta(&"temporal_discrete") and not body.ghost_phased and body.sink_remaining<=0. and Schedule._can_schedule(body,spec,true,carrying)

static func _hold(body:Body)->bool:
	Route.stop(body,DRIVE)
	Route._drive(body,DRIVE,body.position)
	return true

static func _approach(world:Node,body:Body,target:Vector2,height:float,radius:float)->Vector3:
	var choices:Array[Vector2]=[]
	for direction:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var place:=target+direction*radius
		if world._entity_location(place)!=body.location_id or not is_equal_approx(body._dry_landing_height(place,height),height) or not body.fits_walls_at(place,height,body.foot_radius()):continue
		choices.append(place)
	if choices.is_empty():return Vector3.INF
	choices.sort_custom(func(a,b):return body.position.distance_squared_to(a)<body.position.distance_squared_to(b))
	var p:Vector2=choices[0]
	return Vector3(p.x,p.y,height)

static func tick(world:Node,body:Body,spec:Dictionary,dt:float)->bool:
	var ids:Array=spec.get("tidy_targets",[])
	if ids.is_empty():return false
	var carried:Body
	for id:String in ids:
		var candidate:=world.entities.get_entity(id) as Body
		if is_instance_valid(candidate) and candidate.is_carried_by(body):carried=candidate;break
	if not _can_work(body,spec,is_instance_valid(carried)):
		Route.stop(body,DRIVE)
		return false
	if is_instance_valid(carried):
		var home:Dictionary=world.spatial.population[carried.entity_id]
		var point:Vector2=home.point
		var height:float=home.height
		var gap:=body.foot_radius()+carried.foot_radius()+6.
		if is_equal_approx(body.motion.elevation,height) and body.position.distance_to(point)>=gap-3. and body.position.distance_to(point)<=minf(Body.PLACE_REACH,gap+8.) and is_equal_approx(carried._dry_landing_height(point,height),height) and body.try_place_carried(point,height):
			return _hold(body)
		var goal:=_approach(world,body,point,height,gap)
		if goal.is_finite():world.autonomous_routes.follow(body,goal,DRIVE,dt*body.local_time_scale())
		else:return _hold(body)
		return true
	var closest:Body
	var best:=INF
	for id:String in ids:
		var prop:=world.entities.get_entity(id) as Body
		if not is_instance_valid(prop) or prop.is_queued_for_deletion() or not Forms.known(Forms.form(prop)) or prop.get_parameter("alive") or prop.location_id!=body.location_id or prop.stowed or prop.is_attached() or prop.has_passenger() or prop.vortex_captured or not prop.motion.grounded or prop.magic_stasis_remaining>0. or prop.ghost_phased or prop.is_alchemically_frozen() or prop.sink_remaining>0. or world._drag_id==id:continue
		var home:Dictionary=world.spatial.population[id]
		if not is_equal_approx(prop.motion.elevation,float(home.height)) or prop.position.distance_to(home.point)<=HOME_TOLERANCE or prop.position.distance_to(spec.point)>RANGE:continue
		if prop.velocity.length()>12. or prop._impulse_velocity.length()>12. or not prop._allows_pickup() or prop._effective_mass()>Body.CARRY_MASS_LIMIT or prop.foot_radius()>body.foot_radius():continue
		var distance:=body.position.distance_squared_to(prop.position)
		if distance<best:closest=prop;best=distance
	if not is_instance_valid(closest):return _hold(body)
	if is_equal_approx(body.motion.elevation,closest.motion.elevation) and body.try_pick_up(closest):return _hold(body)
	var radius:=body.foot_radius()+closest.foot_radius()+1.5
	if radius>Body.BOARD_RADIUS-1.:return _hold(body)
	var goal:=_approach(world,body,closest.position,closest.motion.elevation,radius)
	if not goal.is_finite():return _hold(body)
	world.autonomous_routes.follow(body,goal,DRIVE,dt*body.local_time_scale())
	return true
