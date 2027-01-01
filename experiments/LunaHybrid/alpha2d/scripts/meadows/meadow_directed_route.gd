extends RefCounted
## Derived physical paths for changing social targets. No authored patrol,
## dedicated creature script, persistent target cache, or teleport is needed.
const Nav=preload("res://alpha2d/scripts/meadows/meadow_multilevel_navigation.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Route=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
const CACHE:=&"meadow_directed_navigation"
const RETARGET:=32.
const REPLAN:=.45
const STALL:=.85
const FLEE_RADIUS:=160.
var world:Node

func setup(owner:Node)->void:world=owner

func enabled(body:Body)->bool:
	if world==null:return false
	var region:Dictionary=world.spatial.regions.get(body.location_id,{})
	return not region.get("stair_runs",[]).is_empty() or not region.get("ramp_runs",[]).is_empty() or not region.get("basins",[]).is_empty() or world.volume_drive.enabled(body)

func _at(body:Body)->Vector3:return Route.at(body)

func _clear(body:Body)->void:
	if body.has_meta(CACHE):body.remove_meta(CACHE)

func _gap(body:Body,target:Body,mode:String)->float:
	var separation:=body.foot_radius()+target.foot_radius()+4.
	if body.has_method("pursuit_clearance"):separation=maxf(separation,body.pursuit_clearance(target))
	if mode=="FOLLOW":separation=maxf(separation,float(body.get_parameter("follow_distance"))*body.brain.PIXELS_PER_UNIT)
	return separation

func _candidates(nav:Nav,body:Body,target:Vector3,mode:String,gap:float,minimum:float)->Array[Vector3]:
	var at:=_at(body)
	var result:Array[Vector3]=[]
	var point:=Vector2(target.x,target.y)
	var from:=body.position
	var away:=point.direction_to(from)
	if away.is_zero_approx():away=Vector2.RIGHT
	if mode!="FLEE":
		# A target's own occupied feet are not a walkable destination. Candidate
		# endpoints approach the outside of its real footprint, on its floor.
		# Generous FOLLOW_DISTANCE on a small terrace still allows the follower
		# to reach that floor. A closer safe endpoint can satisfy the outer gap.
		var radii: Array[float]=[gap+2.,gap+12.,gap+26.]
		if mode=="FOLLOW" and gap>minimum+5.:
			radii.append(maxf(minimum+2.,gap*.65))
			radii.append(minimum+2.)
		for radius in radii:
			for angle in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,3.*PI/4.,-3.*PI/4.,PI]:
				var p:=point+away.rotated(angle)*float(radius)
				var h:=float(target.z)
				var ramp:Variant=Body.ElevationMotion.ramp_at(point,target.z,nav._surfaces)
				if ramp!=null and Body.ElevationMotion.surface_contains(ramp,p):h=Body.ElevationMotion.surface_height(ramp,p)
				if nav._safe(p,h):result.append(Vector3(p.x,p.y,h))
		result.sort_custom(func(a,b):return a.distance_to(at)+absf(a.distance_to(target)-gap)*1.25<b.distance_to(at)+absf(b.distance_to(target)-gap)*1.25)
	else:
		# Physical escape destinations can sit on another floor. Consider
		# visible terrain only, including a real staircase's far landing.
		for surface:Dictionary in nav._surfaces:
			var box:Rect2=surface.bounds.grow(-nav._margin-1.)
			if not box.has_area():continue
			for desired:Vector2 in [from+away*FLEE_RADIUS,from+away.rotated(PI/3.)*FLEE_RADIUS,from+away.rotated(-PI/3.)*FLEE_RADIUS,box.get_center()]:
				var p:=desired.clamp(box.position,box.end)
				var h:=Body.ElevationMotion.surface_height(surface,p)
				var candidate:=Vector3(p.x,p.y,h)
				if candidate.distance_to(at)>18. and candidate.distance_to(at)<FLEE_RADIUS*2.5 and candidate.distance_to(target)>at.distance_to(target)+24. and nav._safe(p,h) and not result.has(candidate):
					result.append(candidate)
		result.sort_custom(func(a,b):return a.distance_to(target)-a.distance_to(at)*.35>b.distance_to(target)-b.distance_to(at)*.35)
	return result

func drive(body:Body,mode:String,raw_target:Node,dt:float)->Variant:
	if body.has_meta(&"meadow_volume_query"):
		return world.volume_drive.drive(body,mode,raw_target,dt)
	return drive_land(body,mode,raw_target,dt)

func drive_land(body:Body,mode:String,raw_target:Node,dt:float)->Variant:
	var region:Dictionary=world.spatial.regions.get(body.location_id,{})
	if region.get("stair_runs",[]).is_empty() and region.get("ramp_runs",[]).is_empty() and region.get("basins",[]).is_empty():
		_clear(body)
		return null # Legacy flat scenes retain their ordinary AI.
	var target:=raw_target as Body
	if not is_instance_valid(target) or target.stowed or target.is_attached() or target.location_id!=body.location_id:
		_clear(body)
		return Vector2.ZERO
	if not body.motion.grounded or body.is_attached() or body.is_squeezed() or body.has_meta(&"temporal_discrete"):
		_clear(body)
		return Vector2.ZERO
	if not target.motion.grounded and mode!="FLEE":
		_clear(body)
		return Vector2.ZERO
	var at:=_at(body)
	var goal:=_at(target)
	var gap:=_gap(body,target,mode)
	var connected:=absf(at.z-goal.z)<.1
	if not connected and body.position.distance_to(target.position)<=gap+3.:
		var trace:=body.motion._ramp_trace(body.position,target.position,body.surfaces)
		connected=not trace.is_empty() and float(trace.fraction)>=1.-Body.ElevationMotion.EPSILON and absf(float(trace.height)-goal.z)<.002
	if mode!="FLEE" and connected and body.position.distance_to(target.position)<=gap+3.:
		_clear(body)
		return Vector2.ZERO
	if mode=="FLEE" and at.distance_to(goal)>=float(body.get_parameter("sense_range"))*body.brain.PIXELS_PER_UNIT*.9:
		_clear(body)
		return Vector2.ZERO
	var row:Dictionary=body.get_meta(CACHE,{})
	if row.is_empty() or row.mode!=mode or row.id!=target.entity_id or row.location!=body.location_id or absf(float(row.goal.z)-goal.z)>.1 or row.goal.distance_to(goal)>RETARGET or row.last.distance_to(at)>RETARGET or not is_equal_approx(float(row.size),body.body_size) or not is_equal_approx(float(row.head),body.body_height()) or not is_equal_approx(float(row.gap),gap):
		row={"mode":mode,"id":target.entity_id,"location":body.location_id,"goal":goal,"size":body.body_size,"head":body.body_height(),"gap":gap,"path":[],"last":at,"stall":0.,"retry":0.,"attempt":0}
		body.set_meta(CACHE,row)
	row.retry=maxf(0.,float(row.retry)-dt)
	if not row.path.is_empty():
		var previous:Vector3=row.last
		row.stall=float(row.stall)+dt if at.distance_to(previous)<maxf(.015,dt*1.5) else maxf(0.,float(row.stall)-dt*2.)
		if float(row.stall)>STALL:
			row.path.clear()
			row.retry=REPLAN
			row.stall=0.
	row.last=at
	while not row.path.is_empty() and body.position.distance_to(Vector2(row.path[0].x,row.path[0].y))<Route.ARRIVAL:
		if not Route.arrived(body,row.path[0]):
			if Body.ElevationMotion.ramp_at(body.position,body.motion.elevation,body.surfaces)!=null:break
			row.path.clear()
			row.retry=REPLAN
			break
		row.path.pop_front()
		if row.path.is_empty():
			row.attempt=0
			row.retry=REPLAN
	if row.path.is_empty():
		if float(row.retry)<=0. and world.autonomous_routes.claim_plan():
			var nav:=Nav.new()
			if nav.setup(world,body,body.location_id):
				var candidates:=_candidates(nav,body,goal,mode,gap,_gap(body,target,"CHASE"))
				if not candidates.is_empty():
					var i:=int(row.attempt)%candidates.size()
					row.path.assign(nav.plan(at,candidates[i]))
					row.attempt=(i+1)%candidates.size()
					if not row.path.is_empty():row.attempt=0
			if row.path.is_empty():row.retry=REPLAN if int(row.attempt)>0 else 1.5
		if row.path.is_empty():return Vector2.ZERO
	var next:Vector3=row.path[0]
	var offset:=Vector2(next.x,next.y)-body.position
	var stride:=Body.WALK_SPEED*dt*body.movement_multiplier()*body._load_factor()
	return offset.limit_length(stride)/stride if stride>0. else Vector2.ZERO
