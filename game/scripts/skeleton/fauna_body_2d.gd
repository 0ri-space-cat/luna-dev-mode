extends "res://scripts/skeleton/entity_body_2d.gd"
## Natural individuals keep their Entity and modules through a death cycle.

signal respawned(identity: String)
signal death_started(identity: String)

const RESPAWN_SECONDS := 180.0
const BLINK_SECONDS := 1.0
const BLINK_COUNT := 5

var birth_point := Vector2.ZERO
var birth_height := 0.0
var aquatic_bounds := Rect2()
var aquatic_habitat := ""
var death_remaining := 0.0
var death_episode_id := ""
var last_revived_death_episode_id := ""
var _swim_direction := 1.0


func supports_consumable_life() -> bool:
	return true


func is_in_early_revival_window() -> bool:
	return not get_parameter("alive") and life_suspended_remaining <= 0.0 \
		and death_remaining > RESPAWN_SECONDS - BLINK_SECONDS


func can_edit_parameter(key: String) -> bool:
	if key == "alive":
		return true
	return super.can_edit_parameter(key)


func set_parameter(key: String, value: Variant) -> bool:
	if key != "alive":
		return super.set_parameter(key, value)
	if not value is bool:
		return false
	if value == get_parameter("alive"):
		return true
	if value:
		if life_suspended_remaining <= 0.0 and not is_in_early_revival_window():
			return false
		return _revive(false)
	if is_attached():
		_detach_from_carrier()
	if has_passenger():
		var passenger := _rider
		if not passenger._try_release():
			passenger._detach_from_carrier()
			passenger._recover_after_carrier_loss()
	record.parameters["alive"] = false
	sleep_remaining = 0.0
	death_remaining = RESPAWN_SECONDS if life_suspended_remaining <= 0.0 else 0.0
	death_episode_id = ""
	last_revived_death_episode_id = ""
	if life_suspended_remaining <= 0.0:
		death_started.emit(entity_id)
	_stop_active_motion()
	return true


func _revive(automatic: bool) -> bool:
	if life_suspended_remaining <= 0.0:
		if automatic:
			if not fits_walls_at(birth_point, birth_height, foot_radius()) \
					or not motion.start_on_safe_support(birth_point, birth_height, surfaces):
				return false
			position = birth_point
			velocity = Vector2.ZERO
			_impulse_velocity = Vector2.ZERO
		else:
			last_revived_death_episode_id = death_episode_id
	record.parameters["alive"] = true
	record.set_parameter("health", record.registry.get_spec(record.category, "health")["default"])
	death_remaining = 0.0
	death_episode_id = ""
	life_suspended_remaining = 0.0
	show()
	if _marker != null:
		_marker.rotation = 0.0
		_sync_projection()
	return true


func set_death_episode_id(value: String) -> bool:
	if get_parameter("alive") or life_suspended_remaining > 0.0 or death_remaining <= 0.0 \
			or value.is_empty() or value.length() > 128:
		return false
	death_episode_id = value
	return true


func life_snapshot() -> Dictionary:
	var data := super.life_snapshot()
	data["respawn_remaining"] = death_remaining
	data["death_episode_id"] = death_episode_id
	return data


func restore_life(state: Variant) -> bool:
	if not state is Dictionary or not state.get("alive") is bool or state.get("asleep") != false:
		return false
	var delay: Variant = state.get("respawn_remaining", 0.0)
	var episode: Variant = state.get("death_episode_id", "")
	if typeof(delay) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(delay)) \
			or float(delay) < 0.0 or float(delay) > RESPAWN_SECONDS or (state["alive"] and float(delay) != 0.0) \
			or not episode is String or episode.length() > 128 \
			or (state["alive"] and not episode.is_empty()):
		return false
	if not _restore_health(state):
		return false
	record.parameters["alive"] = state["alive"]
	death_remaining = float(delay)
	death_episode_id = episode
	last_revived_death_episode_id = ""
	return true


func has_vital_swim() -> bool:
	return swim_in(record.get_components())


static func swim_in(components: Dictionary) -> bool:
	var abilities: Dictionary = components.get("ABILITY_SET", {})
	if "SWIM" in abilities.get("ids", []):
		return true
	for instance in abilities.get("instances", {}).values():
		if instance["ability_id"] == "SWIM" and instance["enabled"]:
			return true
	return false


func is_vitally_deprived() -> bool:
	if not aquatic_bounds.has_area() or not get_parameter("alive") or has_vital_swim():
		return false
	var water := _current_water()
	return water != null and water.submerged_fraction(position, motion.elevation, body_height()) >= 0.65


func _physics_process(delta: float) -> void:
	if stowed:
		return
	if magic_stasis_remaining > 0.0:
		super._physics_process(delta)
		return
	if aquatic_bounds.has_area():
		configure_water(0.0, has_vital_swim())
	if not get_parameter("alive") and life_suspended_remaining <= 0.0:
		death_remaining = maxf(0.0, death_remaining - delta * motion_time_scale())
		_update_death_visual()
		if death_remaining == 0.0 and _revive(true):
			respawned.emit(entity_id)
			return
		elif not visible:
			return
	elif life_suspended_remaining > 0.0:
		_update_death_visual()
	super._physics_process(delta)


func _ready() -> void:
	super._ready()
	_update_death_visual()


func _update_death_visual() -> void:
	if get_parameter("alive"):
		return
	_marker.rotation = PI / 2.5
	if life_suspended_remaining > 0.0:
		show()
		return
	var elapsed := RESPAWN_SECONDS - death_remaining
	visible = elapsed < BLINK_SECONDS and floori(elapsed / BLINK_SECONDS * BLINK_COUNT * 2.0) % 2 == 0


func _wander_on_support(delta: float) -> Vector2:
	if not aquatic_bounds.has_area():
		return super._wander_on_support(delta)
	var can_swim_here := has_vital_swim()
	var limits := aquatic_bounds.grow(-20.0)
	if can_swim_here and magic_illusion_target.is_finite():
		var illusion := magic_illusion_target.clamp(limits.position, limits.end)
		return position.direction_to(illusion) if position.distance_to(illusion) > 14.0 else Vector2.ZERO
	var angel := sensed_angel()
	if can_swim_here and angel != null:
		var point := angel.position.clamp(limits.position, limits.end)
		var gap := foot_radius() + angel.foot_radius() + 12.0
		return position.direction_to(point) if position.distance_to(point) > gap else Vector2.ZERO
	if can_swim_here and _uses_alchemy_social_motion():
		var stimulus := _alchemy_social_target()
		if stimulus != null:
			var point := stimulus.position.clamp(limits.position, limits.end)
			var gap := foot_radius() + stimulus.foot_radius() + (12.0 if alchemy_disposition["mode"] == "CHARM" else 7.0)
			return position.direction_to(point) if position.distance_to(point) > gap else Vector2.ZERO
	if can_swim_here and profile_interest.is_finite():
		# Swim toward the stimulus only inside the actual water bounds.
		var target := profile_interest.clamp(limits.position, limits.end)
		if target.distance_to(position) <= profile_interest_gap:
			return Vector2.ZERO
		return (target - position).normalized()
	if position.x <= limits.position.x:
		_swim_direction = 1.0
	elif position.x >= limits.end.x:
		_swim_direction = -1.0
	return Vector2(_swim_direction, 0.0) if can_swim_here else Vector2.ZERO
