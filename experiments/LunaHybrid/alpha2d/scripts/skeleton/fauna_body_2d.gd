extends "res://alpha2d/scripts/skeleton/entity_body_2d.gd"
## Natural individuals keep their Entity and modules through a death cycle.

signal respawned(identity: String)
signal death_started(identity: String)

const RESPAWN_SECONDS := 180.0
const BLINK_SECONDS := 4.0
const BLINK_INITIAL_RATE := 3.8 # Visible/hidden switches per second, not flashes.
const BLINK_FINAL_RATE := 5.8

var birth_point := Vector2.ZERO
var birth_height := 0.0
var death_remaining := 0.0
var death_episode_id := ""
var last_revived_death_episode_id := ""
# Optional scene-level interception of resolved lethal damage.
var lethal_recovery:Callable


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
		if key == "asleep" and value == true and not get_parameter("alive"):
			return false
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
		release_passenger_after_loss("DEATH")
	record.parameters["alive"] = false
	if magic_stasis_scaled_clock:magic_stasis_remaining=0.0
	paralysis_remaining = 0.0
	record.parameters["asleep"] = false
	sleep_remaining = 0.0
	voluntary_rest=false
	death_remaining = RESPAWN_SECONDS if life_suspended_remaining <= 0.0 else 0.0
	death_episode_id = ""
	last_revived_death_episode_id = ""
	if life_suspended_remaining <= 0.0:
		death_started.emit(entity_id)
	_stop_active_motion()
	return true


func take_fire_damage(amount: int) -> void:
	take_resolved_damage(amount)


# Same resolved health lifecycle; caller chooses the contact source.
func take_resolved_damage(amount: int) -> void:
	if amount <= 0 or not get_parameter("alive"):
		return
	# Do not replace the nonlethal contract of other scenes or damage sources.
	if record.registry.get_spec(record.category,"health")["min"] > 0.0:
		take_nonlethal_damage(amount)
		return
	sleep_remaining = 0.0
	voluntary_rest=false
	var health := maxi(0, int(get_parameter("health")) - _size_scaled_damage(amount))
	if health==0 and lethal_recovery.is_valid() and lethal_recovery.call(self):return
	if record.set_parameter("health",health) and health == 0:
		thermal_state = {}
		set_parameter("alive",false)
		_update_death_visual()


func _revive(automatic: bool) -> bool:
	if life_suspended_remaining <= 0.0:
		if automatic:
			var point := _respawn_point()
			if not point.is_finite() or not motion.start_on_safe_support(point, birth_height, surfaces):
				return false
			position = point
			velocity = Vector2.ZERO
			_impulse_velocity = Vector2.ZERO
		else:
			last_revived_death_episode_id = death_episode_id
		record.parameters["asleep"] = false
		sleep_remaining = 0.0
	voluntary_rest=false
	record.parameters["alive"] = true
	record.set_parameter("health", get_parameter("max_health"))
	death_remaining = 0.0
	death_episode_id = ""
	life_suspended_remaining = 0.0
	show()
	if _marker != null:
		_marker.rotation = 0.0
		_sync_projection()
	return true


func _respawn_point() -> Vector2:
	# Prefer the authored birth point and keep alternatives in its immediate
	# surroundings. Never displace a living body or use a temporary bridge.
	if _can_respawn_at(birth_point):
		return birth_point
	var step := maxf(foot_radius(), FOOT_RADIUS) * 2.0
	for distance: float in [step, step * 2.0]:
		for offset: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP,
				Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var point := birth_point + offset * distance
			if _can_respawn_at(point):
				return point
	return Vector2.INF


func _can_respawn_at(point: Vector2) -> bool:
	return motion._has_support(point, birth_height, surfaces, true) \
		and fits_walls_at(point, birth_height, foot_radius()) and _release_is_clear(point, birth_height, birth_height)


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
	if not state is Dictionary or not state.get("alive") is bool or not state.get("asleep") is bool:
		return false
	# A permanent (wand-set) sleep is distinct from the timed potion sleep.
	# Species with an editable sleep state must round-trip it just like HP.
	if state.asleep and (not state.alive or not can_edit_parameter("asleep")):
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
	record.parameters["asleep"] = state["asleep"]
	death_remaining = float(delay)
	death_episode_id = episode
	last_revived_death_episode_id = ""
	return true


func _physics_process(delta: float) -> void:
	if world_motion_scale <= 0.0: return
	if stowed:
		return
	if magic_stasis_remaining > 0.0:
		super._physics_process(delta)
		return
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
	# Integrate the increasing switch rate instead of changing an interval
	# under a running modulus (which can introduce irregular flashes).
	var switches := elapsed * BLINK_INITIAL_RATE + .5 * (BLINK_FINAL_RATE - BLINK_INITIAL_RATE) * elapsed * elapsed / BLINK_SECONDS
	visible = elapsed < BLINK_SECONDS and floori(switches) % 2 == 0
