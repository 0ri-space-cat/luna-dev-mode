extends "res://alpha2d/scripts/skeleton/elevation_body_2d.gd"
## A thrown dose owns its launch profile and follows the common 2D+Z physics.
## Contact is distinct from the lifetime of the node (e.g. timeout or recovery).
signal flight_ended(reason: StringName, point: Vector3, receiver: Node)


const Profile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const LIFETIME := 3.0
const SPEED := 310.0
const RISE := 105.0
const REBOUND := 0.66

var effects: Array:
	set(value):
		effects = value
		reacts_with_water = effects.any(func(effect): return effect["id"] in ["ELECTRO", "CHILL", "ICE", "MIST", "WIND", "GRASS_BRIDGE"])
var reacts_with_water := false
var hit_body: Callable
var hit_water: Callable
var landed: Callable
var _elapsed := 0.0
var bounced := false
# Elemental bolts use the same motion and contacts but do not reflect.
var reflects := true
var wall_reflection_only := false
var projectile_tint := Color("9fefe0")


func _ready() -> void:
	super._ready()
	_apply_body_size(0.22)
	_marker.color = projectile_tint
	planar_impact.connect(_wall_contact)


func launch(point: Vector2, height: float, direction: Vector2, anchor: Array) -> void:
	launch_velocity(point, height, direction * SPEED, RISE, anchor)


func launch_velocity(point: Vector2, height: float, planar: Vector2, vertical: float, anchor: Array) -> void:
	motion.reset_on_surface(Vector2(anchor[0], anchor[1]), anchor[2])
	position = point
	motion.elevation = height
	motion.grounded = false
	configure_dynamics(1.0, REBOUND if reflects else 0.0)
	apply_impulse(planar, vertical)
	_sync_projection()


func _surface_bounciness() -> float:
	return 0.0 if bounced or not reflects or wall_reflection_only else super._surface_bounciness()


func _finish(reason: StringName, point: Vector3, receiver: Node = null) -> void:
	if not is_queued_for_deletion():
		queue_free()
		flight_ended.emit(reason, point, receiver)


func projected_position() -> Vector2:
	return position - Vector2(0, motion.elevation)


static func body_contact_distance(body: AlphaSkeletonElevationBody2D, from: Vector3, finish: Vector3) -> float:
	var start := Vector2(from.x, from.y)
	var end := Vector2(finish.x, finish.y)
	var point := Geometry2D.get_closest_point_to_segment(body.position, start, end)
	if point.distance_squared_to(body.position) > pow(body.foot_radius() + 2.5, 2):
		return INF
	var length := start.distance_to(end)
	var distance := start.distance_to(point)
	var height := lerpf(from.z, finish.z, distance / length) if length > 0.001 else finish.z
	if height < body.motion.elevation or height > body.motion.elevation + body.body_height():
		return INF
	return distance


func _wall_contact(collider: Object, _speed: float) -> void:
	if not reflects or not is_instance_valid(collider) or not collider.get_meta("reflects_projectiles", false):
		configure_dynamics(1.0, 0.0)
		_finish(&"wall", Vector3(position.x, position.y, motion.elevation))
		return
	if bounced:
		configure_dynamics(1.0, 0.0)
		if wall_reflection_only:
			_finish(&"wall", Vector3(position.x, position.y, motion.elevation))
		return
	bounced = true


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or world_motion_scale <= 0.0:
		return
	delta *= world_motion_scale
	var substeps := maxi(1,ceili(delta*60.0)) if world_motion_scale > 2.0 else 1
	for index in substeps:
		_step_portion(delta/float(substeps))
		if is_queued_for_deletion(): return


func _step_portion(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= LIFETIME:
		_finish(&"timeout", Vector3(position.x, position.y, motion.elevation))
		return
	var from := Vector3(position.x, position.y, motion.elevation)
	var prior_recoveries := recoveries
	super._physics_process(delta)
	if is_queued_for_deletion():
		return
	if recoveries != prior_recoveries:
		_finish(&"recovery", from)
		return
	var contact := motion.landing_contact
	var hit_surface := contact.is_finite()
	if hit_surface and motion.vertical_speed > 0.0:
		bounced = true
	if bounced:
		configure_dynamics(1.0, 0.0)
	var finish := Vector3(position.x, position.y, motion.elevation)
	var heading := _impulse_velocity.normalized()
	var target: Node = hit_body.call(from, finish, bounced, effects)
	if target != null:
		_finish(&"body", finish, target)
		landed.call(effects, target, position, null, motion.elevation, heading)
	elif reacts_with_water and hit_water.is_valid() and hit_water.call(effects, from, finish):
		_finish(&"water", finish)
	elif hit_surface:
		if landed.call(effects, null, Vector2(contact.x, contact.y), null, contact.z, heading) or motion.grounded:
			_finish(&"ground", contact)
	elif motion.grounded:
		_finish(&"ground", finish)
		landed.call(effects, null, position, null, motion.elevation, heading)


func snapshot() -> Dictionary:
	return {"effects": effects.duplicate(true), "position": [position.x, position.y],
		"motion": motion.snapshot(), "impulse": [_impulse_velocity.x, _impulse_velocity.y],
		"elapsed": _elapsed, "bounced": bounced}


static func valid_snapshot(data: Variant, allow_wand_signal: bool = false) -> bool:
	if not data is Dictionary or data.size() != 6 \
			or not (Profile.valid_effects(data.get("effects"), false) or (allow_wand_signal and data.get("effects") == [{"id": "WAND_SIGNAL", "value": 1}])) \
			or not _valid_pair(data.get("position"), 100000.0) or not _valid_pair(data.get("impulse"), SPEED + 1.0) \
			or not data.get("motion") is Dictionary or not data.get("bounced") is bool:
		return false
	var movement: Dictionary = data["motion"]
	var anchor: Variant = movement.get("anchor")
	return _number_in(data.get("elapsed"), 0.0, LIFETIME) and movement.size() == 4 \
		and _number_in(movement.get("elevation"), RECOVERY_HEIGHT, 100000.0) \
		and _number_in(movement.get("vertical_speed"), -100000.0, 100000.0) and movement.get("grounded") is bool \
		and anchor is Array and anchor.size() == 3 and anchor.all(func(value): return _number_in(value, -100000.0, 100000.0))


static func _valid_pair(data: Variant, limit: float) -> bool:
	return data is Array and data.size() == 2 and _number_in(data[0], -limit, limit) and _number_in(data[1], -limit, limit)


static func _number_in(data: Variant, low: float, high: float) -> bool:
	return typeof(data) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(data)) and float(data) >= low and float(data) <= high


func restore(data: Dictionary) -> bool:
	position = Vector2(data["position"][0], data["position"][1])
	if not motion.load_snapshot(data["motion"], position, surfaces, RECOVERY_HEIGHT):
		return false
	effects = data["effects"].duplicate(true)
	bounced = data["bounced"]
	_elapsed = float(data["elapsed"])
	_impulse_velocity = Vector2(data["impulse"][0], data["impulse"][1])
	configure_dynamics(1.0, 0.0 if bounced or not reflects else REBOUND)
	_sync_projection()
	return true
