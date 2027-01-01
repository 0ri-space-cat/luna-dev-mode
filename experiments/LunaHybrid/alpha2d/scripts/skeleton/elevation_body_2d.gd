class_name AlphaSkeletonElevationBody2D
extends CharacterBody2D
signal planar_impact(collider: Object, incoming_speed: float)
## Skeleton adapter. CharacterBody2D owns XY; the elevation model owns Z.
## The fixture uses a separate layer per height volume, with walkable tops.

const ElevationMotion = preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const WaterVolume = preload("res://alpha2d/scripts/skeleton/water_volume_2d.gd")
const GRAVITY := 620.0
const JUMP_SPEED := 295.0
# Opt-in by the actual scene/form, so other bodies and Adventure keep their arc.
const QUICK_JUMP_SPEED := 650.0
const QUICK_JUMP_GRAVITY := 1950.0
# External weightlessness is a gentle push from the ground, not the
# full-speed arcade jump without its deceleration. Personal hacked
# GRAVITY_SCALE remains an independent physical multiplier.
const WEIGHTLESS_PUSH_SPEED := 42.0
const FLIGHT_ACCELERATION := 940.0
const WALK_SPEED := 175.0
const SWIM_SPEED := 120.0
const SWIM_ACCELERATION := 1000.0
const BODY_HEIGHT := 27.0
const MAX_WATER_LIFT := 12000.0
const FOOT_RADIUS := 11.0
const RECOVERY_HEIGHT := -96.0
const GROUND_DRAG := 3.0
const AIR_DRAG := 0.35
const MAX_IMPULSE_SPEED := 100000.0
const MAX_CONTACTS := 4
const BOARD_RADIUS := 30.0
const BOARD_HEIGHT := 26.0
const DISMOUNT_DISTANCE := 28.0
const MAX_SAFE_DROP := 30.0
const CARRY_MASS_LIMIT := 3.0
const PLACE_REACH := 64.0
const MAX_RIDER_FOOTPRINT_RATIO := 1.5

var motion := ElevationMotion.new()
var surfaces: Array[Dictionary] = []
var walls: Array[Dictionary] = []
var solid_slabs:Array[Dictionary]=[]
var stair_colliders:Array[Dictionary]=[]
var _stair_exceptions:Dictionary={}
var water_volumes: Array[WaterVolume] = []
var direction := Vector2.ZERO
signal jumped
var gravity_revision := 0
var gravity_scale := 1.0:
	set(value):
		gravity_scale = value
		gravity_revision += 1
# Derived from current world compass and local wind, not a body edit.
var world_gravity_multiplier := 1.0
var quick_jump_enabled:=false
# Scratch for the current horizontal-contact integration only.
var _quick_landing_acceleration:=NAN
var world_motion_scale := 1.0
var environmental_wind := Vector3.ZERO
# Optional physical scene sampler; Adventure keeps its existing direct value.
var environmental_wind_provider:Callable
var flight_enabled := false
var thrust_requested := false
var swim_intent := 0.0
var recoveries := 0
# Optional scene-specific terminal fall policy; other fixtures keep recovery.
var terminal_fall_handler:Callable
# Optional physical loss policy installed only by the F6 world.
var carrier_loss_handler:Callable
var entity_id := ""
var emergency_anchor := Vector3.ZERO
var _mass := 1.0
var _buoyancy := 0.0
var _swim_enabled := false
# Transient overlay, never written into the permanent water/ability snapshot.
var temporary_swim := false
var _bounciness := 0.0
var _impulse_velocity := Vector2.ZERO
var _marker: Polygon2D
var _footprint: CircleShape2D
var body_size := 1.0
# Actual headroom when an intentional giant-size edit presses a living
# body between a fixed solid ceiling and the floor. INF is ordinary form.
var squeeze_height:=INF
const MIN_SQUEEZE_RATIO:=.58
const MIN_SQUEEZE_SIZE:=2.0
const LOAF_REBOUND_SECONDS:=.48
var loaf_rebound_remaining:=0.
var loaf_rebound_mode:=""

var support_extra_limit := INF
var drive_multiplier := 1.0
var _carrier: AlphaSkeletonElevationBody2D
var _rider: AlphaSkeletonElevationBody2D
var _carried := false
var _seat_height := 0.0
var _seat_capacity := 0.0
var _protected_seat := false
var _map_reparenting := false


func _ready() -> void:
	disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	motion.footprint_radius=foot_radius()
	collision_layer = 0
	var footprint := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = foot_radius()
	_footprint = circle
	footprint.shape = circle
	add_child(footprint)
	_marker = Polygon2D.new()
	_marker.color = Color("eed7f8")
	_marker.polygon = PackedVector2Array([
		Vector2(-12, 0), Vector2(-9, -19), Vector2(0, -BODY_HEIGHT),
		Vector2(9, -19), Vector2(12, 0),
	])
	add_child(_marker)
	_marker.scale = Vector2.ONE * body_size
	_sync_projection()


func jump() -> void:
	if world_motion_scale <= 0.0 or squeeze_jammed(): return
	if motion.grounded and not is_attached():
		if is_zero_approx(world_gravity_multiplier) and _current_water()==null and not can_fly():
			_take_off(WEIGHTLESS_PUSH_SPEED*_load_factor())
			motion.quick_jump=false
			return
		var quick:=quick_jump_enabled and _current_water()==null and not can_fly()
		_take_off((QUICK_JUMP_SPEED if quick else JUMP_SPEED) * _load_factor())
		motion.quick_jump=quick and not motion.grounded


func _take_off(speed: float) -> void:
	if squeeze_jammed():return
	var on_ground := motion.grounded
	motion.add_impulse(speed)
	if on_ground and not motion.grounded and motion.vertical_speed > 0.0:
		jumped.emit()


func configure_dynamics(mass: float, bounciness: float) -> bool:
	if not is_finite(mass) or mass <= 0.0 or not is_finite(bounciness):
		return false
	if bounciness < 0.0 or bounciness > 1.0:
		return false
	if is_attached() and mass * _mass_multiplier() > (CARRY_MASS_LIMIT if _carried else _carrier._seat_capacity):
		return false
	_mass = mass
	_bounciness = bounciness
	return true


func apply_impulse(planar: Vector2, vertical: float = 0.0) -> bool:
	if is_attached():
		return _carrier.apply_impulse(planar, vertical)
	var total_mass := _total_mass()
	var planar_delta := Vector2(planar.x / total_mass, planar.y / total_mass)
	var planar_speed := _impulse_velocity + planar_delta
	var speed_delta_z := vertical / total_mass
	if not _valid_impulse_velocity(planar_speed) or not is_finite(speed_delta_z):
		return false
	if absf(motion.vertical_speed + speed_delta_z) > MAX_IMPULSE_SPEED:
		return false
	_impulse_velocity = planar_speed
	motion.add_impulse(speed_delta_z)
	return true


func dynamics_snapshot() -> Dictionary:
	return {
		"mass": _mass, "bounciness": _bounciness,
		"impulse_velocity": [_impulse_velocity.x, _impulse_velocity.y],
	}


func load_dynamics(data: Dictionary) -> bool:
	var mass: Variant = data.get("mass")
	var bounciness: Variant = data.get("bounciness")
	var planar: Variant = data.get("impulse_velocity")
	if not planar is Array or planar.size() != 2:
		return false
	for number in [mass, bounciness, planar[0], planar[1]]:
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
			return false
	var impulse_velocity := Vector2(float(planar[0]), float(planar[1]))
	if not _valid_impulse_velocity(impulse_velocity):
		return false
	if not configure_dynamics(float(mass), float(bounciness)):
		return false
	_impulse_velocity = impulse_velocity
	return true


func _valid_impulse_velocity(candidate: Vector2) -> bool:
	return candidate.is_finite() and candidate.length_squared() <= MAX_IMPULSE_SPEED * MAX_IMPULSE_SPEED


func configure_water(buoyancy: float, swim_enabled: bool) -> bool:
	if not is_finite(buoyancy) or buoyancy < 0.0:
		return false
	_buoyancy = buoyancy
	_swim_enabled = swim_enabled
	return true


func water_snapshot() -> Dictionary:
	return {"buoyancy": _buoyancy, "swim_enabled": _swim_enabled}


func load_water(data: Dictionary) -> bool:
	var buoyancy: Variant = data.get("buoyancy")
	var swim_enabled: Variant = data.get("swim_enabled")
	if typeof(buoyancy) not in [TYPE_INT, TYPE_FLOAT] or not swim_enabled is bool:
		return false
	return configure_water(float(buoyancy), swim_enabled)


func configure_seat(height: float, capacity: float, protected: bool) -> bool:
	if has_passenger() or not is_finite(height) or not is_finite(capacity):
		return false
	if height <= 0.0 or capacity <= 0.0:
		return false
	_seat_height = height
	_seat_capacity = capacity
	_protected_seat = protected
	return true


func seat_snapshot() -> Dictionary:
	return {"height": _seat_height, "capacity": _seat_capacity, "protected": _protected_seat}


func load_seat(data: Dictionary) -> bool:
	var height: Variant = data.get("height")
	var capacity: Variant = data.get("capacity")
	var protected: Variant = data.get("protected")
	if typeof(height) not in [TYPE_INT, TYPE_FLOAT] or typeof(capacity) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	if not protected is bool:
		return false
	return configure_seat(float(height), float(capacity), protected)


func is_riding() -> bool:
	return is_attached() and not _carried


func is_carried() -> bool:
	return is_attached() and _carried


func is_carried_by(holder: AlphaSkeletonElevationBody2D) -> bool:
	return is_carried() and _carrier == holder


func is_attached() -> bool:
	return is_instance_valid(_carrier)


func has_rider() -> bool:
	return has_passenger() and not _rider._carried


func has_passenger() -> bool:
	return is_instance_valid(_rider)


func try_board(rider: AlphaSkeletonElevationBody2D) -> bool:
	return _try_attach(rider, false)


func try_pick_up(item: AlphaSkeletonElevationBody2D) -> bool:
	return _try_attach(item, true)


func _try_attach(rider: AlphaSkeletonElevationBody2D, carried: bool) -> bool:
	if not _can_attach(rider, carried) or not is_inside_tree() or not rider.is_inside_tree():
		return false
	if get_parent() != rider.get_parent() or position.distance_to(rider.position) > BOARD_RADIUS:
		return false
	var elevation := motion.elevation + _attachment_height(carried)
	var reach_height := motion.elevation if carried else elevation
	if absf(reach_height - rider.motion.elevation) > BOARD_HEIGHT:
		return false
	if not rider._clear_step(position, minf(rider.motion.elevation, elevation), self):
		return false
	_attach(rider, carried)
	return true


func restore_rider(rider: AlphaSkeletonElevationBody2D, carried: bool = false) -> bool:
	if not _can_attach(rider, carried) or not position.is_equal_approx(rider.position):
		return false
	if not is_equal_approx(rider.motion.elevation, motion.elevation + _attachment_height(carried)):
		return false
	if rider.motion.grounded or not is_equal_approx(rider.motion.vertical_speed, motion.vertical_speed):
		return false
	_attach(rider, carried)
	return true


func try_dismount() -> bool:
	return is_riding() and _try_release()


func try_drop() -> bool:
	return has_passenger() and _rider.is_carried() and _rider._try_release()


## The caller supplies a surface already supported by the surrounding geometry.
func try_place_carried(point: Vector2, floor: float) -> bool:
	if not has_passenger() or not _rider.is_carried() or not motion.grounded:
		return false
	if not point.is_finite() or not is_finite(floor) or point.distance_to(position) > PLACE_REACH \
			or absf(motion.elevation - floor) > MAX_SAFE_DROP:
		return false
	var item := _rider
	if not item._clear_step(point, floor) or not item._release_is_clear(point, floor, item.motion.elevation):
		return false
	item._detach_from_carrier()
	item.position = point
	item.motion.elevation = floor
	item.motion.grounded = true
	item.motion.vertical_speed = 0.0
	item._sync_projection()
	return true


func _try_release() -> bool:
	var feet := motion.elevation
	var release_height := _carrier.motion.elevation if _carried else feet
	var distance := maxf(DISMOUNT_DISTANCE, foot_radius() + _carrier.foot_radius() + 2.0)
	for direction_to_exit in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		var point: Vector2 = position + direction_to_exit * distance
		var floor := _dry_landing_height(point, release_height)
		if not is_finite(floor) or not _clear_step(point, floor) or not _release_is_clear(point, floor, feet):
			continue
		_detach_from_carrier()
		_place_on_dismount(point, floor, feet)
		return true
	return false


func _detach_from_carrier() -> void:
	_carrier._rider = null
	if not _carried:
		_carrier.direction = Vector2.ZERO
		_carrier.thrust_requested = false
		_carrier.swim_intent = 0.0
	_carrier = null
	_carried = false


func _release_is_clear(_point: Vector2, _floor: float, _feet: float) -> bool:
	return true


func _place_on_dismount(point: Vector2, floor: float, feet: float) -> void:
	position = point
	motion.reset_on_surface(point, floor)
	if feet > floor + ElevationMotion.EPSILON:
		motion.elevation = feet
		motion.grounded = false
	if _marker != null:
		_sync_projection()


func _clear_step(target: Vector2, feet: float, destination_body: AlphaSkeletonElevationBody2D = null) -> bool:
	var original_mask := collision_mask
	_update_wall_mask(feet)
	var exclude_destination := destination_body != null and destination_body not in get_collision_exceptions()
	if exclude_destination:
		add_collision_exception_with(destination_body)
	var blocked := test_move(global_transform, target - position)
	if exclude_destination:
		remove_collision_exception_with(destination_body)
	_sync_stair_exceptions(motion.elevation)
	collision_mask = original_mask
	return not blocked


func _dry_landing_height(point: Vector2, feet: float) -> float:
	var highest := -INF
	for surface in surfaces:
		var height:=ElevationMotion.surface_height(surface,point)
		if not surface.get("safe", true) or not ElevationMotion.surface_contains(surface, point, motion.safe_margin):
			continue
		if height > feet + ElevationMotion.EPSILON or feet - height > MAX_SAFE_DROP:
			continue
		if _is_dry(point, height):
			highest = maxf(highest, height)
	return highest


# Static support check for ordinary AI probes. Flat scenes retain their
# existing dry landing and wall query. An authored ramp uses the same
# continuous support trace as the real physical body, not a higher jump.
func walk_probe_height(point:Vector2)->float:
	var incline:=motion._ramp_trace(position,point,surfaces)
	if not incline.is_empty():
		var h:=float(incline.height)
		if float(incline.fraction)<1.-ElevationMotion.EPSILON or not motion._has_support(point,h,surfaces,false) or not _is_dry(point,h):return INF
		return h
	var flat:=_dry_landing_height(point,motion.elevation)
	return flat if is_equal_approx(flat,motion.elevation) else INF

func can_walk_probe(point:Vector2)->bool:
	var h:=walk_probe_height(point)
	return is_finite(h) and (is_equal_approx(h,motion.elevation) or fits_motion_walls_at(point,h)) and _clear_step(point,motion.elevation)

func _is_dry(point: Vector2, feet: float) -> bool:
	var height:=body_height()
	for volume in water_volumes:
		if volume.bounds.has_point(point) and volume.submerged_fraction(point,feet,height)>0.0:
			return false
	return true


func _allows_ride() -> bool:
	return _seat_capacity > 0.0


func _allows_pickup() -> bool:
	return false


func _attachment_height(carried: bool) -> float:
	return body_height() if carried else _seat_height * body_size


func _attachment_form_is_stable() -> bool:
	return true


func _can_attach(rider: AlphaSkeletonElevationBody2D, carried: bool) -> bool:
	if not is_instance_valid(rider) or rider == self or has_passenger() or is_attached():
		return false
	if rider.is_attached() or rider.has_passenger() or not _attachment_form_is_stable() or not rider._attachment_form_is_stable():
		return false
	if carried:
		if not rider._allows_pickup() or rider._effective_mass() > CARRY_MASS_LIMIT or rider.foot_radius() > foot_radius():
			return false
	elif not _allows_ride() or rider._effective_mass() > _seat_capacity \
			or rider.foot_radius() > foot_radius() * MAX_RIDER_FOOTPRINT_RATIO:
		return false
	return _attachment_space_is_safe(rider, carried)


func _attach(rider: AlphaSkeletonElevationBody2D, carried: bool) -> void:
	_rider = rider
	rider._carrier = self
	rider._carried = carried
	rider.direction = Vector2.ZERO
	rider.thrust_requested = false
	rider.swim_intent = 0.0
	rider._impulse_velocity = Vector2.ZERO
	rider.motion.quick_jump=false
	_update_rider_position()


func _attachment_space_is_safe(rider: AlphaSkeletonElevationBody2D, carried: bool) -> bool:
	return attachment_space_at(rider,carried,position,motion.elevation)

# A proposed attachment-group movement uses the same seat constraints as
# boarding and native integration. No synthetic passenger collision body.
func attachment_space_at(rider:AlphaSkeletonElevationBody2D,carried:bool,at:Vector2,elevation:float)->bool:
	var feet:=elevation+_attachment_height(carried)
	if not rider.fits_walls_at(at,feet,rider.foot_radius()):
		return false
	if carried or _protected_seat:
		return true
	var head := feet + rider.body_height()
	for volume in water_volumes:
		if volume.bounds.has_point(at) and head <= volume.surface:
			return false
	return true


func group_foot_radius()->float:
	return maxf(foot_radius(),_rider.foot_radius()) if has_passenger() else foot_radius()

func group_height()->float:
	return maxf(body_height(),_attachment_height(_rider._carried)+_rider.body_height()) if has_passenger() else body_height()


func _update_rider_position() -> void:
	if not has_passenger():
		return
	_rider.position = position
	_rider.motion.elevation = motion.elevation + _attachment_height(_rider._carried)
	_rider.motion.vertical_speed = motion.vertical_speed
	_rider.motion.grounded = false
	if _rider._marker != null:
		_rider._sync_projection()


func map_travelers() -> Array[AlphaSkeletonElevationBody2D]:
	var group: Array[AlphaSkeletonElevationBody2D] = [self]
	if has_passenger():
		group.append(_rider)
	return group


func reparent_for_map(destination: Node2D) -> void:
	_map_reparenting = true
	reparent(destination, false)
	_map_reparenting = false


# Death keeps the ordinary safe release when available. Loss of a
# physical carrier can instead use the scene's current-world policy.
func release_passenger_after_loss(reason:String,try_ordinary:=true)->void:
	if not has_passenger():return
	var passenger:=_rider
	if try_ordinary and passenger._try_release():return
	if passenger.carrier_loss_handler.is_valid() and bool(passenger.carrier_loss_handler.call(passenger,self,reason)):return
	if reason=="REMOVAL":
		# Preserve the legacy exit-tree fallback for other scenes.
		passenger._carrier=null
		passenger._carried=false
		_rider=null
	else:passenger._detach_from_carrier()
	passenger._recover_after_carrier_loss()


func _exit_tree() -> void:
	if _map_reparenting:
		return
	if has_passenger():
		release_passenger_after_loss("REMOVAL",false)
	if is_attached():
		_carrier._rider = null
		_carrier = null
		_carried = false


func _recover_after_carrier_loss() -> void:
	position = motion.recover()
	if not _is_dry(position, motion.elevation):
		position = Vector2(emergency_anchor.x, emergency_anchor.y)
		motion.reset_on_surface(position, emergency_anchor.z)
	_impulse_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	recoveries += 1
	if _marker != null:
		_sync_projection()


func _mass_multiplier() -> float:
	return 1.0


func _effective_mass() -> float:
	return _mass * _mass_multiplier()


func _total_mass() -> float:
	var mass := _effective_mass()
	return mass + _rider._effective_mass() if has_passenger() else mass


func _load_factor() -> float:
	return _effective_mass() / _total_mass()


func can_fly() -> bool:
	return flight_enabled


func can_swim() -> bool:
	return _swim_enabled or temporary_swim


func _physics_process(delta: float) -> void:
	if delta <= 0.0: return
	if is_attached():
		return
	refresh_squeeze()
	if squeeze_jammed():
		direction=Vector2.ZERO
		thrust_requested=false
		_impulse_velocity=Vector2.ZERO
	var position_before := position
	var motion_before := motion.snapshot() if has_passenger() else {}
	var total_mass := _total_mass()
	var load_factor := _load_factor()
	var drive_speed := WALK_SPEED
	var water := _current_water()
	if environmental_wind_provider.is_valid():environmental_wind=environmental_wind_provider.call()
	var gravity := -GRAVITY * gravity_scale * world_gravity_multiplier
	var air_gravity:=gravity if water!=null else _air_gravity(gravity)
	_quick_landing_acceleration=NAN
	if motion.quick_jump:
		if not quick_jump_enabled or motion.grounded or water!=null or can_fly():
			motion.quick_jump=false
		elif is_equal_approx(air_gravity,gravity):
			# Keep the real hacked/local compass multiplier; special descent
			# effects still implement their own original gravity law.
			_quick_landing_acceleration=air_gravity+environmental_wind.z/total_mass
			air_gravity=-QUICK_JUMP_GRAVITY*gravity_scale*world_gravity_multiplier
	var acceleration:=air_gravity + environmental_wind.z / total_mass
	if not environmental_wind.is_zero_approx():
		_impulse_velocity = (_impulse_velocity + Vector2(environmental_wind.x, environmental_wind.y) * delta / total_mass).limit_length(MAX_IMPULSE_SPEED)
	if water == null and thrust_requested and can_fly():
		acceleration += _thrust_acceleration() * load_factor

	if water != null:
		var fraction := water.submerged_fraction(position, motion.elevation, body_height())
		var drag_fraction := 1.0 - exp(-water.resistance * fraction * delta / total_mass)
		var current := water.flow
		if motion.grounded and total_mass >= water.ground_hold_mass:
			current = Vector2.ZERO
		_impulse_velocity = _impulse_velocity.lerp(current, drag_fraction)
		acceleration += minf(GRAVITY * (_buoyancy * fraction / total_mass), MAX_WATER_LIFT)
		acceleration -= motion.vertical_speed * drag_fraction / delta
		if can_swim():
			drive_speed = lerpf(WALK_SPEED, SWIM_SPEED, fraction)
			acceleration += clampf(swim_intent, -1.0, 1.0) * SWIM_ACCELERATION * load_factor
		else:
			# Shallow feet can wade. A floating body has no swimming stroke.
			drive_speed = lerpf(WALK_SPEED, 0.0, minf(fraction / 0.35, 1.0))

	if squeeze_jammed():
		_impulse_velocity=Vector2.ZERO
		acceleration=minf(0.,acceleration)
	_move_with_contacts(direction.limit_length() * drive_speed * load_factor * movement_multiplier(), delta, acceleration)
	_quick_landing_acceleration=NAN
	refresh_squeeze()
	tick_loaf_rebound(0.)
	if has_passenger() and (not _rider._clear_step(position, _rider.motion.elevation) \
			or not _attachment_space_is_safe(_rider, _rider._carried)):
		position = position_before
		motion.load_snapshot(motion_before, position, surfaces, RECOVERY_HEIGHT)
		motion.vertical_speed = 0.0
		_impulse_velocity = Vector2.ZERO
		velocity = Vector2.ZERO
	if motion.elevation < RECOVERY_HEIGHT:
		if terminal_fall_handler.is_valid() and bool(terminal_fall_handler.call(self)):
			_impulse_velocity=Vector2.ZERO
			velocity=Vector2.ZERO
			motion.vertical_speed=0.0
			_sync_projection()
			return
		position = motion.recover()
		_impulse_velocity = Vector2.ZERO
		velocity = Vector2.ZERO
		recoveries += 1
	elif water == null:
		var drag := GROUND_DRAG if motion.grounded else AIR_DRAG
		_impulse_velocity *= exp(-drag * delta)
	_update_rider_position()
	_sync_projection()


func _current_water() -> WaterVolume:
	var selected: WaterVolume
	var greatest_fraction := 0.0
	# Skip only the exact XY condition the volume itself uses. Always
	# read the current live array and true body dimensions; preserve the
	# original strict comparison and first-volume tie order.
	var point:=position
	var feet:=motion.elevation
	var height:=body_height()
	for volume in water_volumes:
		if not volume.bounds.has_point(point):continue
		var fraction := volume.submerged_fraction(point,feet,height)
		if fraction > greatest_fraction:
			selected = volume
			greatest_fraction = fraction
	return selected


func _air_gravity(gravity: float) -> float:
	return gravity


func _thrust_acceleration() -> float:
	return FLIGHT_ACCELERATION


func movement_multiplier() -> float:
	return drive_multiplier


func _move_with_contacts(drive: Vector2, delta: float, acceleration: float) -> void:
	motion.landing_contact = Vector3.INF
	var remaining := delta
	for contact in range(MAX_CONTACTS):
		velocity = drive + _impulse_velocity
		var displacement := velocity * remaining
		if displacement.length_squared() <= ElevationMotion.EPSILON * ElevationMotion.EPSILON:
			break
		_update_wall_mask(motion.elevation)
		var previous := position
		var hit := move_and_collide(displacement)
		if hit == null:
			_step_vertical(previous, position, remaining, acceleration)
			return
		var fraction_left := clampf(hit.get_remainder().length() / displacement.length(), 0.0, 1.0)
		var after_impact := remaining * fraction_left
		_step_vertical(previous, position, remaining - after_impact, acceleration)
		remaining = after_impact

		var normal := hit.get_normal()
		var incoming := -velocity.dot(normal)
		if incoming <= ElevationMotion.EPSILON:
			break
		planar_impact.emit(hit.get_collider(), incoming)
		var rebound := incoming * _bounciness
		if rebound < ElevationMotion.REST_SPEED:
			rebound = 0.0
		drive = drive.slide(normal)
		_impulse_velocity = (_impulse_velocity.slide(normal) + normal * rebound).limit_length(MAX_IMPULSE_SPEED)
	_step_vertical(position, position, remaining, acceleration)


func _step_vertical(from:Vector2,to:Vector2,dt:float,acceleration:float)->void:
	var slabs:Array[Dictionary]=[]
	for wall in solid_slabs:
		if not _ignores_wall_in_motion(wall) and wall.bounds.grow(foot_radius()).intersects(Rect2(from,Vector2.ZERO).expand(to).grow(.01)):
			slabs.append(wall)
	var effective:=_quick_landing_acceleration if is_finite(_quick_landing_acceleration) and not motion.quick_jump else acceleration
	motion.step(from,to,dt,effective,surfaces,_surface_bounciness(),slabs,foot_radius(),body_height(),_quick_landing_acceleration)


func _surface_bounciness() -> float:
	return _bounciness


# Optional F6 provider supplies an exact compact list of the mask rules
# represented by the real native colliders. Placement/line tests still
# use every authored analytic wall rectangle.
var motion_mask_provider:Callable

func _update_wall_mask(feet: float) -> void:
	# Only the final union is consumed by native collision queries.
	# Calculate it locally rather than re-publishing the same masks to
	# PhysicsServer for every authored wall. Stair exceptions remain live.
	var mask:=0
	var head:=feet+body_height()
	var rules:Array[Dictionary]=motion_mask_provider.call(self) if motion_mask_provider.is_valid() else walls
	for wall in rules:
		if wall.get("stair_step",false):continue
		if feet < float(wall["height"]) - ElevationMotion.EPSILON and (not wall.has("bottom") or head>float(wall.bottom)+ElevationMotion.EPSILON) and not _ignores_wall_in_motion(wall):
			mask|=int(wall["layer"])
	if collision_mask!=mask:collision_mask=mask
	_sync_stair_exceptions(feet)


func _sync_stair_exceptions(feet:float)->void:
	if stair_colliders.is_empty():return
	# One reserved native layer suffices: collision exceptions are per
	# body and actual tread, so equal-height ordinary walls stay solid.
	for row:Dictionary in stair_colliders:
		var wall:Dictionary=row.shape
		var node:StaticBody2D=row.node
		if not is_instance_valid(node):continue
		collision_mask|=int(wall.layer)
		var rise:=float(wall.height)-feet
		var permitted:=rise<=ElevationMotion.EPSILON
		if not permitted and motion.grounded and rise<=ElevationMotion.MAX_STEP_RISE+ElevationMotion.EPSILON:
			var rect:Rect2=wall.bounds
			var nearest:=position.clamp(rect.position,rect.end)
			permitted=clears_walls(nearest,float(wall.height),foot_radius(),solid_slabs,body_height())
		var key:=node.get_instance_id()
		if permitted and not _stair_exceptions.has(key):
			add_collision_exception_with(node)
			_stair_exceptions[key]=true
		elif not permitted and _stair_exceptions.has(key):
			remove_collision_exception_with(node)
			_stair_exceptions.erase(key)


func _ignores_wall_in_motion(_wall: Dictionary) -> bool:
	return false


func fits_motion_walls_at(point: Vector2, height: float) -> bool:
	var obstacles := walls.filter(func(wall: Dictionary): return not _ignores_wall_in_motion(wall))
	return clears_walls(point, height, foot_radius(), obstacles,body_height())


func _sync_projection() -> void:
	_marker.position.y = -motion.elevation
	queue_redraw()


func _draw() -> void:
	if temporary_swim and _current_water() != null:
		var center := Vector2(0.0, -motion.elevation - body_height() * 0.5)
		var radius := maxf(body_height() * 0.8, foot_radius() * 1.5)
		draw_circle(center, radius, Color(0.5, 0.84, 0.94, 0.16))
		draw_arc(center, radius, 0.0, TAU, 32, Color(0.65, 0.9, 1.0, 0.9), 1.5, true)
	var shadow_height := -INF
	for surface in surfaces:
		var bounds: Rect2 = surface["bounds"]
		var height:=ElevationMotion.surface_height(surface,position)
		if (ElevationMotion.surface_contains(surface,position) if surface.has("holes") else bounds.has_point(position)) and height <= motion.elevation + ElevationMotion.EPSILON:
			shadow_height = maxf(shadow_height, height)
	if not is_finite(shadow_height):
		return
	draw_set_transform(Vector2(0.0, -shadow_height), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, foot_radius(), Color(0.05, 0.04, 0.1, 0.65))


func foot_radius() -> float:
	return FOOT_RADIUS * body_size


func body_height() -> float:
	return minf(BODY_HEIGHT*body_size,squeeze_height)


func squeeze_jammed()->bool:
	return motion.grounded and is_squeezed()


func is_squeezed()->bool:
	return is_finite(squeeze_height) and squeeze_height < BODY_HEIGHT*body_size-.01


func ceiling_clearance(point:Vector2,feet:float,radius:float,require_center:=false)->float:
	var clearance:=INF
	for slab in solid_slabs:
		if _ignores_wall_in_motion(slab):continue
		var rect:Rect2=slab.bounds
		if require_center and not rect.has_point(point):continue
		if point.distance_to(point.clamp(rect.position,rect.end))>=radius-.01:continue
		var gap:=float(slab.bottom)-feet
		if gap>0.:clearance=minf(clearance,gap)
	return clearance


# Once a genuine falling or transported body is no longer confined, the
# ordinary form returns. No new identity or stored permanent extra size.
func refresh_squeeze()->void:
	if not is_squeezed():return
	var gap:=ceiling_clearance(position,motion.elevation,foot_radius())
	if not is_finite(gap) or gap>=BODY_HEIGHT*body_size-.01:
		if clears_walls(position,motion.elevation,foot_radius(),walls,BODY_HEIGHT*body_size):squeeze_height=INF
	elif gap>=squeeze_height-.01:
		squeeze_height=gap


# The capsule changes physical shape only at its release transaction.
# A soft elastic pose follows at the real simulation clock. Unfolding
# also causes a small genuine hop; a pinned loaf can only jiggle.
func begin_loaf_rebound(was_squeezed:bool)->bool:
	if was_squeezed==is_squeezed():return false
	loaf_rebound_mode="FOLD" if is_squeezed() else "UNFOLD"
	loaf_rebound_remaining=LOAF_REBOUND_SECONDS
	if loaf_rebound_mode=="UNFOLD" and motion.grounded:_take_off(118.)
	return true


func tick_loaf_rebound(dt:float)->void:
	if loaf_rebound_remaining<=0.:return
	if (loaf_rebound_mode=="FOLD")!=is_squeezed():
		loaf_rebound_remaining=0.
	else:loaf_rebound_remaining=maxf(0.,loaf_rebound_remaining-dt)
	if loaf_rebound_remaining<=0.:loaf_rebound_mode=""


static func loaf_rebound_sample(mode:String,progress:float)->Vector2:
	var t:=clampf(progress,0.,1.)
	var wave:=cos(t*3.*PI)*pow(1.-t,2.)
	if mode=="FOLD":
		return Vector2(1.+.18*wave,1.-.12*absf(wave))
	return Vector2(1.+.14*wave,1.-.26*wave)


func loaf_rebound_scale()->Vector2:
	if loaf_rebound_remaining<=0.:return Vector2.ONE
	return loaf_rebound_sample(loaf_rebound_mode,1.-loaf_rebound_remaining/LOAF_REBOUND_SECONDS)


func visual_squeeze_ratio(shown_size:float)->float:
	var gap:=squeeze_height
	# The existing size preview shows the same proposed physical shape.
	if motion.grounded and shown_size>=MIN_SQUEEZE_SIZE:
		gap=minf(gap,ceiling_clearance(position,motion.elevation,FOOT_RADIUS*shown_size,true))
	return clampf(gap/maxf(.01,BODY_HEIGHT*shown_size),MIN_SQUEEZE_RATIO,1.0)


func fits_walls_at(point: Vector2, elevation: float, radius: float) -> bool:
	var head:=radius*BODY_HEIGHT/FOOT_RADIUS
	if is_squeezed() and point.is_equal_approx(position) and is_equal_approx(elevation,motion.elevation):
		head=body_height()*radius/maxf(.01,foot_radius())
	return clears_walls(point,elevation,radius,walls,head)


static func clears_walls(point: Vector2, elevation: float, radius: float,
		room_walls: Array[Dictionary],head_height:=-1.0) -> bool:
	if head_height<0.:head_height=radius*BODY_HEIGHT/FOOT_RADIUS
	for wall in room_walls:
		if elevation >= float(wall["height"]):
			continue
		if wall.has("bottom") and elevation+head_height<=float(wall.bottom)+ElevationMotion.EPSILON:
			continue
		var bounds: Rect2 = wall["bounds"]
		if wall.get("stair_step",false) and float(wall.height)-elevation<=ElevationMotion.MAX_STEP_RISE+ElevationMotion.EPSILON and not bounds.has_point(point):continue
		var closest := point.clamp(bounds.position, bounds.end)
		if point.distance_to(closest) < radius - 0.01:
			return false
	return true


func support_margin_for_size(value: float) -> float:
	return minf(14.0 * value, FOOT_RADIUS * value + support_extra_limit)


func _apply_body_size(value: float) -> void:
	body_size = value
	if BODY_HEIGHT*body_size<=squeeze_height+.01:squeeze_height=INF
	motion.safe_margin = support_margin_for_size(value)
	motion.footprint_radius=foot_radius()
	if _footprint != null:
		_footprint.radius = foot_radius()
	if _marker != null:
		_marker.scale = Vector2(value,value*visual_squeeze_ratio(value))
		queue_redraw()


static func segment_clears_walls(source: Vector3, target: Vector3, walls: Array[Dictionary]) -> bool:
	var from := Vector2(source.x, source.y)
	var to := Vector2(target.x, target.y)
	var low := minf(source.z, target.z)
	for wall in walls:
		if wall.has("bottom"):
			if _segment_hits_slab(source,target,wall):return false
			continue
		if float(wall["height"]) <= low:
			continue
		var bounds: Rect2 = wall["bounds"]
		if (bounds.has_point(from) and source.z < wall["height"]) or (bounds.has_point(to) and target.z < wall["height"]):
			return false
		var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y),
			bounds.end, Vector2(bounds.position.x, bounds.end.y)]
		for index in 4:
			var hit: Variant = Geometry2D.segment_intersects_segment(from, to, corners[index], corners[(index + 1) % 4])
			if hit != null:
				var fraction := from.distance_to(hit) / maxf(from.distance_to(to), 0.001)
				if lerpf(source.z, target.z, fraction) < float(wall["height"]):
					return false
	return true


static func _segment_hits_slab(source:Vector3,target:Vector3,wall:Dictionary)->bool:
	var a:=Vector2(source.x,source.y)
	var b:=Vector2(target.x,target.y)
	var rect:Rect2=wall.bounds
	var interval:=ElevationMotion.rect_interval(a,b-a,rect)
	if interval.x>interval.y:return false
	var h1:=lerpf(source.z,target.z,interval.x)
	var h2:=lerpf(source.z,target.z,interval.y)
	return minf(h1,h2)<float(wall.height) and maxf(h1,h2)>float(wall.bottom)
