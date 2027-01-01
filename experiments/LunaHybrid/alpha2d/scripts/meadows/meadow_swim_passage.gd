extends RefCounted
## Reciprocal physical seams in real deep basins. Native motion owns the
## crossing; there is no key, destination selection, delay, or parked body.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")

static func cross(body:Body,before:Vector3,w:Node)->void:
	var mouths:Array=w.spatial.swim_passages.get(body.location_id,[])
	if mouths.is_empty() or not _eligible(body) or not w.pause_world.mode.is_empty() or w.history_jump_pending:return
	var previous:=Vector2(before.x,before.y)
	var current:=body.position
	for mouth:Dictionary in mouths:
		var normal:Vector2=mouth.normal
		var point:Vector2=mouth.point
		var a:float=(previous-point).dot(normal)
		var b:float=(current-point).dot(normal)
		if a>0. or b<=0. or b-a<.0001:continue
		var t:=clampf(-a/(b-a),0.,1.)
		var seam:=previous.lerp(current,t)
		var z:=lerpf(before.z,body.motion.elevation,t)
		if not _fits(body,mouth,seam,z) or not _fits(body,mouth,current,body.motion.elevation):continue
		var destination:Dictionary=mouth.destination
		# The paired seam preserves lateral offset, travel direction, depth,
		# actual velocity and any remainder of this physical integration step.
		var arrival:Vector2=destination.point+(current-point)
		var height:float=body.motion.elevation
		if _fits(body,destination,arrival,height) and _transfer(w,body,mouth,arrival):return
		# A physically blocked far mouth behaves like a closed seam, not
		# a lost traveler. Remain on the near side and retry on the next
		# real stroke when its clearance returns.
		var stopped:=current-normal*(b+.02)
		if _fits(body,mouth,stopped,height):
			body.position=stopped
			body._impulse_velocity-=normal*maxf(0.,body._impulse_velocity.dot(normal))
			body.velocity-=normal*maxf(0.,body.velocity.dot(normal))
			body._update_rider_position()
			body._sync_projection()
		return

static func _eligible(body:Body)->bool:
	return body.can_swim() and body.get_parameter("alive") and not body.stowed and not body.is_attached() and not body.is_squeezed() and not body.ghost_phased and not body.vortex_captured and not body.has_meta(&"temporal_discrete") and body.sink_remaining<=0. and body.magic_stasis_remaining<=0. and not body.is_queued_for_deletion()

static func _fits(body:Body,mouth:Dictionary,point:Vector2,z:float)->bool:
	var radius:=body.group_foot_radius()
	var head:=body.group_height()
	var tangent:Vector2=mouth.normal.orthogonal()
	if absf((point-mouth.point).dot(tangent))+radius>float(mouth.half_width)+.001:return false
	if z<float(mouth.floor)-.001 or z+head>float(mouth.ceiling)+.001:return false
	if not mouth.bounds.grow(-radius+.02).has_point(point):return false
	if not Body.clears_walls(point,z,radius,body.walls,head):return false
	if body.has_passenger() and not body.attachment_space_at(body._rider,body._rider._carried,point,z):return false
	return true

static func _transfer(w:Node,body:Body,mouth:Dictionary,point:Vector2)->bool:
	var destination:Dictionary=mouth.destination
	var location:String=destination.location
	if int(w.route.locations[location].access)>w.access.avatar_access_level or w._entity_location(point)!=location:return false
	var group:=body.map_travelers()
	var height:=body.motion.elevation
	# All group members must be real and current. The passage can't consume
	# a separate pending portal/capsule move, an editor or a held object.
	if w.actor in group and not w._profile_quiet(false,false,false,true,true):return false
	for member:Body in group:
		if w.entities.get_entity(member.entity_id)!=member or member.location_id!=body.location_id or member.stowed or member.ghost_phased or member.vortex_captured or member.has_meta(&"temporal_discrete"):return false
	if body.motion.grounded and not body.motion._has_support(point,height,body.surfaces,false):return false
	for id:String in w.entities.list_ids():
		var other:=w.entities.get_entity(id) as Body
		if not is_instance_valid(other) or other in group or other.stowed or other.ghost_phased or other.location_id!=location:continue
		if height<other.motion.elevation+other.body_height() and other.motion.elevation<height+body.group_height() and other.position.distance_to(point)<other.foot_radius()+body.group_foot_radius()+.1:return false
	# Do not repeatedly search recovery anchors for an occupied aperture.
	var anchors:Dictionary={}
	var entry:Dictionary=w.spatial.resolve_entry(w.route,location,w.access.avatar_access_level)
	if not entry.get("ok",false):return false
	for member:Body in group:
		var at:=Vector3(entry.position.x,entry.position.y,entry.height)
		var anchor:Vector3=w.utility_artifacts.portals._find_return(member,at,location)
		if not anchor.is_finite():return false
		anchors[member]=anchor
	# Atomic seam commit. Same nodes/IDs, same attachment, no lease and no
	# duplicated history. Use the real destination dry support for recovery.
	var follows_journey:bool=w.autonomous_routes.on_swim_passage(body,mouth)
	body.position=point
	for member:Body in group:
		var anchor:Vector3=anchors[member]
		member.location_id=location
		member.motion._safe_position=Vector2(anchor.x,anchor.y)
		member.motion._safe_elevation=anchor.z
		member.emergency_anchor=anchor
		member.motion.landing_contact=Vector3.INF
		w.utility_artifacts.portals.forget_traveler(member)
		w.directed_routes._clear(member)
		w.sync_location_recovery(member)
	if follows_journey:
		var step:Dictionary=w.autonomous_routes.journey_step(body,w.spatial.population[body.entity_id])
		body.set_meta(w.volume_drive.shore.EXACT,step.point)
	body._update_rider_position()
	body._sync_projection()
	if w.actor in group:
		w.reset_player_travel_trace()
		w.utility_artifacts.rewind_motion.discard_interval()
		if is_instance_valid(w.click_walk):w.click_walk.cancel()
		if not w.duplication_lake.inside():w.duplication_lake._leave_camera()
		w.reset_camera_for_location()
	# A remote resident does not drag the player's camera to its new address.
	return true
