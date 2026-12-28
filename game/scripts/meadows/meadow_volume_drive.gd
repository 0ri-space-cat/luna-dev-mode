extends RefCounted
## F6-only autonomous flight. Uses the existing FLY thrust and actual XY/Z
## solver; cached routes are derived intent, not saved positions or abilities.
const Nav=preload("res://scripts/meadows/meadow_volume_navigation.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const QUERY:=&"meadow_volume_query"
const CACHE:=&"meadow_volume_drive"
const RETARGET:=24.
const RETRY:=.65
const STALL:=1.1
const ARRIVAL_XY:=3.
const ARRIVAL_Z:=2.8
const HOVER:=10.
var world:Node

func setup(owner:Node)->void:world=owner

func enabled(body:Body)->bool:
	return world!=null and world.spatial.regions.has(body.location_id) and body.can_fly() and body._current_water()==null and not body.has_passenger() and not body.is_attached() and not body.is_squeezed() \
		and body.gravity_scale*body.world_gravity_multiplier>.02 and body._thrust_acceleration()*body._load_factor()>Body.GRAVITY*body.gravity_scale*body.world_gravity_multiplier+25.

func release(body:Body)->void:
	if not body.has_meta(CACHE):return
	body.remove_meta(CACHE)
	body.thrust_requested=false
	body.swim_intent=0.

# Preserve the existing brain's choice of relation/target and its normal
# exclusions. Only directed flight takes ownership of the body input.
# Other behavior and the authored Adventure flight are untouched.
func tick(body:Body,dt:float)->Variant:
	var mode:String=body.get_parameter("behavior_mode")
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
	var gap:=body.foot_radius()+target.foot_radius()+7.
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
		for h in [maxf(10.,a.z+44.),maxf(10.,a.z),maxf(10.,a.z+100.),maxf(10.,a.z-30.)]:
			for r in [160.,100.,60.,0.]:
				for angle in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.]:
					var point:Vector2=body.position+away.rotated(angle)*float(r)
					var v:=Vector3(point.x,point.y,h)
					if v.distance_to(b)>a.distance_to(b)+25. and nav.point_clear(v) and not result.has(v):result.append(v)
		result.sort_custom(func(x,y):return x.distance_to(b)-x.distance_to(a)*.3>y.distance_to(b)-y.distance_to(a)*.3)
	return result

func _hover(body:Body,height:float)->void:
	if body.motion.grounded and height<=body.motion.elevation+.35:
		body.thrust_requested=false
		return
	# Feedback supplies the existing binary wing thrust, not a velocity set
	# or scripted height. Braking begins well before the physical waypoint.
	var desired:=clampf((height-body.motion.elevation)*4.,-92.,100.)
	body.thrust_requested=body.motion.vertical_speed<desired
	body.swim_intent=0.

func _steer(body:Body,destination:Vector3,dt:float)->Vector2:
	_hover(body,destination.z)
	if absf(body.motion.elevation-destination.z)>6.5:return Vector2.ZERO
	var stride:=Body.WALK_SPEED*body._load_factor()*body.movement_multiplier()*maxf(.001,dt)
	if stride<=0.:return Vector2.ZERO
	var offset:=Nav.xy(destination)-body.position
	var pace:=clampf(offset.length()/24.,.25,.78)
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
	if a.z<0. or a.z>Nav.CEILING or b.z>Nav.CEILING:
		release(body)
		return Vector2.ZERO
	var gap:=_gap(body,target,mode)
	if mode=="FLEE" and a.distance_to(b)>=float(body.get_parameter("sense_range"))*body.brain.PIXELS_PER_UNIT*.9:
		release(body)
		return Vector2.ZERO
	var row:Dictionary=body.get_meta(CACHE,{})
	if row.is_empty() or row.mode!=mode or row.id!=target.entity_id or row.location!=body.location_id or row.goal.distance_to(b)>RETARGET or row.last.distance_to(a)>RETARGET or not is_equal_approx(float(row.size),body.body_size) or not is_equal_approx(float(row.head),body.body_height()) or not is_equal_approx(float(row.gap),gap):
		row={"mode":mode,"id":target.entity_id,"location":body.location_id,"goal":b,"size":body.body_size,"head":body.body_height(),"gap":gap,"path":[],"hold":a.z,"last":a,"stall":0.,"retry":0.,"attempt":0,"refresh":0.,"near_clear":false}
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
	row.last=a
	while not row.path.is_empty() and _arrived(body,row.path[0]):
		var reached:Vector3=row.path.pop_front()
		row.hold=reached.z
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
			row.near_clear=hover_nav.setup(world,body) and hover_nav._volumes_clear(a,b,body.foot_radius())
		if row.near_clear:
			_hover(body,a.z if body.motion.grounded else float(row.hold))
			return Vector2.ZERO
	if row.path.is_empty() and float(row.retry)<=0. and world.autonomous_routes.claim_plan():
		var nav:=Nav.new()
		if nav.setup(world,body):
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
		_hover(body,float(row.hold))
		return Vector2.ZERO
	var next:Vector3=row.path[0]
	if float(row.refresh)<=0.:
		row.refresh=.30
		var check:=Nav.new()
		if not check.setup(world,body) or not check._volumes_clear(a,next,body.foot_radius()+.25):
			row.path.clear()
			row.retry=RETRY
			row.hold=a.z
			_hover(body,a.z)
			return Vector2.ZERO
	return _steer(body,next,dt)
