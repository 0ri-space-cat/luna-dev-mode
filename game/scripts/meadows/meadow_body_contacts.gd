extends Node
## Grounded bodies trade space after their wall-limited movement. No generic
## CharacterBody layer is needed: height, carrying and ghosting still matter.
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const SLOP := 0.65
const CONTACT_HEIGHT_GAP := 4.0
const MAX_SPEED := 300.0
const PASSES := 2

var view: Node
var _starts := {}


func _ready() -> void:
	# Solve after the bodies have advanced, before the next animation tick.
	process_physics_priority = 20


# The scene runs before its bodies. Record positions after portal and item updates.
func begin_step() -> void:
	_starts.clear()
	if is_instance_valid(view.module_runtime):view.module_runtime.begin_step()
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if _eligible(body):
			_starts[body] = body.position


func _physics_process(dt: float) -> void:
	if not is_instance_valid(view) or not view.pause_world.mode.is_empty() or view.bag_traveler.active():
		return
	if is_instance_valid(view.module_runtime):view.module_runtime.after_motion(dt)
	var bodies: Array[Body] = []
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if _eligible(body):
			bodies.append(body)
	var spent := {}
	# A later pair can push the middle body back into the runner.
	# Finish chains by cancelling inward travel only, without another push.
	var passes := PASSES + 1 if bodies.size() >= 3 else PASSES
	for pass_index in passes:
		var budget := MAX_SPEED * dt if pass_index < PASSES else 0.0
		for i in bodies.size():
			for j in range(i+1,bodies.size()):
				_contact(bodies[i],bodies[j],budget,spent)
		if spent.is_empty():
			break


func _eligible(body: Body) -> bool:
	return is_instance_valid(body) and (body.is_visible_in_tree() or body.has_meta(&"antimemetic_physical")) and body.motion.grounded \
		and not body.stowed and not body.is_attached() and not body.has_passenger() \
		and not body.ghost_phased and not body.vortex_captured and body.sink_remaining <= 0.0


func _weight(body: Body) -> float:
	# A broad footprint is hard to move even without editing its mass dial.
	# Explicit weight still matters, without extreme weights making the
	# contact solve numerically unstable.
	return maxf(.04, body.body_size*body.body_size * sqrt(body._total_mass()))


func _contact(a: Body,b: Body,budget: float, spent: Dictionary) -> void:
	if absf(a.motion.elevation-b.motion.elevation) > CONTACT_HEIGHT_GAP:
		return
	var offset := b.position-a.position
	var overlap := a.foot_radius()+b.foot_radius()-offset.length()-SLOP
	if overlap <= .001:
		return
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
		if body.motion._has_support(point,feet,body.surfaces,false) and body._is_dry(point,feet) \
				and body.fits_motion_walls_at(point,feet) and body._clear_step(point,feet):
			body.position = point
			body._sync_projection()
			spent[body] = used+amount
			return amount
		amount *= .5
	return 0.0
