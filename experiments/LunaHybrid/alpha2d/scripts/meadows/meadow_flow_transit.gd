extends RefCounted
## Physical current carries an existing loose body into an authored outlet.
## Transit leases use the same registered body, not clones or inventory slots.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const META:=&"meadow_flow_transit"

static func state(body:Body)->Dictionary:
	return body.get_meta(META,{})

static func valid_state(row:Dictionary,links:Dictionary)->bool:
	var transit:Variant=row.get("flow_transit",{})
	if not transit is Dictionary:return false
	if transit.is_empty():return true
	if transit.size()!=2 or not transit.get("link") is String or not links.has(transit.link):return false
	var attachment:Variant=row.get("attachment")
	if not attachment is Dictionary:return false
	var spec:Dictionary=links[transit.link]
	var point:Variant=row.get("position")
	var motion:Variant=row.get("motion")
	if not point is Array or point.size()!=2 or not motion is Dictionary:return false
	if not (point[0] is int or point[0] is float) or not (point[1] is int or point[1] is float):return false
	if not Vector2(point[0],point[1]).is_equal_approx(spec.park) or motion.get("elevation")!=spec.park_height or motion.get("grounded")!=true:return false
	var remaining:Variant=transit.get("remaining")
	return (remaining is int or remaining is float) and is_finite(float(remaining)) and float(remaining)>=0.0 and float(remaining)<=links[transit.link].seconds and row.get("stowed")==true and row.get("category") in ["food","drink","prop"] and row.get("location_id")==links[transit.link].source and attachment.get("carrier_id","")=="" and attachment.get("pickable")==true

static func tick(w:Node,dt:float)->void:
	if dt<=0.0 or w.spatial.flow_links.is_empty():return
	for id:String in w.entities.list_ids():
		var body:=w.entities.get_entity(id) as Body
		if not is_instance_valid(body):continue
		var lease:=state(body)
		if not lease.is_empty():
			lease.remaining=maxf(0.0,float(lease.remaining)-dt)
			if lease.remaining<=0.0:_arrive(w,body,w.spatial.flow_links[lease.link])
			continue
		if id=="MAP" or not w._inventory_bodies.has(id) or body.record.category not in ["food","drink","prop"] or not body._allows_pickup() or body.is_attached() or body.has_passenger() or body.ghost_phased or body.vortex_captured or body.accepts_player_input() or body.world_motion_scale<=0.0 or body.sink_remaining>0.0 or body.is_alchemically_frozen() or body.has_meta(&"temporal_discrete") or body.is_queued_for_deletion():continue
		if w._drag_id==id or w._pending_item_landings.has(id) or w.utility_artifacts.portals.has_pending_routes() or w.utility_artifacts.pull_held() or w.reflected_cast.busy():continue
		var wet=body._current_water()
		for link:String in w.spatial.flow_links:
			var spec:Dictionary=w.spatial.flow_links[link]
			if body.location_id!=spec.source or not spec.bounds.has_point(body.position):continue
			if spec.get("medium","WATER")=="AIR":
				if wet!=null:continue
				var sample:=Vector3(body.position.x,body.position.y,body.motion.elevation+minf(body.body_height()*.45,12.))
				if sample.z<spec.bottom or sample.z>spec.top:continue
				var force:Vector3=w.airflow.sample_field(w.spatial.air_fields[spec.field],sample,spec.source)
				var velocity:=Vector3(body._impulse_velocity.x,body._impulse_velocity.y,body.motion.vertical_speed)
				if force.is_zero_approx() or velocity.dot(force.normalized())<.2:continue
			elif wet==null or not wet.flow.is_equal_approx(spec.current) or body._impulse_velocity.dot(spec.current.normalized())<.2:continue
			# Park invisibly on the source's ordinary entry, keeping the
			# true source address and all semantic/body state in the snapshot.
			var point:Vector2=spec.park
			var height:float=spec.park_height
			if not is_finite(body.placement_headroom(point,height,body.body_size)) or not body.motion.start_on_safe_support(point,height,body.surfaces):continue
			w.utility_artifacts.portals.forget_traveler(body)
			body.set_stowed(true)
			body.position=point
			body.set_meta(META,{"link":link,"remaining":spec.seconds})
			body._sync_projection()
			break

static func _arrive(w:Node,body:Body,spec:Dictionary)->void:
	var entry:Dictionary=w.spatial.resolve_entry(w.route,spec.destination,w.access.avatar_access_level,spec.entry)
	if not entry.get("ok",false):return
	var point:Vector2=entry.position
	var height:float=entry.height
	# A blocked shore waits; no deletion, duplicate, teleport through a wall
	# or fallback into an unrelated location. Retry when the real space clears.
	if not w.utility_artifacts.portals._arrival_safe(body,point,height,1.0,2.0,spec.destination):return
	if not body.motion.start_on_safe_support(point,height,body.surfaces):return
	body.position=point
	body.location_id=spec.destination
	body.remove_meta(META)
	body.set_stowed(false)
	body._sync_projection()
	w.sync_location_recovery(body)
