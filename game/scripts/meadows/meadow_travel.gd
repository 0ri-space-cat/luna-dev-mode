extends RefCounted
## A short name resolves only when it identifies one registered character.
## Visibility, distance and temporary storage never break a tie between IDs.
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Fall = preload("res://scripts/meadows/meadow_knockdown.gd")

static func resolve(view:Node, token:String) -> Body:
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
	if not available(view,result):return null
	return result

static func available(view:Node, body:Body)->bool:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree():return false
	if view.entities.get_entity(body.entity_id)!=body or body.stowed or body.is_attached() or body.has_passenger():return false
	if not body.get_parameter("alive") or not body.motion.grounded or body.ghost_phased or body.vortex_captured:return false
	if body.sink_remaining>0 or body.magic_stasis_remaining>0 or body.world_motion_scale<=0 or Fall.active(body):return false
	if body.has_meta(&"temporal_discrete") or body.has_meta(&"antimemetic_fixed"):return false
	var location:=body.get_world_location_id()
	return not location.is_empty() and location==view.actor.get_world_location_id() and location==view._entity_location(body.position)

static func move_near(view:Node, source:Body, destination:Body)->bool:
	if source==destination or not available(view,source) or not available(view,destination):return false
	var portals=view.utility_artifacts.portals
	if portals.takes_input() or not view._profile_quiet():return false
	var height:=destination.motion.elevation
	var radius:=source.foot_radius()+destination.foot_radius()
	# Prefer clearance from wandering bodies, including unseen ones. In a
	# cramped area the normal physical footprint remains the hard limit.
	for clearance:float in [18.0,0.0]:
		for extra:float in [18.0,36.0,56.0]:
			for i in 16:
				var angle:=PI*(i%2)+TAU*floori(i*.5)/16.0
				var point:=destination.position+Vector2.from_angle(angle)*(radius+extra)
				if not portals._arrival_safe(source,point,height,1.0,clearance):continue
				if not destination._clear_step(point,height,source):continue
				return _place(view,source,point,height)
	return false

# A map pin is not a throw: distance and line of sight to the old
# position are irrelevant, but the target must be an exact free dry support
# in the same registered ordinary location, not a guessed secret address.
static func move_to_map_point(view:Node,source:Body,point:Vector2)->bool:
	if source!=view.actor or not available(view,source) or not view._profile_quiet():return false
	if not view.can_pick_advanced() or view.window_limit or not point.is_finite():return false
	var portals=view.utility_artifacts.portals
	if not portals._arrival_safe(source,point,0.0):return false
	return _place(view,source,point,0.0)

static func _place(view:Node,source:Body,point:Vector2,height:float)->bool:
	if not source.motion.start_on_safe_support(point,height,source.surfaces):return false
	view.utility_artifacts.portals.forget_traveler(source)
	source.position=point
	source.velocity=Vector2.ZERO
	source._impulse_velocity=Vector2.ZERO
	source.direction=Vector2.ZERO
	source.autonomous_destination=Vector2.INF
	source._sync_projection()
	if source==view.actor:
		view.reset_player_travel_trace()
		view._update_camera()
	return true
