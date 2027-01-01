extends RefCounted
## F6 amphibious routing: compose ordinary dry and contained-water graphs
## through checked physical bank lanes. The cached legs are instructions
## to the same integrator, never position writes or temporary supports.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Ground=preload("res://alpha2d/scripts/meadows/meadow_multilevel_navigation.gd")
const Volume=preload("res://alpha2d/scripts/meadows/meadow_volume_navigation.gd")
const Route=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
const CACHE:=&"meadow_shore_drive"
const EXACT:=&"meadow_shore_exact_goal"
const RETARGET:=26.
const RETRY:=.65
const STALL:=1.5
const MAX_LANES:=12
const MAX_GOALS:=6
var world:Node
# Diagnostic, derived and intentionally not part of the world profile.
var max_plan_usec:=0
var max_plan_from:=Vector3.INF
var max_plan_goal:=Vector3.INF
var plan_count:=0

func setup(owner:Node)->void:world=owner

func active(body:Body)->bool:return body.has_meta(CACHE)
func release(body:Body)->void:
	if not active(body):return
	body.remove_meta(CACHE)
	body.swim_intent=0.
	body.thrust_requested=false

func contains_basins(body:Body)->bool:
	return world!=null and not world.spatial.regions.get(body.location_id,{}).get("basins",[]).is_empty()

# A body already standing on a genuine upper deck is dry even when its
# XY overlaps a basin. A brief airborne splash at the lip keeps its
# existing route rather than inventing a medium change from the camera.
func basin_of(body:Body)->Variant:
	var water=body._current_water()
	if water!=null and water.deep_basin:return water
	if body.motion.grounded:return null
	for volume in body.water_volumes:
		if volume.deep_basin and volume.bounds.has_point(body.position) and body.motion.elevation<=volume.surface+8. and body.motion.elevation>=volume.bottom-.01:return volume
	return null

func can_cross(body:Body)->bool:
	if not contains_basins(body) or not body.can_swim() or body.is_attached() or body.is_squeezed():return false
	if body.has_rider() and body._rider.has_method("accepts_player_input") and body._rider.accepts_player_input():return false
	# Both fully wet and almost dry must have a physical controllable
	# stroke. This does not grant lift after losing the water or module.
	var gravity:float=Body.GRAVITY*body.gravity_scale*body.world_gravity_multiplier
	var buoyancy:=minf(Body.GRAVITY*body._buoyancy/body._total_mass(),Body.MAX_WATER_LIFT)
	var authority:=Body.SWIM_ACCELERATION*body._load_factor()-20.
	return maxf(absf(gravity),absf(buoyancy-gravity))<authority

# At the actual rim a circle may still be supported by dry terrain
# with its center just inside water. It is not yet a full volume node.
# A short genuine lane move resumes a route interrupted at that contact.
func rim_contact(body:Body)->Variant:
	var water=body._current_water()
	if water==null or not water.deep_basin or not body.motion.grounded or absf(body.motion.elevation)>.01:return null
	return water if not water.bounds.grow(-body.group_foot_radius()+.15).has_point(body.position) else null

func needs_route(body:Body,target:Body,mode:String)->bool:
	if not can_cross(body):return false
	if active(body) or rim_contact(body)!=null:return true
	var src=basin_of(body)
	var dst=basin_of(target)
	if mode=="FLEE":return src!=null and src!=dst
	return src!=dst and (src!=null or dst!=null)

func _xyz(p:Vector2,h:=0.)->Vector3:return Vector3(p.x,p.y,h)
func _xy(p:Vector3)->Vector2:return Vector2(p.x,p.y)

func _lane_options(body:Body,water:Variant,wet:Volume,dry:Ground,near:Vector2,far:Vector2,location:="")->Array[Dictionary]:
	var options:Array[Dictionary]=[]
	var spec:Dictionary={}
	for basin:Dictionary in world.spatial.regions[body.location_id if location.is_empty() else location].basins:
		if basin.bounds==water.bounds:spec=basin;break
	if spec.is_empty():return options
	var radius:=body.group_foot_radius()
	# Stay fully inside the volume at a valid controllable depth instead
	# of treating a projected shoreline pixel as a physical waypoint.
	if wet.low+2.>=wet.high-2.:return options
	var level:=clampf(-8.,wet.low+2.,wet.high-2.)
	var ordered:Array=spec.exits.duplicate()
	ordered.sort_custom(func(a,b):return near.distance_to(a)+far.distance_to(a)<near.distance_to(b)+far.distance_to(b))
	for original:Vector2 in ordered:
		var edge:Vector2=original.clamp(water.bounds.position,water.bounds.end)
		var normal:=edge.direction_to(original)
		if normal.is_zero_approx():continue
		var inside:=edge-normal*(radius+6.)
		var outside:=edge+normal*maxf(22.,maxf(radius+8.,body.motion.safe_margin+3.))
		if not dry._safe(outside,0.) or not wet.point_clear(_xyz(inside,level)):continue
		# The same exact swept finite-solid test as volume navigation
		# proves the entire straight bank lane, not repeated point samples.
		# It uses the group's full height and the actual water bounds.
		if not wet._volumes_clear(_xyz(inside),_xyz(outside),radius):continue
		options.append({"inside":_xyz(inside,level),"outside":_xyz(outside),"water":water,"cost":near.distance_to(inside)+far.distance_to(outside)})
		if options.size()>=MAX_LANES:break
	options.sort_custom(func(a,b):return float(a.cost)<float(b.cost))
	return options.slice(0,MAX_LANES)

# A partly supported animal cannot be planned from an imaginary fully
# submerged node. Use only a nearby validated shoreline lane and let
# the actual rim collision decide when its feet leave support.
func _rim_plan(body:Body,destination:Variant)->Array[Dictionary]:
	var water=rim_contact(body)
	var result:Array[Dictionary]=[]
	if water==null:return result
	var dry:=Ground.new()
	var wet:=Volume.new()
	if not dry.setup(world,body,body.location_id) or not wet.setup(world,body,"SWIM",water):return result
	for lane:Dictionary in _lane_options(body,water,wet,dry,body.position,body.position):
		var entering:bool=destination==water
		var point:Vector3=lane.inside if entering else lane.outside
		if body.position.distance_to(_xy(point))>64.:continue
		var clear:=true
		for i in 12:
			if not Body.clears_walls(body.position.lerp(_xy(point),float(i)/11.),body.motion.elevation,body.group_foot_radius(),body.walls,body.group_height()):
				clear=false;break
		if not clear:continue
		result.append({"kind":"ENTER" if entering else "EXIT","point":point,"water":water})
		break
	return result

func _append_steps(out:Array[Dictionary],path:Array[Vector3],kind:String,water:Variant=null)->void:
	for point in path:out.append({"kind":kind,"point":point,"water":water})

# One bounded composite search per shared planner claim. Candidates are
# ranked by actual endpoints. A failed lane/endpoint rotates on retry,
# rather than flooding a frame with independent A* requests.
# Classify an actual authored XYZ point by water, not the current
# location of the body that will eventually travel there.
func water_at(body:Body,point:Vector3)->Variant:
	for water in body.water_volumes:
		if water.deep_basin and water.bounds.has_point(_xy(point)) and point.z>=water.bottom-.01 and point.z<water.surface-.01:return water
	return null

func _plan(body:Body,target:Body,mode:String,gap:float,attempt:int)->Array[Dictionary]:
	var src=basin_of(body)
	var dst=basin_of(target) if mode!="FLEE" else null
	if rim_contact(body)!=null:return _rim_plan(body,dst)
	if src==dst or (src==null and not body.motion.grounded) or (dst==null and mode!="FLEE" and not target.motion.grounded):return []
	return _plan_connection(body,Route.at(body),Route.at(target),src,dst,mode,gap,attempt,target,true)

func _plan_exact(body:Body,from:Vector3,to:Vector3,attempt:int,live:=true,location:="",passage:="")->Array[Dictionary]:
	return _plan_connection(body,from,to,water_at(body,from),water_at(body,to),"POINT",0.,attempt,null,live,location,passage)

func _plan_connection(body:Body,at:Vector3,to:Vector3,src:Variant,dst:Variant,mode:String,gap:float,attempt:int,target:Body,include_bodies:bool,location:="",passage:="")->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var scope:String=body.location_id if location.is_empty() else location
	var dry:=Ground.new()
	if not dry.setup(world,body,scope,include_bodies):return out
	if src==dst:
		if mode!="POINT":return out
		if src==null:
			_append_steps(out,dry.plan(at,to),"WALK")
		else:
			var same:=Volume.new()
			if same.setup(world,body,"SWIM",src,scope,passage):_append_steps(out,same.plan(at,to),"SWIM",src)
		return out
	var from_lanes:Array[Dictionary]=[]
	var to_lanes:Array[Dictionary]=[]
	var from_nav:=Volume.new()
	var dest_nav:=Volume.new()
	if src!=null:
		if not from_nav.setup(world,body,"SWIM",src,scope) or at.z<src.bottom-.01 or at.z>src.surface:return out
		from_lanes=_lane_options(body,src,from_nav,dry,_xy(at),_xy(to),scope)
	else:from_lanes=[{"outside":at,"cost":0.}]
	if dst!=null:
		if not dest_nav.setup(world,body,"SWIM",dst,scope,passage):return out
		to_lanes=_lane_options(body,dst,dest_nav,dry,_xy(to),_xy(at),scope)
	else:
		var goals:Array[Vector3]=[]
		if mode=="POINT":
			if dry._safe(_xy(to),to.z):goals.append(to)
		else:
			var minimum:float=world.directed_routes._gap(body,target,"CHASE")
			goals.assign(world.directed_routes._candidates(dry,body,to,mode,gap,minimum))
		for point:Vector3 in goals.slice(0,MAX_GOALS):
			to_lanes.append({"outside":point,"cost":0.})
	if from_lanes.is_empty() or to_lanes.is_empty():return out
	var pairs:Array[Dictionary]=[]
	for a:Dictionary in from_lanes:
		for b:Dictionary in to_lanes:
			var cost:float=a.cost*.45+b.cost*.45+a.outside.distance_to(b.outside)
			if mode=="FLEE":cost-=b.outside.distance_to(to)*1.5
			pairs.append({"from":a,"to":b,"cost":cost})
	pairs.sort_custom(func(a,b):return float(a.cost)<float(b.cost))
	var pair:Dictionary=pairs[attempt%pairs.size()]
	var a:Dictionary=pair.from
	var b:Dictionary=pair.to
	var dry_path:Array[Vector3]=[]
	if a.outside.is_equal_approx(b.outside):dry_path.append(b.outside)
	else:dry_path=dry.plan(a.outside,b.outside)
	if dry_path.is_empty():return out
	if src!=null:
		var wet_path:=from_nav.plan(at,a.inside)
		if wet_path.is_empty():return out
		_append_steps(out,wet_path,"SWIM",src)
		out.append({"kind":"EXIT","point":a.outside,"water":src})
	_append_steps(out,dry_path,"WALK")
	if dst!=null:
		# Prove the entry connects to the actual destination in that real
		# volume. Exact authored routes also execute that final wet leg;
		# social chases hand off to their moving-target volume controller.
		var goal:=to
		if mode!="POINT":
			var choices:Array[Vector3]=world.volume_drive._target_options(dest_nav,body,target,mode,gap)
			if choices.is_empty():return []
			goal=choices[floori(float(attempt)/float(pairs.size()))%mini(choices.size(),6)]
		var final_path:=dest_nav.plan(b.inside,goal)
		if final_path.is_empty():return []
		out.append({"kind":"ENTER","point":b.inside,"water":dst})
		if mode=="POINT":_append_steps(out,final_path,"SWIM",dst)
	return out

# Authoring uses static geometry and the actual standard form, not a
# temporary grant of SWIM or simulated teleport. Runtime mass/ability
# changes can still block a previously valid path.
func validate_points(body:Body,points:Array,location:="",passage:="")->bool:
	for i in range(1,points.size()):
		var first:Vector3=points[i-1]
		var second:Vector3=points[i]
		var found:=false
		for attempt in 8:
			if not _plan_exact(body,first,second,attempt,false,location,passage).is_empty():found=true;break
		if not found:return false
	return true

func exact_arrived(body:Body,point:Vector3)->bool:
	var water=water_at(body,point)
	if water!=null:return body._current_water()==water and world.volume_drive._arrived(body,point)
	return body._current_water()==null and Route.arrived(body,point)

func _done(body:Body,step:Dictionary)->bool:
	var p:Vector3=step.point
	if step.kind in ["WALK","EXIT"]:
		return Route.arrived(body,p) and body._current_water()==null
	if step.kind in ["SWIM","ENTER"]:
		return body._current_water()==step.water and world.volume_drive._arrived(body,p)
	return false

func _planar(body:Body,p:Vector2,dt:float,water:Variant=null)->Vector2:
	var speed:=Body.WALK_SPEED*body._load_factor()*body.movement_multiplier()
	var offset:=p-body.position
	if water!=null and body._current_water()==water:
		var fraction:float=water.submerged_fraction(body.position,body.motion.elevation,body.body_height())
		speed=lerpf(Body.WALK_SPEED,Body.SWIM_SPEED,fraction)*body._load_factor()*body.movement_multiplier()
		if speed<=.001:return Vector2.ZERO
		return ((offset.limit_length(speed*maxf(.001,dt))/maxf(.001,dt)-body._impulse_velocity)/speed).limit_length()
	var stride:=speed*dt
	return offset.limit_length(stride)/stride if stride>.001 else Vector2.ZERO

func _steer(body:Body,step:Dictionary,dt:float)->Vector2:
	var point:Vector3=step.point
	match str(step.kind):
		"WALK":
			body.swim_intent=0.
			body.thrust_requested=false
			if not body.motion.grounded:return Vector2.ZERO
			return _planar(body,_xy(point),dt)
		"SWIM":
			return world.volume_drive._steer(body,point,dt)
		"ENTER":
			body.thrust_requested=false
			if body._current_water()==step.water:
				# Cross the real rim even while settling to the first
				# submerged height. Waiting for depth on the supported
				# rim would prevent the actual entrance.
				world.volume_drive._hover(body,point.z,dt)
				return _planar(body,_xy(point),dt,step.water)
			body.swim_intent=0.
			return _planar(body,_xy(point),dt)
		"EXIT":
			# Native bank collision stops XY until the stroke actually
			# clears height zero. No snap to a dry point or fake stair.
			body.thrust_requested=false
			body.swim_intent=1. if body._current_water()==step.water else 0.
			return _planar(body,_xy(point),dt,step.water)
	return Vector2.ZERO

# Returns null only when the mixed leg is finished and the existing
# same-medium controller can take ownership again.
func drive(body:Body,target:Body,mode:String,gap:float,dt:float)->Variant:
	if not can_cross(body):
		release(body)
		return null
	var src=basin_of(body)
	var dst=basin_of(target)
	var rim=rim_contact(body)
	var goal:=Route.at(target)
	var at:=Route.at(body)
	var row:Dictionary=body.get_meta(CACHE,{})
	var transition:bool=not row.is_empty() and not row.path.is_empty() and row.path[0].kind in ["ENTER","EXIT"]
	var passenger:String=body._rider.entity_id if body.has_passenger() else ""
	var changed:bool=not row.is_empty() and (row.id!=target.entity_id or row.mode!=mode or row.location!=body.location_id or row.passenger!=passenger or not is_equal_approx(float(row.radius),body.group_foot_radius()) or not is_equal_approx(float(row.head),body.group_height()) or not is_equal_approx(float(row.gap),gap) or row.last.distance_to(at)>RETARGET or (not transition and (row.goal.distance_to(goal)>(80. if dst!=null and row.dst==dst else RETARGET) or row.dst!=dst)))
	if changed:
		release(body)
		row={}
	if row.is_empty():
		if rim==null and ((mode=="FLEE" and src==null) or (mode!="FLEE" and src==dst)):return null
		row={"mode":mode,"id":target.entity_id,"goal":goal,"dst":dst,"location":body.location_id,"passenger":passenger,"radius":body.group_foot_radius(),"head":body.group_height(),"gap":gap,"last":at,"stall":0.,"retry":0.,"attempt":0,"path":[]}
		body.set_meta(CACHE,row)
	if row.path.is_empty() and rim==null and ((mode=="FLEE" and src==null) or (mode!="FLEE" and src==dst)):
		release(body)
		return null
	return _progress(body,row,dt,func(attempt):return _plan(body,target,mode,gap,attempt))

# Exact authored goal ownership is derived from the existing leg/rest
# record. No extra save fields, stored route or fictitious target Entity.
func drive_exact(body:Body,point:Vector3,dt:float)->Vector2:
	if not can_cross(body):
		release(body)
		return Vector2.ZERO
	if exact_arrived(body,point):
		release(body)
		if water_at(body,point)!=null:return world.volume_drive._steer(body,point,dt)
		return Vector2.ZERO
	var at:=Route.at(body)
	var row:Dictionary=body.get_meta(CACHE,{})
	var passenger:String=body._rider.entity_id if body.has_passenger() else ""
	if row.is_empty() or row.get("mode")!="POINT" or row.goal!=point or row.location!=body.location_id or row.passenger!=passenger or not is_equal_approx(float(row.radius),body.group_foot_radius()) or not is_equal_approx(float(row.head),body.group_height()) or row.last.distance_to(at)>RETARGET:
		release(body)
		row={"mode":"POINT","id":"","goal":point,"dst":water_at(body,point),"location":body.location_id,"passenger":passenger,"radius":body.group_foot_radius(),"head":body.group_height(),"gap":0.,"last":at,"stall":0.,"retry":0.,"attempt":0,"path":[]}
		body.set_meta(CACHE,row)
	# If above the wet lip, the native fall must finish before searching.
	var journey:=Route.journey_step(body,world.spatial.population.get(body.entity_id,{}))
	var passage:String=journey.get("passage","") if journey.get("point")==point else ""
	var result:Variant=_progress(body,row,dt,func(attempt):return _rim_plan(body,water_at(body,point)) if rim_contact(body)!=null else _plan_exact(body,Route.at(body),point,attempt,true,"",passage))
	return result if result is Vector2 else Vector2.ZERO

func _progress(body:Body,row:Dictionary,dt:float,plan:Callable)->Variant:
	var at:=Route.at(body)
	row.retry=maxf(0.,float(row.retry)-dt)
	if not row.path.is_empty():
		row.stall=float(row.stall)+dt if at.distance_to(row.last)<maxf(.018,dt*1.5) else maxf(0.,float(row.stall)-dt*2.)
		if float(row.stall)>STALL:
			row.path.clear()
			row.stall=0.
			row.retry=RETRY
	row.last=at
	while not row.path.is_empty() and _done(body,row.path[0]):
		row.path.pop_front()
		row.stall=0.
		if row.path.is_empty():
			release(body)
			return null
	if row.path.is_empty():
		if float(row.retry)<=0. and world.autonomous_routes.claim_plan():
			var started:=Time.get_ticks_usec()
			row.path.assign(plan.call(int(row.attempt)))
			var elapsed:=Time.get_ticks_usec()-started
			if elapsed>max_plan_usec:
				max_plan_usec=elapsed
				max_plan_from=Route.at(body)
				max_plan_goal=row.goal
			plan_count+=1
			row.attempt=int(row.attempt)+1
			row.retry=RETRY
		if row.path.is_empty():
			if body._current_water()!=null and body._current_water().deep_basin:world.volume_drive._hover(body,at.z,dt)
			else:body.swim_intent=0.
			return Vector2.ZERO
	return _steer(body,row.path[0],dt)
