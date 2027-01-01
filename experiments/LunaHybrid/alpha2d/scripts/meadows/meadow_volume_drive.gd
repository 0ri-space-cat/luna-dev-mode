extends RefCounted
## F6-only autonomous flight and swimming. Uses existing thrust/stroke and actual XY/Z
## solver; cached routes are derived intent, not saved positions or abilities.
const Nav=preload("res://alpha2d/scripts/meadows/meadow_volume_navigation.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Route=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
const QUERY:=&"meadow_volume_query"
const CACHE:=&"meadow_volume_drive"
const RETARGET:=24.
const RETRY:=.65
const STALL:=1.1
const ARRIVAL_XY:=3.
const ARRIVAL_Z:=2.8
const HOVER:=10.
var world:Node
var shore:=preload("res://alpha2d/scripts/meadows/meadow_shore_drive.gd").new()

func setup(owner:Node)->void:
	world=owner
	shore.setup(owner)

func medium(body:Body)->String:
	if world==null or not world.spatial.regions.has(body.location_id) or body.is_attached() or body.is_squeezed():return ""
	if body.has_rider() and body._rider.has_method("accepts_player_input") and body._rider.accepts_player_input():return ""
	var water=body._current_water()
	if water!=null:
		if not water.deep_basin or not body.can_swim():return ""
		var mass:=body._total_mass()
		var fraction:float=water.submerged_fraction(body.position,body.motion.elevation,body.body_height())
		var natural:float=-Body.GRAVITY*body.gravity_scale*body.world_gravity_multiplier+minf(Body.GRAVITY*body._buoyancy*fraction/mass,Body.MAX_WATER_LIFT)
		return "SWIM" if absf(natural)<Body.SWIM_ACCELERATION*body._load_factor()-20. else ""
	if shore.active(body) and shore.can_cross(body):return "LAND"
	if body.can_fly() and body.gravity_scale*body.world_gravity_multiplier>.02 and body._thrust_acceleration()*body._load_factor()>Body.GRAVITY*body.gravity_scale*body.world_gravity_multiplier+25.:return "AIR"
	if body.motion.grounded and shore.can_cross(body):return "LAND"
	return ""

func enabled(body:Body)->bool:return not medium(body).is_empty()

func release(body:Body)->void:
	if body.has_meta(shore.EXACT) or body.has_meta(Route.AIR_EXACT):
		if body.has_meta(Route.AIR_EXACT):body.remove_meta(Route.AIR_EXACT)
		body.swim_intent=0.
		body.thrust_requested=false
	shore.release(body)
	_release_volume(body)

func _release_volume(body:Body)->void:
	if not body.has_meta(CACHE):return
	body.remove_meta(CACHE)
	body.thrust_requested=false
	body.swim_intent=0.

# Preserve the existing brain's choice of relation/target and its normal
# exclusions. Only directed flight takes ownership of the body input.
# Other behavior and the authored Adventure flight are untouched.
func tick(body:Body,dt:float)->Variant:
	var mode:String=body.get_parameter("behavior_mode")
	if body.has_meta(Route.AIR_EXACT):
		var spec:Dictionary=world.spatial.population.get(body.entity_id,{})
		if not spec.get("air_route",[]).is_empty() and preload("res://alpha2d/scripts/meadows/meadow_daily_schedule.gd")._can_schedule(body,spec) and medium(body)=="AIR" and not body.has_meta(&"temporal_discrete"):
			shore.release(body)
			world.directed_routes._clear(body)
			return drive_air_exact(body,body.get_meta(Route.AIR_EXACT),dt)
		body.remove_meta(Route.AIR_EXACT)
		_release_volume(body)
		body.thrust_requested=false
	if body.has_meta(shore.EXACT):
		# The authored leg is eligible only while the real ordinary AI
		# owns this body. A manual/relation override takes priority.
		var spec:Dictionary=world.spatial.population.get(body.entity_id,{})
		var journey:Dictionary=Route.journey_step(body,spec)
		var traveling:bool=not journey.is_empty() and journey.location==body.location_id and Route.journey_goal(body,journey)==body.get_meta(shore.EXACT)
		var scheduled:bool=traveling or not spec.get("swim_route",[]).is_empty()
		if scheduled and preload("res://alpha2d/scripts/meadows/meadow_daily_schedule.gd")._can_schedule(body,spec,not traveling) and shore.can_cross(body) and not body.has_meta(&"temporal_discrete"):
			_release_volume(body)
			world.directed_routes._clear(body)
			return shore.drive_exact(body,body.get_meta(shore.EXACT),dt)
		body.remove_meta(shore.EXACT)
		body.swim_intent=0.
		body.thrust_requested=false
		shore.release(body)
	if mode not in ["CHASE","FOLLOW","FLEE","AUTO","WANDER"] or body.get_parameter("control_source")!="NONE":
		release(body)
		return null
	if mode=="WANDER" and not body.has_directed_relation():
		release(body)
		return null
	if mode=="AUTO" and body.get_parameter("luna_relation") not in ["HOSTILE","AFRAID","FRIEND","LOVE"] and not body.has_directed_relation():
		release(body)
		return null
	if not enabled(body) or body.autonomous_flight_target.is_finite() or body.autonomous_destination.is_finite() or body.magic_illusion_target.is_finite() or body.profile_interest.is_finite() or body.music_interest.is_finite() or body._uses_alchemy_social_motion() or body.sensed_angel()!=null or body.has_meta(&"temporal_discrete") or body.has_meta(&"meadow_lake_birth_drive") or (body.record.category=="fox" and body.spell_flee_remaining>0.):
		release(body)
		return null
	var social:Dictionary=body._social_directive() if mode in ["WANDER","AUTO"] else {}
	if social.get("mode")=="GUARD":
		release(body)
		return null
	if social.is_empty() and (mode=="WANDER" or (mode=="AUTO" and body.get_parameter("luna_relation") in ["FRIEND","LOVE"] and body.uses_relation_cards)):
		release(body)
		return null
	body.set_meta(QUERY,true)
	var heading:=body.brain.direction_for(body,body.world_registry,dt,social)
	body.remove_meta(QUERY)
	if not body.brain.last_spatial_route:
		release(body)
		return Vector2.ZERO if body.brain.last_resolved_mode in ["CHASE","FOLLOW","FLEE"] else null
	return heading

func _gap(body:Body,target:Body,mode:String)->float:
	var gap:=body.group_foot_radius()+target.group_foot_radius()+7.
	if body.has_method("pursuit_clearance"):gap=maxf(gap,body.pursuit_clearance(target))
	if mode=="FOLLOW":gap=maxf(gap,float(body.get_parameter("follow_distance"))*body.brain.PIXELS_PER_UNIT)
	return gap

func _target_options(nav:Nav,body:Body,target:Body,mode:String,gap:float)->Array[Vector3]:
	var result:Array[Vector3]=[]
	var a:=Route.at(body)
	var b:=Route.at(target)
	var away:=target.position.direction_to(body.position)
	if away.is_zero_approx():away=Vector2.RIGHT
	if mode!="FLEE":
		var h:=maxf(0.,b.z+(HOVER if target.motion.grounded else 0.))
		var heights:Array[float]=[h,maxf(0.,b.z),maxf(0.,b.z+22.)]
		if nav.swim_volume!=null:
			var top:=nav.high-maxf(4.,body.body_height()*.20)
			h=clampf(b.z+2.,nav.low+2.,top)
			heights=[h,clampf(b.z-12.,nav.low+2.,top),clampf(b.z+12.,nav.low+2.,top)]
		var minimum:=_gap(body,target,"CHASE")
		var radii:Array[float]=[gap+3.,gap+20.]
		if gap>minimum+5.:radii.append(maxf(minimum+3.,gap*.65))
		for height in heights:
			for r in radii:
				for angle in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,3.*PI/4.,-3.*PI/4.,PI]:
					var point:=target.position+away.rotated(angle)*r
					var v:=Vector3(point.x,point.y,height)
					if nav.point_clear(v) and not result.has(v):result.append(v)
		# Prefer the target's actual altitude and intended following gap.
		result.sort_custom(func(x,y):return x.distance_to(a)+absf(x.z-h)*2.+absf(Nav.xy(x).distance_to(target.position)-gap)*1.5<y.distance_to(a)+absf(y.z-h)*2.+absf(Nav.xy(y).distance_to(target.position)-gap)*1.5)
	else:
		# Escape can be horizontal OR upward, with real clearance. Do not
		# make the creature choose a known hidden path or leave the region.
		var heights:Array[float]=[maxf(10.,a.z+44.),maxf(10.,a.z),maxf(10.,a.z+100.),maxf(10.,a.z-30.)]
		if nav.swim_volume!=null:
			var top:=nav.high-maxf(4.,body.body_height()*.20)
			heights=[clampf(a.z+22.,nav.low+2.,top),clampf(a.z,nav.low+2.,top),clampf(a.z-22.,nav.low+2.,top)]
		for h in heights:
			for r in [160.,100.,60.,0.]:
				for angle in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.]:
					var point:Vector2=body.position+away.rotated(angle)*float(r)
					var v:=Vector3(point.x,point.y,h)
					if v.distance_to(b)>a.distance_to(b)+25. and nav.point_clear(v) and not result.has(v):result.append(v)
		result.sort_custom(func(x,y):return x.distance_to(b)-x.distance_to(a)*.3>y.distance_to(b)-y.distance_to(a)*.3)
	return result

func _hover(body:Body,height:float,dt:=1./60.)->void:
	var water=body._current_water()
	if water!=null and water.deep_basin and body.can_swim():
		# The stroke counters true gravity, buoyancy and drag through the
		# existing SWIM acceleration. A strong current can still defeat it.
		var mass:=body._total_mass()
		var fraction:float=water.submerged_fraction(body.position,body.motion.elevation,body.body_height())
		var drag:float=1.-exp(-water.resistance*fraction*dt/mass)
		var base:float=-Body.GRAVITY*body.gravity_scale*body.world_gravity_multiplier+minf(Body.GRAVITY*body._buoyancy*fraction/mass,Body.MAX_WATER_LIFT)-body.motion.vertical_speed*drag/maxf(.001,dt)+body.environmental_wind.z/mass
		var desired:=clampf((height-body.motion.elevation)*4.,-65.,75.)
		body.swim_intent=clampf(((desired-body.motion.vertical_speed)*7.-base)/(Body.SWIM_ACCELERATION*body._load_factor()),-1.,1.)
		body.thrust_requested=false
		return
	if body.motion.grounded and height<=body.motion.elevation+.35:
		body.thrust_requested=false
		return
	# Feedback supplies the existing binary wing thrust, not a velocity set
	# or scripted height. Braking begins well before the physical waypoint.
	var desired:=clampf((height-body.motion.elevation)*4.,-92.,100.)
	body.thrust_requested=body.motion.vertical_speed<desired
	body.swim_intent=0.

func _steer(body:Body,destination:Vector3,dt:float)->Vector2:
	_hover(body,destination.z,dt)
	var offset:=Nav.xy(destination)-body.position
	var pace:=clampf(offset.length()/24.,.25,.78)
	var water=body._current_water()
	if water!=null and water.deep_basin and body.can_swim():
		var fraction:float=water.submerged_fraction(body.position,body.motion.elevation,body.body_height())
		var speed:=lerpf(Body.WALK_SPEED,Body.SWIM_SPEED,fraction)*body._load_factor()*body.movement_multiplier()
		if speed<=.001:return Vector2.ZERO
		var desired:=offset.limit_length(speed*pace*dt)/maxf(.001,dt) if absf(body.motion.elevation-destination.z)<=6.5 else Vector2.ZERO
		return ((desired-body._impulse_velocity)/speed).limit_length()
	if absf(body.motion.elevation-destination.z)>6.5:return Vector2.ZERO
	var stride:=Body.WALK_SPEED*body._load_factor()*body.movement_multiplier()*maxf(.001,dt)
	if stride<=0.:return Vector2.ZERO
	return offset.limit_length(stride*pace)/stride

func _arrived(body:Body,point:Vector3)->bool:
	return body.position.distance_to(Nav.xy(point))<ARRIVAL_XY and absf(body.motion.elevation-point.z)<ARRIVAL_Z and absf(body.motion.vertical_speed)<35.

# Called through the ordinary brain's spatial callback after it has selected
# a real target. One shared planner claim per world tick, as for walkers.
func drive(body:Body,mode:String,raw_target:Node,dt:float)->Vector2:
	var target:=raw_target as Body
	if not is_instance_valid(target) or target.stowed or not target.is_visible_in_tree() or target.is_attached() or not target.get_parameter("alive") or target.location_id!=body.location_id:
		release(body)
		return Vector2.ZERO
	var a:=Route.at(body)
	var b:=Route.at(target)
	var travel_medium:=medium(body)
	var gap:=_gap(body,target,mode)
	if shore.needs_route(body,target,mode):
		world.directed_routes._clear(body)
		_release_volume(body)
		var mixed:Variant=shore.drive(body,target,mode,gap,dt)
		if mixed is Vector2:return mixed
		travel_medium=medium(body)
	else:shore.release(body)
	if travel_medium=="LAND":
		_release_volume(body)
		var land:Variant=world.directed_routes.drive_land(body,mode,target,dt)
		return land if land is Vector2 else Vector2.ZERO
	world.directed_routes._clear(body)
	if travel_medium=="SWIM":
		var water=body._current_water()
		if target._current_water()!=water or a.z<water.bottom-.01 or a.z>water.surface:
			release(body)
			return Vector2.ZERO
	elif a.z<0. or a.z>Nav.CEILING or b.z>Nav.CEILING:
		release(body)
		return Vector2.ZERO
	if mode=="FLEE" and a.distance_to(b)>=float(body.get_parameter("sense_range"))*body.brain.PIXELS_PER_UNIT*.9:
		release(body)
		return Vector2.ZERO
	var row:Dictionary=body.get_meta(CACHE,{})
	var passenger:String=body._rider.entity_id if body.has_passenger() else ""
	var clearance:=body.group_foot_radius()
	var head:=body.group_height()
	if row.is_empty() or row.mode!=mode or row.get("medium")!=travel_medium or row.id!=target.entity_id or row.location!=body.location_id or row.goal.distance_to(b)>RETARGET or row.last.distance_to(a)>RETARGET or not is_equal_approx(float(row.size),body.body_size) or not is_equal_approx(float(row.head),head) or not is_equal_approx(float(row.get("radius",0.)),clearance) or str(row.get("passenger",""))!=passenger or not is_equal_approx(float(row.gap),gap):
		row={"mode":mode,"medium":travel_medium,"id":target.entity_id,"location":body.location_id,"goal":b,"size":body.body_size,"head":head,"radius":clearance,"passenger":passenger,"gap":gap,"path":[],"hold":a.z,"hold_xy":body.position,"last":a,"stall":0.,"retry":0.,"attempt":0,"refresh":0.,"near_clear":false}
		body.set_meta(CACHE,row)
	row.retry=maxf(0.,float(row.retry)-dt)
	row.refresh=maxf(0.,float(row.refresh)-dt)
	if not row.path.is_empty():
		row.stall=float(row.stall)+dt if a.distance_to(row.last)<maxf(.025,dt*1.5) else maxf(0.,float(row.stall)-dt*2.)
		if float(row.stall)>STALL:
			row.path.clear()
			row.retry=RETRY
			row.stall=0.
			row.hold=a.z
			row.hold_xy=body.position
	row.last=a
	while not row.path.is_empty() and _arrived(body,row.path[0]):
		var reached:Vector3=row.path.pop_front()
		row.hold=reached.z
		row.hold_xy=Nav.xy(reached)
		row.stall=0.
		if row.path.is_empty():
			row.attempt=0
			row.near_clear=false
			row.refresh=0.
			row.retry=RETRY
	# Respect desired spacing on the correct height, without repeatedly
	# flying into the target. An obstacle can still require a detour.
	if mode!="FLEE" and row.path.is_empty() and absf(a.z-b.z)<=16. and body.position.distance_to(target.position)<=gap+8. and body.position.distance_to(target.position)>=_gap(body,target,"CHASE")-3.:
		if float(row.refresh)<=0.:
			row.refresh=.30
			var hover_nav:=Nav.new()
			row.near_clear=hover_nav.setup(world,body,travel_medium) and hover_nav._volumes_clear(a,b,clearance)
		if row.near_clear:
			if travel_medium=="SWIM":return _steer(body,Nav.xyz(row.hold_xy,float(row.hold)),dt)
			_hover(body,a.z if body.motion.grounded else float(row.hold),dt)
			return Vector2.ZERO
	if row.path.is_empty() and float(row.retry)<=0. and world.autonomous_routes.claim_plan():
		var nav:=Nav.new()
		if nav.setup(world,body,travel_medium):
			var options:=_target_options(nav,body,target,mode,gap)
			if not options.is_empty():
				var i:=int(row.attempt)%options.size()
				row.path.assign(nav.plan(a,options[i]))
				row.attempt=(i+1)%options.size()
				if not row.path.is_empty():row.attempt=0
			row.refresh=.30
		row.retry=RETRY
		row.stall=0.
	if row.path.is_empty():
		if travel_medium=="SWIM":return _steer(body,Nav.xyz(row.hold_xy,float(row.hold)),dt)
		_hover(body,float(row.hold),dt)
		return Vector2.ZERO
	var next:Vector3=row.path[0]
	if float(row.refresh)<=0.:
		row.refresh=.30
		var check:=Nav.new()
		if not check.setup(world,body,travel_medium) or not check._volumes_clear(a,next,maxf(.1,clearance-.15)):
			row.path.clear()
			row.retry=RETRY
			row.hold=a.z
			row.hold_xy=body.position
			_hover(body,a.z,dt)
			return Vector2.ZERO
	return _steer(body,next,dt)

func air_arrived(body:Body,point:Vector3)->bool:
	if not _arrived(body,point):return false
	# A final landing waypoint means real support, not a shallow hover.
	var landing:=body.motion._has_support(Nav.xy(point),point.z,body.surfaces,true) and body._is_dry(Nav.xy(point),point.z)
	return not landing or (body.motion.grounded and absf(body.motion.elevation-point.z)<.1)

func drive_air_exact(body:Body,target:Vector3,dt:float)->Vector2:
	var here:=Route.at(body)
	var clearance:=body.group_foot_radius()
	var head:=body.group_height()
	var row:Dictionary=body.get_meta(CACHE,{})
	if row.get("mode")!="EXACT_AIR" or row.goal!=target or row.location!=body.location_id or not is_equal_approx(float(row.radius),clearance) or not is_equal_approx(float(row.head),head) or row.last.distance_to(here)>RETARGET:
		row={"mode":"EXACT_AIR","goal":target,"location":body.location_id,"radius":clearance,"head":head,"last":here,"path":[],"retry":0.,"refresh":0.,"stall":0.,"hold":here}
		body.set_meta(CACHE,row)
	row.retry=maxf(0.,float(row.retry)-dt)
	row.refresh=maxf(0.,float(row.refresh)-dt)
	if air_arrived(body,target):
		row.path.clear()
		row.hold=target
		row.last=here
		return _steer(body,target,dt)
	if not row.path.is_empty():
		row.stall=float(row.stall)+dt if here.distance_to(row.last)<maxf(.025,dt*1.5) else maxf(0.,float(row.stall)-dt*2.)
		if float(row.stall)>STALL:
			row.path.clear()
			row.retry=RETRY
			row.stall=0.
			row.hold=here
	row.last=here
	while not row.path.is_empty() and _arrived(body,row.path[0]):
		# Preserve the final exact descent until native support catches it.
		if row.path.size()==1:break
		row.hold=row.path.pop_front()
		row.stall=0.
	if row.path.is_empty() and float(row.retry)<=0. and world.autonomous_routes.claim_plan():
		var nav:=Nav.new()
		if nav.setup(world,body,"AIR"):row.path.assign(nav.plan(here,target))
		row.retry=RETRY
		row.refresh=0.
		row.stall=0.
	if row.path.is_empty():return _steer(body,row.hold,dt)
	var next:Vector3=row.path[0]
	if float(row.refresh)<=0.:
		row.refresh=.30
		var check:=Nav.new()
		if not check.setup(world,body,"AIR") or not check._volumes_clear(here,next,maxf(.1,clearance-.15)):
			row.path.clear()
			row.retry=RETRY
			row.hold=here
			return _steer(body,here,dt)
	return _steer(body,next,dt)
