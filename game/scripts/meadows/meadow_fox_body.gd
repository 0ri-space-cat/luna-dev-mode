extends "res://scripts/skeleton/fauna_body_2d.gd"
## Species behavior in the art slice, using the same body, jump and edits as Adventure.
const SCOUT_POINTS := [Vector2(686,463), Vector2(748,475), Vector2(784,449), Vector2(719,437)]
const POUNCE_IMPULSE := 157.0
const RESTS := [.58, .92, .50, .78]
var activity := "sniff"
var face_right := true
var _rest := .72
var _leg := 1
var _air_drive := Vector2.ZERO
var _leg_distance := 0.0
var _last_walk := Vector2.INF
var _hops := 0
const SCARE_RUN_SPEED := 1.82
var spell_fright_remaining := 0.0
var spell_flee_remaining := 0.0
var _flee_heading := Vector2.ZERO
var _panic_running := false


func react_to_spell(effect: String, away: Vector2) -> void:
	if not get_parameter("alive") or get_parameter("asleep"):
		return
	spell_fright_remaining = maxf(spell_fright_remaining, 1.15)
	match effect:
		"PYRO", "ELECTRO":
			_flee_heading = away.normalized() if not away.is_zero_approx() else Vector2.RIGHT * (1.0 if face_right else -1.0)
			spell_flee_remaining = 1.38 if effect == "PYRO" else 1.17
			spell_fright_remaining = maxf(spell_fright_remaining, spell_flee_remaining + .22)
		"ICE":
			spell_flee_remaining = 0.0


func _physics_process(dt: float) -> void:
	if world_motion_scale <= 0.0: return
	spell_fright_remaining = maxf(0.0, spell_fright_remaining - dt * world_motion_scale)
	spell_flee_remaining = maxf(0.0, spell_flee_remaining - dt * world_motion_scale)
	_panic_running = false
	super._physics_process(dt)


func movement_multiplier() -> float:
	# Scale the resulting drive, not the saved speed dial or external impulses.
	var footing := lerpf(1.0, .66, smoothstep(1.0, 10.0, body_size))
	return super.movement_multiplier() * footing * (SCARE_RUN_SPEED if _panic_running else 1.0)


func _panic_drive() -> Vector2:
	# Continue away from the contact, bending along a wall or edge instead of
	# running repeatedly into it. These are ordinary support/footprint checks.
	for angle in [0.0, .66, -.66, 1.22, -1.22, 1.85, -1.85, PI]:
		var aim := _flee_heading.rotated(angle)
		var ahead := position + aim * 27.0
		if is_equal_approx(_dry_landing_height(ahead, motion.elevation), motion.elevation) and _clear_step(ahead, motion.elevation):
			_flee_heading = aim
			if absf(aim.x) > .12:
				face_right = aim.x > 0.0
			_panic_running = true
			return aim
	return Vector2.ZERO


func can_edit_parameter(key: String) -> bool:
	return key == "asleep" or key in Parameters.FOX_FIELDS or super.can_edit_parameter(key)

func set_parameter(key: String, value: Variant) -> bool:
	if key in Parameters.FOX_FIELDS:
		return record.set_parameter(key,value)
	return super.set_parameter(key,value)


func _allows_ride() -> bool:
	return _can_act() and super._allows_ride()

func _can_use_rider_drive() -> bool:
	return true

func pursuit_clearance(target: Variant) -> float:
	var target_radius := float(target.foot_radius()) if is_instance_valid(target) and target.has_method("foot_radius") else 8.0
	return foot_radius() + target_radius + 12.0


func _steer_on_support(delta: float, social: Dictionary = {}) -> Vector2:
	if navigation != null or not social.is_empty() or get_parameter("behavior_mode") != "CHASE":
		return super._steer_on_support(delta, social)
	var heading := brain.direction_for(self, world_registry, delta)
	if brain.last_spatial_route or heading.is_zero_approx() or _can_steer_on_support(heading):
		return heading
	# Keep the chase pace along a wall. A projected diagonal alone slows to
	# a crawl when the prey is just past the corner of a wide footprint.
	var target := world_registry.get_entity(brain.last_target_id) as Node2D
	if not is_instance_valid(target):
		return Vector2.ZERO
	var offset := target.global_position - global_position
	var stride := maxf(WALK_SPEED * movement_multiplier() * delta, .001)
	for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var along := offset.dot(axis)
		var tangent := axis * signf(along)
		if not is_zero_approx(along) and _can_steer_on_support(tangent):
			# Preserve braking near the prey and never overshoot its coordinate.
			return tangent * minf(heading.length(), absf(along) / stride)
	return Vector2.ZERO


func _wander_on_support(dt: float) -> Vector2:
	if is_attached():
		activity = "held"
		return Vector2.ZERO
	if spell_flee_remaining > 0.0 and get_parameter("control_source") == "NONE" and motion.grounded:
		activity = "panic"
		return _panic_drive()
	if has_meta(&"meadow_daily_schedule_drive") or has_meta(&"meadow_walk_route_drive") or get_meta(&"meadow_foreign_patrol",false) or get_parameter("behavior_mode") != "WANDER" or get_parameter("luna_relation") != "NEUTRAL" \
			or has_directed_relation() or magic_illusion_target.is_finite() or profile_interest.is_finite() or music_interest.is_finite():
		var drive := super._wander_on_support(dt)
		activity = "sniff" if drive.length_squared() < .01 else "walk"
		if absf(drive.x) > .12:
			face_right = drive.x > 0.0
		return drive
	if not motion.grounded:
		activity = "air"
		return _air_drive
	if _air_drive != Vector2.ZERO:
		_air_drive = Vector2.ZERO
		_rest = .19
	if _last_walk.is_finite() and activity in ["walk","trot"]:
		_leg_distance += minf(position.distance_to(_last_walk),8.0)
	_last_walk = position
	if _rest > 0.0:
		_rest -= dt
		activity = "sniff"
		var visitor := world_registry.get_entity("DEV_ELEVATION_ACTOR") as SkeletonElevationBody2D
		var notice := clampf(float(get_parameter("sense_range")) * 8.0, 20.0, 115.0)
		if is_instance_valid(visitor) and position.distance_to(visitor.position) < notice:
			if absf(visitor.position.x - position.x) > 4.0:
				face_right = visitor.position.x > position.x
		return Vector2.ZERO
	# The authored route is expressed relative to the real birth anchor.
	# New foxes inhabit their own patch, not the original Meadows fox's route.
	var target: Vector2 = birth_point + SCOUT_POINTS[_leg] - SCOUT_POINTS[0]
	var distance := position.distance_to(target)
	if distance < 8.0:
		_rest = RESTS[_leg]
		_leg = (_leg + 1) % SCOUT_POINTS.size()
		_leg_distance = 0.0
		activity = "sniff"
		return Vector2.ZERO
	var heading := position.direction_to(target)
	var ahead := position + heading * minf(distance,22.0)
	if not is_equal_approx(_dry_landing_height(ahead, motion.elevation), motion.elevation) or not _clear_step(ahead, motion.elevation):
		_rest = .32
		_leg = (_leg + 1) % SCOUT_POINTS.size()
		_leg_distance = 0.0
		return Vector2.ZERO
	if absf(heading.x) > .12:
		face_right = heading.x > 0.0
	var hop_leg := _leg in [1,3]
	var run_up := float(get_parameter("run_up_distance"))
	var power := float(get_parameter("pounce_power"))
	var can_hop: bool = hop_leg and get_parameter("speed") >= .2 and gravity_scale >= .55 \
		and power > 0.0 and _leg_distance > run_up and distance > 20.0
	var hop_distance := clampf(distance - 4.0, 10.0, 38.0)
	var safe_end := position + heading * hop_distance
	if can_hop and _clear_step(safe_end,motion.elevation) \
			and is_equal_approx(_dry_landing_height(safe_end,motion.elevation),motion.elevation):
		_hops += 1
		_leg_distance = -200.0 # No second takeoff on the same leg.
		var launch := POUNCE_IMPULSE * power * _load_factor()
		var predicted_time := 2.0 * launch / maxf(1.0,GRAVITY * gravity_scale * world_gravity_multiplier)
		var projected_stride := WALK_SPEED * maxf(.01,predicted_time) * maxf(.01,movement_multiplier())
		_air_drive = heading * minf(.62,hop_distance / projected_stride)
		_take_off(launch)
		activity = "air"
		return _air_drive
	activity = "trot" if hop_leg and _leg_distance > run_up * .72 else "walk"
	return heading * (1.0 if activity == "trot" else .70)
