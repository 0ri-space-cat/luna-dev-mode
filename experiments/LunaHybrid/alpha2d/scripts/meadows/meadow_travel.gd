extends RefCounted
## A short name resolves only when it identifies one registered character.
## Visibility, distance and temporary storage never break a tie between IDs.
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Fall = preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")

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
	if view.passenger_routes.is_internal(address):return false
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
	if gate.is_empty() or gate.get("forward","BLOCKED") not in ["PUBLIC","LIGHT_SECRET"] or not view.blind_passages.gate_allowed(door):return false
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
	view.module_runtime.release_contacts(source,"TRAVEL")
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
		if previous!=source.location_id:
			if not view.duplication_lake.inside():view.duplication_lake._leave_camera()
			view.reset_camera_for_location()
		else:view.settle_travel_camera()
		view.blind_passages.observe()
	return true

# Physical arrivals of an already attached pair are a different operation
# from a terminal TP or a portal's ratio transaction. The mounted player
# drives the actual carrier; a carried object is not a second controller.
static func physical_root(view:Node, subject:Body)->Body:
	if not is_instance_valid(subject) or not subject.get_parameter("alive") or not subject.accepts_player_input() or subject.stowed:return null
	if subject.is_attached() and not subject.is_riding():return null
	var root:Body=subject._carrier if subject.is_riding() else subject
	if not is_instance_valid(root) or not root.motion.grounded or root.is_attached() or not root._can_act() or root.world_motion_scale<=0. or Fall.active(root):return null
	var group:=root.map_travelers()
	if subject not in group or root.location_id!=view._entity_location(root.position) or not view.spatial.contains(root.position):return null
	for member:Body in group:
		if view.entities.get_entity(member.entity_id)!=member or member.location_id!=root.location_id or member.is_queued_for_deletion() or member.stowed or member.ghost_phased or member.vortex_captured or member.sink_remaining>0. or member.magic_stasis_remaining>0. or member.is_squeezed() or member.has_meta(&"temporal_discrete"):return null
		if member!=root and (member._carrier!=root or not member.position.is_equal_approx(root.position)):return null
	return root

# Validate the actual two bodies separately at the destination, never an
# oversized synthetic circle or a staged detachment. Recovery is a real
# dry floor point for each member (not the passenger's floating seat).
static func group_arrival(view:Node,root:Body,point:Vector2,height:float,location:String)->Dictionary:
	if not point.is_finite() or not is_finite(height) or not view.spatial.contains(point) or view._entity_location(point)!=location or not view.route.locations.has(location):return {}
	if int(view.route.locations[location].access)>view.access.avatar_access_level:return {}
	if not root.motion._has_support(point,height,view._decks,true) or not root.motion._has_support(point,height,root.surfaces,true) or not root._is_dry(point,height):return {}
	var group:=root.map_travelers()
	var anchors:Dictionary={}
	for member:Body in group:
		var feet:=height if member==root else height+root._attachment_height(member._carried)
		if not is_finite(member.placement_headroom(point,feet,member.body_size,false)) or not view.native_perimeter_clear(point,feet,member.foot_radius(),true):return {}
		if member!=root and not root.attachment_space_at(member,member._carried,point,height):return {}
		for id:String in view.entities.list_ids():
			var other:=view.entities.get_entity(id) as Body
			if not is_instance_valid(other) or other in group or other.stowed or other.ghost_phased:continue
			if feet<other.motion.elevation+other.body_height() and other.motion.elevation<feet+member.body_height() and other.position.distance_to(point)<other.foot_radius()+member.foot_radius():return {}
		# The carrier can stand here even if a very wide passenger would
		# need a different safe release point after loss of the carrier.
		var anchor:=Vector3(point.x,point.y,height)
		if not member.motion._has_support(point,height,view._decks,true) or not member.motion._has_support(point,height,member.surfaces,true) or not member._is_dry(point,height) or not member.fits_walls_at(point,height,member.foot_radius()) or not view.native_perimeter_clear(point,height,member.foot_radius(),true):
			if member==root:return {}
			anchor=view.utility_artifacts.portals._find_return(member,anchor,location)
			if not anchor.is_finite():return {}
			var fallback:=Vector2(anchor.x,anchor.y)
			if not member.motion._has_support(fallback,anchor.z,member.surfaces,true) or not view.native_perimeter_clear(fallback,anchor.z,member.foot_radius(),true):return {}
		anchors[member]=anchor
	return anchors

static func place_group(view:Node,root:Body,point:Vector2,height:float,location:String)->bool:
	var anchors:=group_arrival(view,root,point,height,location)
	if anchors.is_empty():return false
	var group:=root.map_travelers()
	var previous:=root.location_id
	# All validation is complete before either physical ID is moved.
	root.position=point
	root.motion.reset_on_surface(point,height)
	for member:Body in group:
		var anchor:Vector3=anchors[member]
		member.location_id=location
		member.motion._safe_position=Vector2(anchor.x,anchor.y)
		member.motion._safe_elevation=anchor.z
		member.motion.landing_contact=Vector3.INF
		member.emergency_anchor=anchor
		member.direction=Vector2.ZERO
		member.velocity=Vector2.ZERO
		member._impulse_velocity=Vector2.ZERO
		member.autonomous_destination=Vector2.INF
		member.thrust_requested=false
		member.swim_intent=0.
		view.utility_artifacts.portals.forget_traveler(member)
		view.directed_routes._clear(member)
	root._update_rider_position()
	for member:Body in group:
		view.sync_location_recovery(member)
		member._sync_projection()
	# A contact release signal is only sent after all physical members
	# have been committed; no observer sees half of a grouped transfer.
	for member:Body in group:view.module_runtime.release_contacts(member,"TRAVEL")
	if view.actor in group:
		view._attachment_progress=1.
		view.fire.cancel_windup()
		view._clear_target_preview()
		view._cancel_pointer_gesture()
		view.reset_player_travel_trace()
		view.utility_artifacts.rewind_motion.discard_interval()
		if previous!=location:
			if not view.duplication_lake.inside():view.duplication_lake._leave_camera()
			view.reset_camera_for_location()
		else:view.settle_travel_camera()
		view.blind_passages.observe()
	return true

# Ordinary E threshold for a real carried or mounted player. Direct
# address commands and portal sizing keep their existing separate rules.
static func use_attached_gate(view:Node, required_door:="")->bool:
	var player:Body=view.actor
	if not view._can_use_scene_controls(true) or view.hud.bag_open or not view._drag_id.is_empty() or not view._profile_quiet() or view.luna_door.in_room:return false
	var root:=physical_root(view,player)
	if not is_instance_valid(root) or not root.has_passenger():return false
	var height:=root.motion.elevation
	var gate:Dictionary=view.spatial.gate_near(root.location_id,root.position,85.,height)
	if not required_door.is_empty():
		gate=view.spatial.gate_by_id(root.location_id,required_door)
	elif gate.is_empty() and not view.spatial.regions.get(root.location_id,{}).get("ramps",[]).is_empty():
		var best:=85.
		for candidate:Dictionary in view.spatial.gates_for(root.location_id):
			var gap:=root.position.distance_to(candidate.point)
			if gap<best and is_equal_approx(root.motion.walk_height(root.position,candidate.point,root.surfaces),float(candidate.height)):
				gate=candidate
				best=gap
	if gate.is_empty() or root.position.distance_to(gate.point)>85. or not is_equal_approx(root.motion.walk_height(root.position,gate.point,root.surfaces),float(gate.height)):return false
	if not view.blind_passages.gate_allowed(gate.door):return false
	var rider:Body=root._rider
	if not root._clear_step(gate.point,height,rider) or not rider._clear_step(gate.point,rider.motion.elevation,root) or not root.attachment_space_at(rider,rider._carried,gate.point,float(gate.height)):return false
	var destination:Dictionary=view.route.resolve_door(gate.door,view.access.avatar_access_level,gate.entry)
	if not destination.get("ok",false):return false
	var entry:Dictionary=view.spatial.resolve_entry(view.route,destination.address,view.access.avatar_access_level,gate.entry)
	if not entry.get("ok",false):return false
	var old_point:=root.position
	var old_location:=root.location_id
	var group:=root.map_travelers()
	if not place_group(view,root,entry.position,entry.height,destination.address):return false
	# The Lake has the existing nearby dual-controlled companion rule.
	# Its independent group must also fit, or stay on the original side.
	if gate.door in [view.duplication_lake.GATE_TO_LAKE,view.duplication_lake.GATE_TO_MEADOW]:
		view.duplication_lake.follow_nearby(old_location,old_point,entry.position,group)
	return true
