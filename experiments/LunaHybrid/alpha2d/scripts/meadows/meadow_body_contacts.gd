extends Node
## Grounded and contained deep-water bodies trade space after wall-limited movement. No generic
## CharacterBody layer is needed: height, carrying and ghosting still matter.
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const SLOP := 0.65
const CONTACT_HEIGHT_GAP := 4.0
const MAX_SPEED := 300.0
const PASSES := 2

var view: Node
var _starts := {}
# Diagnostic counts for deterministic headless load tests, not game state.
var last_contacts_considered:=0
var last_all_pairs:=0


func _ready() -> void:
	# Solve after the bodies have advanced, before the next animation tick.
	process_physics_priority = 20


# The scene runs before its bodies. Record positions after portal and item updates.
func begin_step() -> void:
	_starts.clear()
	if is_instance_valid(view.module_runtime):view.module_runtime.begin_step()
	for candidate:Node in view.entities.live_entities_in_order():
		var body:=candidate as Body
		if _eligible(body):
			_starts[body] = body.position


func _physics_process(dt: float) -> void:
	if not is_instance_valid(view) or not view.pause_world.mode.is_empty() or view.bag_traveler.active():
		return
	if is_instance_valid(view.module_runtime):view.module_runtime.after_motion(dt)
	var bodies: Array[Body] = []
	var pursuing: Array[Body] = []
	var watch_airborne:bool=is_instance_valid(view.module_runtime) and (not view.module_runtime.hug.states.is_empty() or not view.module_runtime.call_help.running.is_empty())
	for candidate:Node in view.entities.live_entities_in_order():
		var body:=candidate as Body
		if _eligible(body):
			bodies.append(body)
			if body.brain.last_resolved_mode in ["CHASE","ATTACK"] and not body.brain.last_target_id.is_empty():pursuing.append(body)
		# An airborne hunter can prolong an already established fight, but
		# cannot start a ground contact. No extra scan for absent holds.
		elif watch_airborne and is_instance_valid(body) and body.brain.last_resolved_mode in ["CHASE","ATTACK"] and not body.brain.last_target_id.is_empty():pursuing.append(body)
	var spent := {}
	last_contacts_considered=0
	last_all_pairs=0
	# A later pair can push the middle body back into the runner.
	# Finish chains by cancelling inward travel only, without another push.
	var passes := PASSES + 1 if bodies.size() >= 3 else PASSES
	for pass_index in passes:
		var budget := MAX_SPEED * dt if pass_index < PASSES else 0.0
		var pairs:=_candidate_pairs(bodies,budget)
		last_contacts_considered+=pairs.size()
		last_all_pairs+=bodies.size()*(bodies.size()-1)/2
		for pair in pairs:
			_contact(bodies[pair.x],bodies[pair.y],budget,spent)
		if spent.is_empty():
			break
	# A contact grip observes the final native contact solve, never a
	# pre-movement pose of its victim.
	if is_instance_valid(view.module_runtime):
		view.module_runtime.grip.tick(dt,pursuing)
		view.module_runtime.hug.tick(dt,pursuing,bodies)
		if not pursuing.is_empty() or not view.module_runtime.call_help.running.is_empty():
			view.module_runtime.call_help.tick(dt,pursuing,bodies)
		view.module_runtime.self_duplicate.tick(pursuing)


# Conservative sweep-and-prune, rebuilt each pass. A contact may return a
# runner toward its starting point even with zero push budget. Every move
# using rollback reduces distance from that start; all other movement is
# bounded by the pass budget. These envelopes therefore cover every
# possible footprint until the next pass, even through a chain of pushes.
# Do not use the camera or a cached location ID to cull real collisions.
func _candidate_pairs(bodies:Array[Body],budget:float)->Array[Vector2i]:
	# Rebuild from live native positions on every pass; a previous solve may
	# change them. Separate numeric lanes avoid one Dictionary per body and
	# repeated string-key lookups inside the sort and sweep. Keep full float
	# precision (PackedFloat64Array, not Vector4) at near-touch boundaries.
	var count:=bodies.size()
	var left:=PackedFloat64Array()
	var right:=PackedFloat64Array()
	var low:=PackedFloat64Array()
	var high:=PackedFloat64Array()
	left.resize(count)
	right.resize(count)
	low.resize(count)
	high.resize(count)
	var order:Array[int]=[]
	order.resize(count)
	for i in count:
		var body:=bodies[i]
		var start:Vector2=_starts.get(body,body.position)
		var extent:=body.group_foot_radius()+start.distance_to(body.position)+budget
		left[i]=start.x-extent
		right[i]=start.x+extent
		low[i]=start.y-extent
		high[i]=start.y+extent
		order[i]=i
	order.sort_custom(func(a:int,b:int):return left[a]<left[b] if left[a]!=left[b] else a<b)
	var result:Array[Vector2i]=[]
	for i in count:
		var a:=order[i]
		var end:=right[a]
		var bottom:=low[a]
		var top:=high[a]
		for j in range(i+1,count):
			var b:=order[j]
			if left[b]>end:break
			if low[b]>top or high[b]<bottom:continue
			result.append(Vector2i(mini(a,b),maxi(a,b)))
	# Preserve the old stable registry order for the actual sequential solver.
	result.sort_custom(func(a,b):return a.x<b.x if a.x!=b.x else a.y<b.y)
	return result


func _eligible(body: Body) -> bool:
	return is_instance_valid(body) and (body.is_visible_in_tree() or body.has_meta(&"antimemetic_physical")) and (body.motion.grounded or _deep_water(body)!=null) \
		and not body.stowed and not body.is_attached() \
		and not body.ghost_phased and not body.vortex_captured and body.sink_remaining <= 0.0


func _deep_water(body:Body)->Variant:
	if not is_instance_valid(view) or not view.swim_control.has_basins:return null
	var volume=body._current_water()
	return volume if volume!=null and volume.deep_basin else null

func _weight(body: Body) -> float:
	# A broad footprint is hard to move even without editing its mass dial.
	# Explicit weight still matters, without extreme weights making the
	# contact solve numerically unstable.
	return maxf(.04, body.body_size*body.body_size * sqrt(body._total_mass()))


func _contact(a: Body,b: Body,budget: float, spent: Dictionary) -> void:
	var offset := b.position-a.position
	var overlap := a.group_foot_radius()+b.group_foot_radius()-offset.length()-SLOP
	if overlap <= .001:return
	var water_a=_deep_water(a)
	var water_b=_deep_water(b)
	if (water_a!=null and water_a==water_b) or ((a.has_passenger() or b.has_passenger()) and a.motion.grounded and b.motion.grounded):
		# Each compound member has its own vertical volume and radius.
		# Collide with the actual occupied interval, not the combined
		# projected silhouette. Two groups never push their own passenger.
		overlap=_volume_overlap(a,b,offset.length())
		if overlap<=.001:return
	elif not a.motion.grounded or not b.motion.grounded:return
	elif absf(a.motion.elevation-b.motion.elevation)>CONTACT_HEIGHT_GAP:
		# Feet on the same continuous slope are at different altitudes.
		# They still share physical space; a separate floor never does.
		var trace:=a.motion._ramp_trace(a.position,b.position,a.surfaces)
		if trace.is_empty() or float(trace.fraction)<1.-Body.ElevationMotion.EPSILON or absf(float(trace.height)-b.motion.elevation)>.002:return
	var axis := offset.normalized()
	if axis.is_zero_approx():
		axis = (a.velocity-b.velocity).normalized()
		if axis.is_zero_approx():
			axis = Vector2.RIGHT
	var wa := _weight(a)
	var wb := _weight(b)
	var move_a := overlap * wb/(wa+wb)
	var da := _move_on_ground(a,-axis,move_a,budget,spent)
	var db := _move_on_ground(b,axis,overlap-move_a,budget,spent)
	# If someone is pressed against the bank, return the unmet movement
	# to the body with room rather than forcing anyone through the wall.
	if da < move_a:
		db += _move_on_ground(b,axis,move_a-da,budget,spent)
	if da+db < overlap:
		_move_on_ground(a,-axis,overlap-da-db,budget,spent)


func _volume_overlap(a:Body,b:Body,distance:float)->float:
	if not a.has_passenger() and not b.has_passenger():
		if a.motion.elevation>=b.motion.elevation+b.body_height()-.01 or b.motion.elevation>=a.motion.elevation+a.body_height()-.01:return 0.
		return a.foot_radius()+b.foot_radius()-distance-SLOP
	var aa:Array=[a]
	var bb:Array=[b]
	if a.has_passenger():aa.append(a._rider)
	if b.has_passenger():bb.append(b._rider)
	var overlap:=0.
	for x in aa:
		for y in bb:
			if x.motion.elevation>=y.motion.elevation+y.body_height()-.01 or y.motion.elevation>=x.motion.elevation+x.body_height()-.01:continue
			overlap=maxf(overlap,float(x.foot_radius()+y.foot_radius())-distance-SLOP)
	return overlap

func _passenger_clear(body:Body,point:Vector2,feet:float)->bool:
	if not body.has_passenger():return true
	var rider:=body._rider
	var elevation:=feet+body._attachment_height(rider._carried)
	return body.attachment_space_at(rider,rider._carried,point,feet) and rider._clear_step(point,minf(elevation,rider.motion.elevation),body)

func _move_on_ground(body: Body, axis: Vector2, distance: float, budget: float, spent: Dictionary) -> float:
	if body.squeeze_jammed() or body.world_motion_scale <= 0.0 or body.has_meta(&"antimemetic_fixed") or body.root_remaining > 0.0 or body.magic_stasis_remaining > 0.0:
		return 0.0
	var used := float(spent.get(body,0.0))
	# A sprint can exceed the push limit. Let the runner give back its own
	# forward travel without granting that extra motion to the other body.
	var start: Vector2 = _starts.get(body,body.position)
	var rollback := (start - body.position).dot(axis)
	var amount := minf(distance,maxf(budget-used,rollback))

	for attempt in 5:
		if amount < .02:
			return 0.0
		var point := body.position+axis*amount
		var feet := body.motion.elevation
		var volume=_deep_water(body)
		if volume!=null:
			# A bounded lateral correction may move any real wet body, not
			# lift it, alter its stroke or forge a safe dry anchor. The bank
			# and actual finite walls remain authoritative on this step.
			if volume.bounds.grow(-body.foot_radius()+.01).has_point(point) and volume.submerged_fraction(point,feet,body.body_height())>0. and (not body.motion.grounded or body.motion._has_support(point,feet,body.surfaces,false)) and body.fits_motion_walls_at(point,feet) and body._clear_step(point,feet) and _passenger_clear(body,point,feet):
				body.position=point
				body._update_rider_position()
				body._sync_projection()
				spent[body]=used+amount
				return amount
			amount*=.5
			continue
		var incline:=body.motion._ramp_trace(body.position,point,body.surfaces)
		var target_feet:=feet if incline.is_empty() else (float(incline.height) if float(incline.fraction)>=1.-Body.ElevationMotion.EPSILON else INF)
		if is_finite(target_feet) and body.motion._has_support(point,target_feet,body.surfaces,false) and body._is_dry(point,target_feet) \
				and body.fits_motion_walls_at(point,target_feet) and body._clear_step(point,feet) and _passenger_clear(body,point,target_feet):
			body.position = point
			body.motion.elevation=target_feet
			if not is_equal_approx(feet,target_feet):body.motion._update_anchor(point,body.surfaces)
			body._update_rider_position()
			body._sync_projection()
			spent[body] = used+amount
			return amount
		amount *= .5
	return 0.0
