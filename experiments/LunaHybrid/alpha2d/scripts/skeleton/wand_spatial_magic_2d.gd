extends Node2D
## Six bounded effects within the current physical scene. Projections are
## deliberately never registered in the entity registry or observation system.
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Edge = preload("res://alpha2d/scripts/skeleton/forgotten_edge_layout.gd")
const AIM_RADIUS := 28.0
const TARGET_REACH := 150.0
const ILLUSION_REACH := 150.0
const PHANTOM_REACH := 200.0
const PHANTOM_SPEED := 100.0
var home: Node
var illusion_position := Vector2.INF
var illusion_height := 0.0
var illusion_scene := ""
var illusion_remaining := 0.0
var phantom_position := Vector2.INF
var phantom_height := 0.0
var phantom_scene := ""
var phantom_origin := Vector2.ZERO
var phantom_deadline := 0
var _phantom_last_tick_usec := 0
var phantom_direction := Vector2.ZERO
var _stasis_target: Body
var _span_stasis_drawn := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 12
	set_process(false)


func phantom_active() -> bool:
	return phantom_deadline > 0


func _compatible(body: Body) -> bool:
	return is_instance_valid(body) and body.visible and not body.stowed \
		and not body.vortex_captured and not body.is_attached() and not body.has_passenger() \
		and body.sink_remaining <= 0.0 and not body.ghost_phased and body.magic_stasis_remaining <= 0.0


func _point(body: Body) -> Vector3:
	return Vector3(body.position.x, body.position.y, body.motion.elevation)


func _clear_path(from: Vector3, to: Vector3) -> bool:
	return Body.segment_clears_walls(from + Vector3(0, 0, 8), to + Vector3(0, 0, 8), home._walls)


func _phantom_path(from: Vector3, to: Vector3) -> bool:
	# Only explicitly ordinary permeable geometry is ignored. All existing
	# protected walls and address/room boundaries remain solid to projections.
	var barriers: Array[Dictionary] = []
	for wall in home._walls:
		if not wall.get("phantom_permeable", false):
			barriers.append(wall)
	return Body.segment_clears_walls(from + Vector3(0, 0, 8), to + Vector3(0, 0, 8), barriers)


func _local(body: Body, point: Vector3, reach: float) -> bool:
	return point.is_finite() and _point(body).distance_to(point) <= reach \
		and home._phase_scene(body.position) == home._phase_scene(Vector2(point.x, point.y)) \
		and _clear_path(_point(body), point)


func _safe(body: Body, point: Vector3, ignore: Array = []) -> bool:
	var planar := Vector2(point.x, point.y)
	# Stable authored support: observation-dependent or temporary bridges
	# cannot become an arrival anchor as a side effect of moving the camera.
	return body.motion._has_support(planar, point.z, home._decks, true) \
		and home._friend_safe(body, planar, point.z, ignore)


func _aim_landing(body: Body, aim: Vector2, reach: float) -> Vector3:
	# Several ground heights can project to one cursor pixel. Resolve which
	# surface is visible first so a failed cast never lands underneath it.
	var landing := Vector3.INF
	for surface: Dictionary in home._decks:
		var height: float = surface["height"]
		var point := aim + Vector2(0, height)
		var bounds: Rect2 = surface["bounds"]
		if bounds.has_point(point) and (not landing.is_finite() or height > landing.z):
			landing = Vector3(point.x, point.y, height)
	if not landing.is_finite() or _point(body).distance_to(landing) < 16.0:
		return Vector3.INF
	return landing if _local(body, landing, reach) and _safe(body, landing) else Vector3.INF


func _target(caster: Body, aim: Vector2, reach: float) -> Body:
	var nearest := AIM_RADIUS * AIM_RADIUS
	var result: Body
	for identity in home.entities.list_ids():
		var body := home.entities.get_entity(identity) as Body
		if body == caster or not _compatible(body) or not _local(caster, _point(body), reach):
			continue
		var feet := body.position - Vector2(0, body.motion.elevation)
		var head := feet - Vector2(0, body.body_height())
		var probe := Geometry2D.get_closest_point_to_segment(aim, feet, head)
		var distance := aim.distance_squared_to(probe)
		if distance < nearest:
			nearest = distance
			result = body
	return result


func cast(index: int, aim: Vector2, power: int) -> bool:
	var caster := home.actor as Body
	if not _compatible(caster) or not caster.motion.grounded or phantom_active():
		return false
	if index != 9 and not home.spatial_shift.visible_world().has_point(aim):
		return false
	match index:
		4: # BLINK
			var landing := _aim_landing(caster, aim, float(power))
			if not landing.is_finite():
				return false
			return home.spatial_shift.phase_shift(caster, landing)
		5: # SWAP: both destinations are checked before changing either body.
			var target := _target(caster, aim, float(power))
			if target == null or not target.get_parameter("alive"):
				return false
			var origin := _point(caster)
			var destination := _point(target)
			if not _safe(target, origin, [caster.entity_id]):
				return false
			if not target.motion.grounded:
				return _swap_airborne(caster, target, origin, destination)
			if not _safe(caster, destination, [target.entity_id]):
				return false
			var address: String = home._entity_location(caster.position)
			home.spatial_shift._start_flash(target)
			home.spatial_shift._land(target, origin, address)
			home.spatial_shift._land(caster, destination, address)
			return true
		6: # TIME_ECHO: real, per-instance position history only.
			var target := _target(caster, aim, TARGET_REACH)
			if target == null or not target.get_parameter("alive"):
				return false
			var past: Vector3 = home._phase_history.past_position(target.entity_id, target.get_instance_id(),
				home._phase_scene(target.position), power)
			if not past.is_finite() or not _safe(target, past) or not _local(target, past, PHANTOM_REACH):
				return false
			return home.spatial_shift.phase_shift(target, past)
		7: # STASIS: preserve physical impulse and elevation in the body.
			if _stasis_active():
				return false
			var target := _target(caster, aim, TARGET_REACH)
			if target != null and target.get_parameter("alive"):
				_stasis_target = target
				target.magic_stasis_remaining = float(power)
				target._stop_active_motion()
			elif _aims_at_span(caster, aim):
				home.edge_span.stasis_remaining = float(power)
			else:
				return false
			queue_redraw()
			return true
		8: # ILLUSION: a visual stimulus, no collision body or inventory.
			var landing := _aim_landing(caster, aim, ILLUSION_REACH)
			if not landing.is_finite():
				return false
			illusion_position = Vector2(landing.x, landing.y)
			illusion_height = landing.z
			illusion_scene = home._phase_scene(illusion_position)
			illusion_remaining = float(power)
			_update_illusion_targets()
			queue_redraw()
			return true
		9: # PHANTOM: independent, real-time capped scouting projection.
			home.apply_player_input(Vector2.ZERO)
			phantom_origin = caster.position
			phantom_position = caster.position
			phantom_height = caster.motion.elevation
			phantom_scene = home._phase_scene(caster.position)
			phantom_direction = Vector2.ZERO
			_phantom_last_tick_usec = Time.get_ticks_usec()
			phantom_deadline = Time.get_ticks_msec() + mini(power, 5) * 1000
			set_process(true)
			queue_redraw()
			return true
	return false


func _swap_airborne(caster: Body, target: Body, origin: Vector3, destination: Vector3) -> bool:
	# A real flying body supplies the destination, never a camera/conditional
	# surface. The receiving body needs empty dry volume and a stable floor
	# below, and retains its own previously reached recovery anchor.
	if not target.can_fly() or not _safe(caster, origin, [target.entity_id]):
		return false
	var planar := Vector2(destination.x, destination.y)
	if not caster.fits_walls_at(planar, destination.z, caster.foot_radius()) or not caster._is_dry(planar, destination.z):
		return false
	var supported := false
	for deck in home._decks:
		var height: float = deck["height"]
		if height < destination.z and destination.z - height <= PHANTOM_REACH \
				and caster.motion._has_support(planar, height, home._decks, true) \
				and caster.fits_walls_at(planar, height, caster.foot_radius()) and caster._is_dry(planar, height):
			supported = true
			break
	if not supported:
		return false
	for identity in home.entities.list_ids():
		var other := home.entities.get_entity(identity) as Body
		if other != caster and other != target and home._placement_overlaps(caster, planar, destination.z, other):
			return false
	var address: String = home._entity_location(caster.position)
	var target_impulse := target._impulse_velocity
	var caster_impulse := caster._impulse_velocity
	home.spatial_shift._start_flash(target)
	home.spatial_shift._land(target, origin, address)
	target._impulse_velocity = target_impulse
	# Do not call _land for an airborne point: it would make a false anchor.
	caster.position = planar
	caster.motion.elevation = destination.z
	caster.motion.grounded = false
	caster.motion.vertical_speed = 0.0
	caster._stop_active_motion()
	caster._impulse_velocity = caster_impulse
	caster.velocity = Vector2.ZERO
	caster.location_id = address
	caster._sync_projection()
	home._update_local_camera()
	home._camera.reset_smoothing()
	return true


func _update_illusion_targets() -> void:
	var stimulus := Vector3(illusion_position.x, illusion_position.y, illusion_height)
	for identity in home.entities.list_ids():
		var body := home.entities.get_entity(identity) as Body
		body.magic_illusion_target = Vector2.INF
		if illusion_remaining <= 0.0 or body == home.actor or not _compatible(body) \
				or not body._can_act() or not body.get_parameter("ai_enabled") or not body.supports_illusion_interest() \
				or home._phase_scene(body.position) != illusion_scene \
				or absf(body.motion.elevation - illusion_height) > 16.0 \
				or _point(body).distance_to(stimulus) > ILLUSION_REACH or not _clear_path(_point(body), stimulus):
			continue
		body.magic_illusion_target = illusion_position


func _aims_at_span(caster: Body, aim: Vector2) -> bool:
	if not home.edge_span.is_exposed() or not home.observation_fixture:
		return false
	var height: float = home.edge_span.motion.elevation
	var bounds: Rect2 = Edge.CYCLE_SPAN["bounds"]
	var point := aim + Vector2(0, height)
	return bounds.has_point(point) and _local(caster, Vector3(point.x, point.y, height), TARGET_REACH)


func _stasis_active() -> bool:
	return (is_instance_valid(_stasis_target) and _stasis_target.magic_stasis_remaining > 0.0) \
		or home.edge_span.stasis_remaining > 0.0


func tick(delta: float) -> void:
	# Ordinary travel never needs an extra registry traversal per physics frame.
	if illusion_remaining > 0.0:
		illusion_remaining = maxf(0.0, illusion_remaining - delta)
		_update_illusion_targets()
		queue_redraw()
	if _stasis_active() or _span_stasis_drawn:
		queue_redraw()
	elif _stasis_target != null or is_instance_valid(_stasis_target):
		_stasis_target = null
		queue_redraw()
	_span_stasis_drawn = home.edge_span.stasis_remaining > 0.0


func move_phantom(direction: Vector2) -> void:
	if phantom_active() and direction.is_finite():
		phantom_direction = direction.limit_length()


func _process(_delta: float) -> void:
	if not phantom_active():
		return
	var now := Time.get_ticks_usec()
	if Time.get_ticks_msec() >= phantom_deadline or not home.is_visible_in_tree() or not home.can_process() \
			or not is_instance_valid(home.actor) or not home.actor.accepts_player_input():
		end_phantom()
		return
	# Both the scouting speed and its expiry use the same monotonic clock.
	# Engine time scale and dropped render frames cannot silently consume
	# the available travel distance. Substeps retain all geometry checks.
	var remaining := maxf(0.0, float(now - _phantom_last_tick_usec) / 1000000.0)
	_phantom_last_tick_usec = now
	if phantom_direction.is_zero_approx():
		return
	while remaining > 0.000001:
		var step := minf(remaining, 0.05)
		var candidate := phantom_position + phantom_direction * PHANTOM_SPEED * step
		if candidate.distance_to(phantom_origin) > PHANTOM_REACH or home._phase_scene(candidate) != phantom_scene \
				or not _phantom_path(Vector3(phantom_position.x, phantom_position.y, phantom_height),
					Vector3(candidate.x, candidate.y, phantom_height)):
			break
		phantom_position = candidate
		remaining -= step
	queue_redraw()

func end_phantom() -> void:
	phantom_deadline = 0
	_phantom_last_tick_usec = 0
	set_process(false)
	phantom_position = Vector2.INF
	phantom_direction = Vector2.ZERO
	if is_instance_valid(home.actor) and home.is_visible_in_tree():
		home._update_local_camera()
		home._camera.reset_smoothing()
	queue_redraw()


func clear_transient() -> void:
	if phantom_active():
		end_phantom()
	illusion_remaining = 0.0
	illusion_position = Vector2.INF
	_update_illusion_targets()
	# Called after transactional body reconstruction, so the single saved target
	# must be rebound to the new physical instance, never to the freed one.
	_stasis_target = null
	for identity in home.entities.list_ids():
		var body := home.entities.get_entity(identity) as Body
		if body.magic_stasis_remaining > 0.0:
			_stasis_target = body
			break
	queue_redraw()


func _draw() -> void:
	if illusion_remaining > 0.0:
		_draw_echo(illusion_position - Vector2(0, illusion_height), Color(0.67, 0.76, 1.0, 0.55))
	if phantom_active():
		_draw_echo(phantom_position - Vector2(0, phantom_height), Color(0.76, 0.96, 1.0, 0.8))
	if is_instance_valid(_stasis_target) and _stasis_target.magic_stasis_remaining > 0.0:
		var body := _stasis_target
		draw_arc(body.position - Vector2(0, body.motion.elevation + 8.0), body.foot_radius() + 8.0,
			0.0, TAU, 28, Color(0.65, 0.85, 1.0, 0.8), 2.0, true)
	elif home.edge_span.stasis_remaining > 0.0:
		var bounds: Rect2 = Edge.CYCLE_SPAN["bounds"]
		bounds.position.y -= home.edge_span.motion.elevation
		draw_rect(bounds.grow(2.0), Color(0.65, 0.85, 1.0, 0.8), false, 2.0)


func _draw_echo(point: Vector2, tint: Color) -> void:
	draw_circle(point - Vector2(0, 18), 8.0, tint)
	draw_circle(point - Vector2(0, 6), 11.0, tint)
	draw_arc(point, 14.0, 0.0, TAU, 24, tint, 1.5, true)
