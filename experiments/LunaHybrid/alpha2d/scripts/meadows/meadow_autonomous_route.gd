extends RefCounted
## F6 physical route follower shared by authored patrol and exact daily
## destinations. A route is cached geometry, never a teleport or new AI.
const Nav=preload("res://alpha2d/scripts/meadows/meadow_multilevel_navigation.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const DRIVE:=&"meadow_walk_route_drive"
const CACHE:=&"meadow_autonomous_navigation_cache"
const AIR_EXACT:=&"meadow_air_exact_goal"
const STATE:=&"meadow_authored_patrol_state"
const ARRIVAL:=5.0
const REST:=1.3
const RETRY:=1.2
const STALL:=.85
var world:Node
var _remaining_plans:=1

func setup(owner:Node)->void:world=owner
func begin_tick()->void:_remaining_plans=1
func claim_plan()->bool:
	if _remaining_plans<=0:return false
	_remaining_plans-=1
	return true

static func at(body:Body)->Vector3:return Vector3(body.position.x,body.position.y,body.motion.elevation)
static func arrived(body:Body,target:Vector3)->bool:
	if not body.motion.grounded or body.position.distance_to(Vector2(target.x,target.y))>=ARRIVAL:return false
	if absf(body.motion.elevation-target.z)<.1:return true
	var motion=Body.ElevationMotion
	var current:Variant=motion.ramp_at(body.position,body.motion.elevation,body.surfaces)
	var destination:Variant=motion.ramp_at(Vector2(target.x,target.y),target.z,body.surfaces)
	return current!=null and destination!=null and is_same(current,destination)

static func state(body:Body)->Dictionary:return body.get_meta(STATE,{})
static func valid_state(row:Variant,spec:Dictionary)->bool:
	if not row is Dictionary:return false
	if row.is_empty():return true
	var route:Array=spec.get("journey_route",[])
	if route.is_empty():route=spec.get("air_route",[])
	if route.is_empty():route=spec.get("swim_route",[])
	if route.is_empty():route=spec.get("walk_route",[])
	var leg:Variant=row.get("leg")
	var rest:Variant=row.get("rest")
	return not route.is_empty() and row.size()==2 and (leg is float or leg is int) and is_finite(float(leg)) and int(leg)==float(leg) and int(leg)>=0 and int(leg)<route.size() and (rest is int or rest is float) and is_finite(float(rest)) and float(rest)>=0. and float(rest)<=REST

static func restore(body:Body,row:Dictionary)->void:
	if row.is_empty():
		if body.has_meta(STATE):body.remove_meta(STATE)
	else:body.set_meta(STATE,{"leg":int(row.leg),"rest":float(row.rest)})

static func stop(body:Body,owner:StringName)->void:
	if owner==DRIVE and (body.has_meta(&"meadow_shore_exact_goal") or body.has_meta(AIR_EXACT)):
		for key in [&"meadow_shore_exact_goal",AIR_EXACT]:
			if body.has_meta(key):body.remove_meta(key)
		body.swim_intent=0.
		body.thrust_requested=false
		if body.volumetric_release_provider.is_valid():body.volumetric_release_provider.call(body)
	if body.has_meta(owner):
		var old:Vector2=body.get_meta(owner)
		var other:StringName=&"meadow_daily_schedule_drive" if owner==DRIVE else DRIVE
		var shared:=body.has_meta(other) and body.autonomous_destination.is_equal_approx(body.get_meta(other))
		if not shared and body.autonomous_destination.is_equal_approx(old):body.autonomous_destination=Vector2.INF
		body.remove_meta(owner)
	var cache:Dictionary=body.get_meta(CACHE,{})
	if cache.get("owner")==owner:body.remove_meta(CACHE)

static func _drive(body:Body,owner:StringName,point:Vector2)->void:
	body.autonomous_destination=point
	body.set_meta(owner,point)

# Actual mounted body and static (not momentary occupied) terrain validate
# authored route connectivity. Dynamic blocked paths wait safely at runtime.
func validate_authoring(body:Body,spec:Dictionary)->bool:
	var journey:Array=spec.get("journey_route",[])
	if not journey.is_empty():
		var previous:Vector3=journey[0].point
		var location:String=journey[0].location
		for i in range(1,journey.size()+1):
			var step:Dictionary=journey[i%journey.size()]
			if step.location!=location:return false
			if not previous.is_equal_approx(step.point) and not world.volume_drive.shore.validate_points(body,[previous,step.point],location,step.get("passage","")):return false
			if step.has("passage"):
				previous=step.arrival
				location=step.destination
			else:previous=step.point
		return true
	var swim:Array=spec.get("swim_route",[])
	if not swim.is_empty():
		return world.volume_drive.shore.validate_points(body,swim+[swim[0]])
	var air:Array=spec.get("air_route",[])
	if not air.is_empty():
		var volume=preload("res://alpha2d/scripts/meadows/meadow_volume_navigation.gd").new()
		if not volume.setup(world,body,"AIR"):return false
		for i in air.size():
			if volume.plan(air[i],air[(i+1)%air.size()]).is_empty():return false
		return true
	var route:Array=spec.get("walk_route",[])
	var paths:Array=[]
	if not route.is_empty():paths.append(route+[route[0]])
	for phase:Dictionary in spec.get("daily_schedule",[]):
		var legs:Array=phase.get("path3d",[])
		if not legs.is_empty():
			var birth:=Vector3(spec.point.x,spec.point.y,spec.height)
			paths.append([birth]+legs+[birth])
	if paths.is_empty():return true
	var nav:=Nav.new()
	if not nav.setup(world,body,spec.location,false):return false
	for points:Array in paths:
		for i in range(1,points.size()):
			if points[i-1].is_equal_approx(points[i]):continue
			if nav.plan(points[i-1],points[i]).is_empty():return false
	return true

# Hold ordinary input while planning/retrying. Do not assign goal before
# a physical route exists, or silently walk to a different floor.
func follow(body:Body,target:Vector3,owner:StringName,dt:float)->bool:
	if not body.motion.grounded or body.stowed or not target.is_finite():
		stop(body,owner)
		return false
	if arrived(body,target):
		stop(body,owner)
		return true
	var cache:Dictionary=body.get_meta(CACHE,{})
	if cache.is_empty() or cache.owner!=owner or cache.goal!=target or cache.location!=body.location_id or not is_equal_approx(float(cache.size),body.body_size) or not is_equal_approx(float(cache.head),body.body_height()):
		cache={"owner":owner,"goal":target,"location":body.location_id,"size":body.body_size,"head":body.body_height(),"path":[],"last":at(body),"stall":0.,"retry":0.}
		body.set_meta(CACHE,cache)
	cache.retry=maxf(0.,float(cache.retry)-dt)
	var prior:Vector3=cache.last
	var current:=at(body)
	if not cache.path.is_empty():
		if current.distance_to(prior)<maxf(.015,dt*1.5):cache.stall=float(cache.stall)+dt
		else:cache.stall=maxf(0.,float(cache.stall)-dt*2.)
		if float(cache.stall)>STALL:
			cache.path.clear()
			cache.retry=RETRY
			cache.stall=0.
	cache.last=current
	while not cache.path.is_empty() and body.position.distance_to(Vector2(cache.path[0].x,cache.path[0].y))<ARRIVAL:
		if not arrived(body,cache.path[0]):
			if Body.ElevationMotion.ramp_at(body.position,body.motion.elevation,body.surfaces)!=null:break
			cache.path.clear()
			cache.retry=RETRY
			break
		cache.path.pop_front()
	if cache.path.is_empty():
		if float(cache.retry)<=0. and claim_plan():
			var nav:=Nav.new()
			if nav.setup(world,body,body.location_id):
				cache.path.assign(nav.plan(current,target))
			cache.stall=0.
			if cache.path.is_empty():cache.retry=RETRY
		if cache.path.is_empty():
			_drive(body,owner,body.position)
			return false
	var next:Vector3=cache.path[0]
	_drive(body,owner,Vector2(next.x,next.y))
	return false

func tick_patrol(body:Body,spec:Dictionary,dt:float,eligible:bool)->bool:
	var route:Array=spec.get("walk_route",[])
	if route.is_empty():return false
	if not eligible or not body.motion.grounded:
		stop(body,DRIVE)
		return false
	var saved:=state(body)
	if saved.is_empty():
		saved={"leg":1,"rest":.9}
		body.set_meta(STATE,saved)
	var step:=dt*body.local_time_scale()
	if float(saved.rest)>0.:
		saved.rest=maxf(0.,float(saved.rest)-step)
		_drive(body,DRIVE,body.position)
		return true
	var target:Vector3=route[int(saved.leg)]
	if follow(body,target,DRIVE,step):
		saved.leg=(int(saved.leg)+1)%route.size()
		saved.rest=REST
		_drive(body,DRIVE,body.position)
	return true

# Land and volumetric patrols share exactly the same durable leg/rest
# record. The selected medium changes only the physical path follower.
func tick_volume_patrol(body:Body,spec:Dictionary,dt:float,eligible:bool)->bool:
	var air:bool=not spec.get("air_route",[]).is_empty()
	var route:Array=spec.get("air_route" if air else "swim_route",[])
	if route.is_empty():return false
	var drive=world.volume_drive
	if not eligible or not (drive.medium(body)=="AIR" if air else drive.shore.can_cross(body)):
		stop(body,DRIVE)
		return false
	var exact:StringName=AIR_EXACT if air else drive.shore.EXACT
	var saved:=state(body)
	if saved.is_empty():
		saved={"leg":1,"rest":.9}
		body.set_meta(STATE,saved)
	var step:=dt*body.local_time_scale()
	if float(saved.rest)>0.:
		saved.rest=maxf(0.,float(saved.rest)-step)
		body.set_meta(exact,route[posmod(int(saved.leg)-1,route.size())])
		return true
	var point:Vector3=route[int(saved.leg)]
	var reached:bool=drive.air_arrived(body,point) if air else drive.shore.exact_arrived(body,point)
	if reached:
		saved.leg=(int(saved.leg)+1)%route.size()
		saved.rest=REST
	body.set_meta(exact,point)
	return true

# Itinerary ownership derives from the SAME durable leg/rest record.
# A seam leg cannot be completed by reaching a nearby point; only the
# native physical crossing callback may advance it to the opposite side.
static func journey_step(body:Body,spec:Dictionary)->Dictionary:
	var route:Array=spec.get("journey_route",[])
	var saved:=state(body)
	if route.is_empty() or saved.is_empty():return {}
	return route[posmod(int(saved.leg)-1,route.size())] if float(saved.rest)>0. else route[int(saved.leg)]

# A changed body may no longer fit the aperture, or an external impulse
# may put it just beyond the near plane without a successful transfer.
# Return to the genuine approach instead of hovering forever past the seam.
static func journey_goal(body:Body,step:Dictionary)->Vector3:
	if not step.has("passage"):return step.point
	var point:Vector3=step.point
	if body.group_foot_radius()>float(step.half_width)-.1 or point.z<float(step.floor) or point.z+body.group_height()>float(step.ceiling) or (body.position-step.plane).dot(step.normal)>0.:
		return step.approach_point
	return point

func tick_journey(body:Body,spec:Dictionary,dt:float,eligible:bool)->bool:
	var route:Array=spec.get("journey_route",[])
	if route.is_empty():return false
	var shore=world.volume_drive.shore
	if not eligible or not shore.can_cross(body):
		stop(body,DRIVE)
		return false
	var saved:=state(body)
	if saved.is_empty():
		if body.location_id!=spec.location:return false
		saved={"leg":1,"rest":.9}
		body.set_meta(STATE,saved)
	var step:=journey_step(body,spec)
	if step.location!=body.location_id:
		stop(body,DRIVE)
		return false
	if float(saved.rest)>0.:
		saved.rest=maxf(0.,float(saved.rest)-dt*body.local_time_scale())
	elif not step.has("passage") and shore.exact_arrived(body,step.point):
		saved.leg=(int(saved.leg)+1)%route.size()
		saved.rest=0. if step.get("approach",false) else REST
	body.set_meta(shore.EXACT,journey_goal(body,journey_step(body,spec)))
	return true

func on_swim_passage(body:Body,mouth:Dictionary)->bool:
	if not body.get_parameter("ai_enabled") or body.get_parameter("control_source")!="NONE" or body.has_passenger():return false
	var spec:Dictionary=world.spatial.population.get(body.entity_id,{})
	var step:=journey_step(body,spec)
	if step.get("passage")!=mouth.id or step.get("location")!=body.location_id or step.get("destination")!=mouth.destination.location:return false
	if not body.has_meta(world.volume_drive.shore.EXACT) or body.get_meta(world.volume_drive.shore.EXACT)!=step.point:return false
	var saved:=state(body)
	saved.leg=(int(saved.leg)+1)%spec.journey_route.size()
	saved.rest=0.
	return true
