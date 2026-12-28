extends RefCounted
## A short name resolves only when it identifies one registered character.
## Visibility, distance and temporary storage never break a tie between IDs.
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Fall = preload("res://scripts/meadows/meadow_knockdown.gd")

static func resolve(view:Node, token:String, allow_remote:=false) -> Body:
	var result:Body
	for id:String in view.entities.list_ids():
		var body:=view.entities.get_entity(id) as Body
		if not is_instance_valid(body) or body.record==null:continue
		if body==view.actor:
			if token!="LUNA" and token!=id.to_upper():continue
		elif body.record.category in ["fox","turtle"]:
			if token!=id.to_upper() and token!=body.record.category.to_upper():continue
		else:continue
		if result!=null:return null
		result=body
	if not available(view,result,allow_remote):return null
	return result

static func available(view:Node, body:Body, allow_remote:=false)->bool:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree():return false
	if view.entities.get_entity(body.entity_id)!=body or body.stowed or body.is_attached() or body.has_passenger():return false
	if not body.get_parameter("alive") or not body.motion.grounded or body.ghost_phased or body.vortex_captured:return false
	if body.sink_remaining>0 or body.magic_stasis_remaining>0 or body.world_motion_scale<=0 or Fall.active(body):return false
	if body.has_meta(&"temporal_discrete") or body.has_meta(&"antimemetic_fixed"):return false
	var location:=body.get_world_location_id()
	if location.is_empty() or location!=view._entity_location(body.position):return false
	if not allow_remote:return location==view.actor.get_world_location_id()
	# Only the two (or future loaded) ordinary regions in the physical
	# coordinate plane. A stowed/special body is never a remote anchor.
	return view.spatial.resolve_entry(view.route,location,view.access.avatar_access_level).get("ok",false) and view.spatial.contains(body.position)

static func move_near(view:Node, source:Body, destination:Body)->bool:
	if source==destination or not available(view,source,true) or not available(view,destination,true):return false
	var portals=view.utility_artifacts.portals
	if portals.takes_input() or not view._profile_quiet() or view.luna_door.in_room:return false
	var height:=destination.motion.elevation
	var location:=destination.get_world_location_id()
	var radius:=source.foot_radius()+destination.foot_radius()
	# Prefer clearance from wandering bodies, including unseen ones. In a
	# cramped area the normal physical footprint remains the hard limit.
	for clearance:float in [18.0,0.0]:
		for extra:float in [18.0,36.0,56.0]:
			for i in 16:
				var angle:=PI*(i%2)+TAU*floori(i*.5)/16.0
				var point:=destination.position+Vector2.from_angle(angle)*(radius+extra)
				var landing_height:=height
				var ramp:Variant=Body.ElevationMotion.ramp_at(destination.position,height,destination.surfaces)
				if ramp!=null and Body.ElevationMotion.surface_contains(ramp,point):landing_height=Body.ElevationMotion.surface_height(ramp,point)
				if not portals._arrival_safe(source,point,landing_height,1.0,clearance,location,true):continue
				if not destination._clear_step(point,height,source):continue
				return _place(view,source,point,landing_height,location,true)
	return false

# A map pin is not a throw: distance and line of sight to the old
# position are irrelevant, but the target must be an exact free dry support
# in the same registered ordinary location, not a guessed secret address.
static func move_to_map_point(view:Node,source:Body,point:Vector2)->bool:
	if source!=view.actor or not available(view,source) or not view._profile_quiet():return false
	if not view.can_pick_advanced() or view.window_limit or not point.is_finite():return false
	var portals=view.utility_artifacts.portals
	var height:float=view.spatial.top_height(point)
	if not portals._arrival_safe(source,point,height,1.0,0.0,"",true):return false
	return _place(view,source,point,height,"",true)

# Exact authored address, rather than a nearby body or a map pin.
# Only currently materialized dry world geometry can receive a body; the
# isolated door pocket and future metaworld cannot be fabricated by typing.
static func move_to_address(view:Node,source:Body,address:String,entry:="entry")->bool:
	if not available(view,source,true) or not view._profile_quiet():return false
	if view.utility_artifacts.portals.takes_input() or view.luna_door.in_room:return false
	var result:Dictionary=view.spatial.resolve_entry(view.route,address,view.access.avatar_access_level,entry)
	if not result.get("ok",false):return false
	var point:Vector2=result.position
	if not point.is_finite() or not view.spatial.contains(point) or view._entity_location(point)!=address:return false
	var height:float=result.height
	if not view.utility_artifacts.portals._arrival_safe(source,point,height,1.0,0.0,address,true):return false
	return _place(view,source,point,height,address,true)

# An absent player's Luna may walk through an actual authored threshold,
# including new regions and elevated gates. This is NOT a free address
# teleport: the autonomous controller must authorize this exact live gate.
static func cross_autonomous_gate(view:Node,source:Body,door:String)->bool:
	if source!=view.actor or not available(view,source,true):return false
	if not view.utility_artifacts.time_forward.can_cross_gate(door):return false
	if not view._profile_quiet(false,false,false,true) or view.luna_door.in_room or view.utility_artifacts.portals.takes_input():return false
	var gate:Dictionary=view.spatial.gate_by_id(source.location_id,door)
	if gate.is_empty() or gate.get("forward","BLOCKED") not in ["PUBLIC","LIGHT_SECRET"]:return false
	if not is_equal_approx(source.motion.walk_height(source.position,gate.point,source.surfaces),float(gate.height)) or not source._clear_step(gate.point,source.motion.elevation):return false
	var destination:Dictionary=view.route.resolve_door(door,view.access.avatar_access_level,gate.entry)
	if not destination.get("ok",false):return false
	var entry:Dictionary=view.spatial.resolve_entry(view.route,destination.address,view.access.avatar_access_level,gate.entry)
	if not entry.get("ok",false) or not view.utility_artifacts.portals._arrival_safe(source,entry.position,entry.height,1.0,4.0,destination.address):return false
	var was_locked:bool=view.utility_artifacts.camera_locked
	view.utility_artifacts.camera_locked=false
	if _place(view,source,entry.position,entry.height,destination.address):return true
	view.utility_artifacts.camera_locked=was_locked
	return false


static func _place(view:Node,source:Body,point:Vector2,height:float,destination_location:="",allow_compression:=false)->bool:
	var head:=source.placement_headroom(point,height,source.body_size,allow_compression)
	if not is_finite(head) or not source.motion.start_on_safe_support(point,height,source.surfaces):return false
	var previous:=source.location_id
	view.utility_artifacts.portals.forget_traveler(source)
	source.position=point
	if not destination_location.is_empty():source.location_id=destination_location
	source.velocity=Vector2.ZERO
	source._impulse_velocity=Vector2.ZERO
	source.direction=Vector2.ZERO
	source.autonomous_destination=Vector2.INF
	source.apply_placement_headroom(head)
	source._sync_projection()
	if not destination_location.is_empty():
		view.sync_location_recovery(source)
	if source==view.actor:
		view.reset_player_travel_trace()
		if not destination_location.is_empty():
			view.utility_artifacts.rewind_motion.discard_interval()
			if is_instance_valid(view.click_walk):view.click_walk.cancel()
		if previous!=source.location_id:
			if not view.duplication_lake.inside():view.duplication_lake._leave_camera()
			view.reset_camera_for_location()
		else:view._update_camera()
	return true
