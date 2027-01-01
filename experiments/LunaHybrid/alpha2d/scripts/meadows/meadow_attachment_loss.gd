extends RefCounted
## F6 carrier loss. An actual break of a physical attachment is not a
## free address teleport. Keep the genuine seat height and velocity and
## a separately validated dry recovery point whenever the body can fall.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")

# Called synchronously before the original graph is detached. During
# profile replacement/scene destruction, clear only the old graph.
static func release(passenger:Body,carrier:Body,reason:String,view:Node)->bool:
	if not is_instance_valid(passenger) or not is_instance_valid(carrier) or not is_instance_valid(view):return false
	if passenger._carrier!=carrier or carrier._rider!=passenger:return false
	if _discarding(view,passenger):
		passenger._detach_from_carrier()
		return true
	var point:=passenger.position
	var feet:=passenger.motion.elevation
	var vertical:=passenger.motion.vertical_speed
	var planar:=carrier.velocity.limit_length(Body.MAX_IMPULSE_SPEED)
	var location:=carrier.location_id
	if view._entity_location(point)!=location or not view.spatial.regions.has(location):return false

	# A deleted body is going away; a dead body remains in its death
	# visual/lifecycle. Clear the latter's physical footprint laterally
	# without requiring a nearby dry landing at this airborne height.
	var minimum:=passenger.foot_radius()+carrier.foot_radius()+2.
	var distances:Array[float]=[maxf(Body.DISMOUNT_DISTANCE,minimum)]
	if minimum<distances[0]-.01:distances.append(minimum)
	var candidates:Array[Vector2]=[]
	if reason=="REMOVAL":candidates.append(point)
	for distance:float in distances:
		for axis:Vector2 in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2(1.,1.).normalized(),Vector2(-1.,1.).normalized(),Vector2(1.,-1.).normalized(),Vector2(-1.,-1.).normalized()]:
			candidates.append(point+axis*distance)
	var departure:=Vector2.INF
	for candidate:Vector2 in candidates:
		if not _physical_volume(view,passenger,carrier,candidate,feet,location,reason=="REMOVAL"):continue
		if candidate!=point and not passenger._clear_step(candidate,feet,carrier if carrier.is_inside_tree() else null):continue
		departure=candidate
		break
	var near:=departure if departure.is_finite() else point
	var reserve:=_reserve(view,passenger,carrier,near,feet,location)
	if not reserve.is_finite():return false
	# If no nearby physical exit exists, use a real free dry recovery point
	# as the last resort. Never substitute a stale/occupied anchor blindly.
	var recovered:=not departure.is_finite()
	if recovered:
		var filter:=func(p:Vector2)->bool:return _reserve_valid(view,passenger,Vector3(p.x,p.y,reserve.z),location)
		var safe:Vector3=view.utility_artifacts.portals._find_return(passenger,reserve,location,filter)
		if safe.is_finite() and _reserve_valid(view,passenger,safe,location):
			reserve=safe
			departure=Vector2(safe.x,safe.y)
		elif _physical_volume(view,passenger,carrier,point,feet,location,reason=="REMOVAL"):
			# Completely crowded exits are not permission to teleport to
			# an occupied floor. Fall from the legal seat instead.
			departure=point
			recovered=false
		else:return false
	passenger._detach_from_carrier()
	passenger.position=departure
	passenger.location_id=location
	passenger.motion.reset_on_surface(Vector2(reserve.x,reserve.y),reserve.z)
	passenger.motion.landing_contact=Vector3.INF
	passenger.emergency_anchor=reserve
	passenger.direction=Vector2.ZERO
	passenger.thrust_requested=false
	passenger.swim_intent=0.
	passenger.autonomous_destination=Vector2.INF
	if recovered:
		passenger.velocity=Vector2.ZERO
		passenger._impulse_velocity=Vector2.ZERO
		passenger.recoveries+=1
	else:
		passenger.motion.elevation=feet
		passenger.motion.vertical_speed=vertical
		passenger.motion.grounded=false
		passenger.velocity=planar
		passenger._impulse_velocity=planar
	view.sync_location_recovery(passenger)
	view.directed_routes._clear(passenger)
	view.utility_artifacts.portals.forget_traveler(passenger)
	passenger._sync_projection()
	if passenger==view.actor:
		view.swim_control.clear()
		view._attachment_progress=1.
		view.fire.cancel_windup()
		view._clear_target_preview()
		view.reset_player_travel_trace()
		view.utility_artifacts.rewind_motion.discard_interval()
		if is_instance_valid(view.click_walk):view.click_walk.cancel()
	return true

static func _discarding(view:Node,body:Body)->bool:
	if view.replacing_entities or not view.is_inside_tree() or not body.is_inside_tree() or body.is_queued_for_deletion() or view.entities.get_entity(body.entity_id)!=body:return true
	var at:Node=view
	while is_instance_valid(at):
		if at.is_queued_for_deletion():return true
		at=at.get_parent()
	return false

static func _physical_volume(view:Node,body:Body,carrier:Body,point:Vector2,feet:float,location:String,removing:bool)->bool:
	if not point.is_finite() or not is_finite(feet) or feet<Body.RECOVERY_HEIGHT or view._entity_location(point)!=location:return false
	if not view.native_perimeter_clear(point,feet,body.foot_radius(),false) or not body.fits_motion_walls_at(point,feet):return false
	var region:Dictionary=view.spatial.regions[location]
	if feet<-.01 and view.spatial.contains(point) and not region.get("basins",[]).is_empty():
		var in_water:=false
		for basin:Dictionary in region.basins:
			if basin.bounds.has_point(point) and feet>=float(basin.bottom)-.01:in_water=true;break
		if not in_water:return false
	for id:String in view.entities.list_ids():
		var other:=view.entities.get_entity(id) as Body
		if not is_instance_valid(other) or other==body or (other==carrier and removing) or other.stowed or other.ghost_phased:continue
		if feet<other.motion.elevation+other.body_height() and other.motion.elevation<feet+body.body_height() and point.distance_to(other.position)<other.foot_radius()+body.foot_radius():return false
	return true

# Permanent dry recovery anchor: distinct from the actual falling body.
# It may be occupied later; actual fallback above searches again.
static func _reserve_valid(view:Node,body:Body,anchor:Vector3,location:String)->bool:
	if not anchor.is_finite():return false
	var p:=Vector2(anchor.x,anchor.y)
	return view._entity_location(p)==location and view.native_perimeter_clear(p,anchor.z,body.foot_radius(),true) and body.motion._has_support(p,anchor.z,view._decks,true) and body.motion._has_support(p,anchor.z,body.surfaces,true) and body._is_dry(p,anchor.z) and body.fits_walls_at(p,anchor.z,body.foot_radius())

static func _reserve(view:Node,body:Body,carrier:Body,near:Vector2,feet:float,location:String)->Vector3:
	var best:=Vector3.INF
	for deck:Dictionary in view._decks:
		if not Body.ElevationMotion.surface_contains(deck,near):continue
		var h:=Body.ElevationMotion.surface_height(deck,near)
		if h>feet+.01 or (best.is_finite() and h<=best.z):continue
		var anchor:=Vector3(near.x,near.y,h)
		if _reserve_valid(view,body,anchor,location):best=anchor
	if best.is_finite():return best
	# The carrier's more recent dry step is often better than the old
	# passenger boarding point, especially over a deep basin.
	for anchor:Vector3 in [Vector3(carrier.motion._safe_position.x,carrier.motion._safe_position.y,carrier.motion._safe_elevation),Vector3(body.motion._safe_position.x,body.motion._safe_position.y,body.motion._safe_elevation),carrier.emergency_anchor,body.emergency_anchor]:
		if _reserve_valid(view,body,anchor,location):return anchor
	var entry:Dictionary=view.spatial.resolve_entry(view.route,location,view.access.avatar_access_level)
	if not entry.get("ok",false):return Vector3.INF
	var p:Vector2=entry.position
	var start:=Vector3(p.x,p.y,entry.height)
	if _reserve_valid(view,body,start,location):return start
	var anchor:Vector3=view.utility_artifacts.portals._find_return(body,start,location)
	return anchor if _reserve_valid(view,body,anchor,location) else Vector3.INF
