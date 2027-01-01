extends "res://alpha2d/scripts/skeleton/elevation_body_2d.gd"
## An EntityRecord and a real 2D+Z body share one stable world ID.

const EntityRecord = preload("res://alpha2d/scripts/core/entity_record.gd")
const Parameters = preload("res://alpha2d/scripts/skeleton/entity_parameters_2d.gd")

const Brain = preload("res://alpha2d/scripts/runtime2d/behavior_brain_2d.gd")
const ConsumableProfile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const HeroProfile = preload("res://alpha2d/scripts/skeleton/hero_profile_2d.gd")
const COMPOSED_PET_ID := "TAMAGOTCHI_PET"
const SEAT_HEIGHT := 16.0
const SEAT_CAPACITY := 2.0
const SINK_DEPTH := 16.0
const BODY_OBSTACLE_LAYER := 1 << 8
const GLIDE_LIFT := 90.0
const GLIDE_GRAVITY := 0.24
const GLIDE_DRAG := 4.0
const JET_THRUST := 1080.0
const STONE_MASS_FACTOR := 4.0
const TITAN_MASS_FACTOR := 5.0
const TITAN_SIZE_FACTOR := 1.8
const TITAN_MAX_SIZE := 3.0
const REACTION_MAX_SIZE:=7.5
const REACTION_MAX_FACTOR:=5.0
const SHRINK_FACTOR := 0.5
const GROW_FACTOR := 1.6
const LOCAL_SLOW := 0.55
const LOCAL_FAST := 1.7
const ALCHEMY_DISPOSITION_RANGE := 200.0
const ALCHEMY_SHOVE_INTERVAL := 1.5
const ALCHEMY_PROTECTION_RANGE := 125.0
var brain := Brain.new()
var world_registry
var navigation = null
# Default empty: only the F6 host installs this optional directed route law.
var directed_navigation_provider: Callable
# Explicitly installed by the Meadows host; Adventure retains its old behavior.
var attack_drive_provider: Callable
var spaced_pursuit := false
# Optional short authored voluntary-motion hold; external physics remains.
var voluntary_motion_block_provider:Callable
# Optional F6 physical XYZ intent. No behavior changes in Adventure.
var volumetric_drive_provider: Callable
var volumetric_release_provider: Callable
# Optional physical seam callback, invoked only after native movement.
var volumetric_crossing_provider: Callable
var directed_height_region: Callable
# Optional physical ecology intent. Adventure and ordinary bodies leave it unset.
var ecological_social_provider:Callable
var _last_ecological_target:=""

var record: EntityRecord
# Optional reference to the real scene sampler's current scope index.
# F6 sets it with the provider; direct Adventure values keep null.
var environmental_wind_scope_index:Variant=null
# Optional F6 process-local identity witness. The normal address/visibility
# fields and every Adventure call keep their established semantics.
var track_local_history:=false
var local_history_epoch:=0
var location_id := "":
	set(value):
		if track_local_history and location_id!=value:local_history_epoch+=1
		location_id=value
var step_obstacle: AlphaSkeletonElevationBody2D
var secondary_step_obstacle: AlphaSkeletonElevationBody2D
var autonomous_destination := Vector2.INF
# Transient flight intent, derived from ordinary resident schedule.
var autonomous_flight_target := Vector3.INF
var _autonomous_flight_engaged := false
const MAX_SLEEP_SECONDS := float(ConsumableProfile.SLEEP_LIMIT)
var sleep_remaining := 0.0
var voluntary_rest := false
# Personal experience, not a bridge collision/access parameter.
var hidden_bridge_confident := false
# Optional local encounters have their own transient goal, never owning the scripted route.
var ambient_destination := Vector2.INF
# Soot stimuli are derived from real local gaze/light, never persisted as AI edits.
var soot_destination := Vector2.INF
var soot_avoidance_source := Vector2.INF
var magic_stasis_remaining := 0.0
var magic_stasis_scaled_clock := false # Meadows opts in; Adventure keeps original timing.
# A defensive shock interrupts voluntary motion, not gravity or external forces.
# Separate from spatial STASIS and alchemical roots; saved per actual body.
const PARALYSIS_SECONDS := 1.6
var paralysis_remaining := 0.0
var magic_illusion_target := Vector2.INF
# Transient musical interest; never overwrites autonomous scripts or saved relationships.
var music_interest := Vector2.INF
# Transient innate attraction, never serialized as a permanent relationship.
var profile_interest := Vector2.INF
var profile_interest_gap := 0.0
var _ability_glow: PointLight2D
var temporary_ability := ""
var food_effects: Array = []
var consumable_flight_remaining := 0.0
var jet_remaining := 0.0
var glide_remaining := 0.0
var stone_remaining := 0.0
var titan_remaining := 0.0
# Independent physical form lease from the F6 reactive module. Zero/one
# defaults leave other scenes and the alchemy slots unchanged.
var turning_red_remaining:=0.0
var turning_red_recovery:=0.0
var turning_red_factor:=1.0
var potion_size_mode := ""
var potion_size_remaining := 0.0
var tempo_remaining := 0.0
var tempo_fast := false
var alchemy_disposition := {}
var consumable_glow_remaining := 0.0
var life_suspended_remaining := 0.0
var alchemy_regen_remaining := 0.0
var body_obstacle_enabled := false
var energy_remaining := 0.0
var sprinting := false
# Scene tuning, not a mutable Entity property. Adventure keeps its default.
var player_sprint_multiplier := 1.45
var vortex_captured := false
var stowed := false:
	set(value):
		if track_local_history and stowed!=value:local_history_epoch+=1
		stowed=value
var companion_owner := ""
var companion_follow_offset := Vector2.ZERO
var companion_mood := 1.0:
	set(value):
		var was_low := companion_mood < 0.5
		companion_mood = value
		if was_low != (companion_mood < 0.5):
			queue_redraw()
var sink_remaining := 0.0
var ghost_phased := false:
	set(value):
		ghost_phased = value
		motion.anchor_clearance = _ghost_anchor_clear if value else Callable()
var ghost_remaining := 0.0
var garden_calm := false
var root_remaining := 0.0
var magnet_remaining := 0.0
var angel_remaining := 0.0
var angel_source: AlphaSkeletonElevationBody2D
var electric_charge := {}
var luna_obscured := false
var thermal_state := {}:
	set(value):
		thermal_state = value
		_update_thermal_tint()
		queue_redraw()


func get_world_location_id() -> String:
	return "" if stowed else location_id


func is_stowed() -> bool:
	return stowed


func set_stowed(value: bool) -> void:
	stowed = value
	visible = not value
	process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	if not value:refresh_squeeze()
	if value:
		if magic_stasis_scaled_clock:magic_stasis_remaining=0.0
		_stop_active_motion()
		_impulse_velocity = Vector2.ZERO
		velocity = Vector2.ZERO


const RELATION_CARD_VALUES := ["NEUTRAL", "FRIEND", "HOSTILE", "AFRAID", "LOYAL"]
var uses_relation_cards := false
var _relation_cards := {}
var _relation_cards_initialized := false


func relation_cards() -> Dictionary:
	if not uses_relation_cards:
		return {}
	var cards := {"LUNA": str(record.get_parameter("luna_relation"))}
	if record.category == "fox":
		cards["fox"] = "FRIEND"
	return cards if not _relation_cards_initialized else _relation_cards.duplicate()


func set_relation_cards(cards: Dictionary) -> void:
	_relation_cards = cards.duplicate()
	_relation_cards_initialized = true
	# Old components still read the Luna relation. Loyalty has its own motion below.
	var legacy: String = cards.get("LUNA", "NEUTRAL")
	record.parameters["luna_relation"] = "FRIEND" if legacy == "LOYAL" else legacy


func relation_to(other: Node) -> String:
	var key: String = other.record.category if other.record.category != "player" else "LUNA"
	var cards := relation_cards()
	return str(cards.get(key, "NEUTRAL"))


func _social_rules() -> Dictionary:
	if not uses_relation_cards:
		return {}
	return _relation_cards if _relation_cards_initialized else {}


func _personal_directed_relation() -> bool:
	for value: String in _social_rules().values():
		if value in ["HOSTILE", "AFRAID", "LOYAL"]:
			return true
	return false


func _ecological_social_directive()->Dictionary:
	if not ecological_social_provider.is_valid():return {}
	var result:Variant=ecological_social_provider.call(self)
	var directive:Dictionary=result if result is Dictionary else {}
	# Some species return to their own non-brain patrol as soon as the
	# external cause disappears. Retire only that cached ecological chase;
	# other real personal intent must never be reported as a stale threat.
	if directive.is_empty() and not _last_ecological_target.is_empty():
		if not _personal_directed_relation() and get_parameter("luna_relation")=="NEUTRAL" and get_parameter("behavior_mode") in ["WANDER","AUTO"] and brain.last_resolved_mode=="CHASE" and brain.last_target_id==_last_ecological_target:
			brain.last_target_id=""
			brain.last_resolved_mode="IDLE"
			brain.last_spatial_route=false
		_last_ecological_target=""
	return directive


func _take_ecological_intent()->Dictionary:
	var directive:=_ecological_social_directive()
	_last_ecological_target=directive.get("target","")
	return directive


func has_directed_relation() -> bool:
	return _personal_directed_relation() or not _ecological_social_directive().is_empty()


func _social_directive() -> Dictionary:
	if world_registry==null:return {}
	var cards := _social_rules()
	if not _personal_directed_relation():
		return _take_ecological_intent()
	var candidates: Array[Dictionary] = world_registry.candidates_2d(entity_id, global_position,"ANY",
		float(get_parameter("sense_range")) * brain.PIXELS_PER_UNIT, location_id)
	var chosen: Dictionary = {}
	var rank := 0
	var distance := INF
	for entry: Dictionary in candidates:
		var other = world_registry.get_entity(entry.id)
		if not _can_sense_directed_target(other) or other.stowed:
			continue
		var relation: String = cards.get("LUNA" if other.record.category == "player" else other.record.category, "NEUTRAL")
		var which := {"AFRAID":"FLEE","LOYAL":"FOLLOW","HOSTILE":"CHASE"}.get(relation,"") as String
		var priority := int({"AFRAID":3,"LOYAL":2,"HOSTILE":1}.get(relation,0))
		if priority == 0 or (relation == "HOSTILE" and alchemy_pauses_pursuit()):
			continue
		var d := global_position.distance_squared_to(entry.position)
		if priority < rank or (priority == rank and d >= distance):
			continue
		chosen = {"mode":which,"target":str(entry.id)}
		rank = priority
		distance = d
	# A devoted creature gets between its friend and an active pursuer.
	if chosen.get("mode") == "FOLLOW":
		var friend = world_registry.get_entity(chosen.target)
		for entry: Dictionary in candidates:
			var pursuer = world_registry.get_entity(entry.id)
			if pursuer != friend and _can_sense_social_target(pursuer) and not pursuer.stowed \
					and pursuer.has_method("is_pursuing") and pursuer.is_pursuing(chosen.target):
				return {"mode":"GUARD","target":str(entry.id),
					"point":friend.global_position.lerp(pursuer.global_position,.5)}
	if not chosen.is_empty():
		_last_ecological_target=""
		return chosen
	return _take_ecological_intent()


# Personal loyalty blocks outgoing directed harm, not damage from the world.
func can_directly_harm(target_id: String) -> bool:
	if stowed or (not companion_owner.is_empty() and target_id == companion_owner):
		return false
	if uses_relation_cards and world_registry != null:
		var other = world_registry.get_entity(target_id)
		if other != null and other.get("record") != null and relation_to(other) in ["FRIEND","LOYAL"]:
			return false
	return target_id != alchemy_disposition.get("source") or alchemy_disposition.get("mode") not in ["COMPANION", "UMBRELLA"]


func get_parameter(key: String) -> Variant:
	if key == "luna_relation" and not companion_owner.is_empty():
		return "FRIEND"
	if key == "asleep" and sleep_remaining > 0.0:
		return true
	return record.get_parameter(key)


func can_edit_parameter(key: String) -> bool:
	if key == "see_invisible":
		return record.category == "player" and not record.registry.get_spec(record.category,key).is_empty()
	if key == "max_health":
		return record.category not in ["player", "food", "drink", "prop", "plant", "fridge", "administrator", "wand"]
	if key == "luna_relation" and not companion_owner.is_empty():
		return false
	if key in ["edible", "portions"]:
		return record.category in ["food", "drink"]
	if key == "alive":
		return record.category in ["fridge", "prop"]
	if key == "asleep":
		return record.category == "yeti"
	if key == "rideable":
		return _seat_capacity > 0.0
	if key == "pickable":
		return record.category != "player"
	return key in Parameters.PHYSICS_FIELDS or key in Parameters.BEHAVIOR_FIELDS or key in ["size", "speed", "color", "ai_enabled", "control_source", "gravity_scale"]


func _ready() -> void:
	super._ready()
	_marker.color = get_parameter("color")
	_sync_ability_glow()
	_sync_potion_projection()
	refresh_form_marker()
	_update_thermal_tint()


func refresh_form_marker() -> void:
	if not is_instance_valid(_marker):
		return
	if record.category == "prop" and record.display_name == "Гравитационный компас":
		# The shape is shared by the unique original and any ordinary copy.
		_marker.polygon = PackedVector2Array([Vector2(0, -26), Vector2(12, -16),
			Vector2(9, -5), Vector2(0, 0), Vector2(-9, -5), Vector2(-12, -16)])
		var needle := Line2D.new()
		needle.points = PackedVector2Array([Vector2(-4, -7), Vector2(4, -19)])
		needle.width = 3.0
		needle.default_color = Color("705272")
		_marker.add_child(needle)
	elif entity_id == "C1_UMBRELLA":
		_marker.polygon = PackedVector2Array([
			Vector2(-18, 0), Vector2(0, -27), Vector2(18, 0), Vector2(10, 0),
			Vector2(7, -7), Vector2(4, 0), Vector2(3, 18), Vector2(7, 20),
			Vector2(-2, 20), Vector2(1, 18), Vector2(-1, 0),
		])
	elif record.category == "mouse":
		_marker.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-12, -11), Vector2(-7, -23), Vector2(-2, -15), Vector2(4, -15), Vector2(9, -23), Vector2(12, -9), Vector2(12, 0)])
	elif record.category in ["cat", "fox"]:
		_marker.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-13, -17), Vector2(-11, -29), Vector2(-3, -22), Vector2(3, -22), Vector2(11, -29), Vector2(13, -17), Vector2(12, 0)])
	elif record.category == "ray":
		_marker.polygon = PackedVector2Array([Vector2(-20, -10), Vector2(-10, -21), Vector2(0, -17), Vector2(10, -21), Vector2(20, -10), Vector2(0, 0)])
	elif record.category == "lizard":
		_marker.polygon = PackedVector2Array([Vector2(-16, -4), Vector2(-8, -17), Vector2(7, -17), Vector2(13, -9), Vector2(20, -2), Vector2(8, 0), Vector2(-8, 0)])
	elif record.category == "soot_sprite":
		# Provisional original silhouette; the final sprites remain on art pause.
		_marker.polygon = PackedVector2Array([Vector2(-10, 0), Vector2(-14, -8),
			Vector2(-10, -14), Vector2(-14, -20), Vector2(-5, -18), Vector2(0, -25),
			Vector2(5, -18), Vector2(14, -20), Vector2(10, -14), Vector2(14, -8), Vector2(10, 0)])
	elif record.category == "frog":
		_marker.polygon = PackedVector2Array([Vector2(-13, 0), Vector2(-13, -5), Vector2(-10, -5),
			Vector2(-10, -19), Vector2(-3, -19), Vector2(-3, -16), Vector2(3, -16), Vector2(3, -19),
			Vector2(10, -19), Vector2(10, -5), Vector2(13, -5), Vector2(13, 0)])
	elif record.category == "emot":
		_marker.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-16, -12), Vector2(-10, -26), Vector2(0, -30), Vector2(10, -26), Vector2(16, -12), Vector2(12, 0)])
	elif record.category == "emot_giant":
		_marker.polygon = PackedVector2Array([Vector2(-10, 0), Vector2(-15, -17), Vector2(-17, -38), Vector2(0, -46), Vector2(17, -38), Vector2(15, -17), Vector2(10, 0), Vector2(0, -10)])
	elif record.category in ["resident", "trollik"]:
		_marker.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-9, -19), Vector2(0, -BODY_HEIGHT), Vector2(9, -19), Vector2(12, 0)])


func has_active_ability(ability_id: String) -> bool:
	if motion.fast_stationary:return record.has_enabled_ability_instance(ability_id)
	for module in record.get_component("ABILITY_SET").get("instances", {}).values():
		if module["enabled"] and module["ability_id"] == ability_id:
			return true
	return false


func uses_module(ability_id:String) -> bool:
	return get_parameter("alive") and (temporary_ability==ability_id or has_active_ability(ability_id) or (record.lists_ability(ability_id) if motion.fast_stationary else record.get_component("ABILITY_SET").get("ids",[]).has(ability_id)))


func emits_local_light() -> bool:
	var alive: bool = get_parameter("alive")
	return (consumable_glow_remaining > 0.0 and (alive or record.category in ["prop", "fridge"])) \
		or (alive and (has_active_ability("GLOW") or temporary_ability == "GLOW"))


func _sync_ability_glow() -> void:
	var enabled := emits_local_light()
	if enabled and not is_instance_valid(_ability_glow):
		_ability_glow = PointLight2D.new()
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(1.0, 0.9, 0.6, 1.0), Color(1.0, 0.9, 0.6, 0.0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 160
		texture.height = 160
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_ability_glow.texture = texture
		_ability_glow.energy = 0.9
		_marker.add_child(_ability_glow)
	if is_instance_valid(_ability_glow):
		_ability_glow.enabled = enabled


func set_parameter(key: String, value: Variant) -> bool:
	if not can_edit_parameter(key) or (key == "luna_relation" and not companion_owner.is_empty()):
		return false
	if key == "max_health":
		return set_max_health(value)
	if key in ["edible", "portions", "see_invisible"]:
		return record.set_parameter(key, value)
	if key in Parameters.ATTACHMENT_FIELDS:
		if not value is bool:
			return false
		if not value and (has_rider() if key == "rideable" else is_carried()):
			return false
		record.parameters[key] = value
		return true
	if key in Parameters.BEHAVIOR_FIELDS or key == "color":
		var checked: Dictionary = record.registry.normalize(record.category, key, value)
		if not checked["ok"]:
			return false
		if key in ["behavior_mode","target_group"] and record.get_parameter(key)!=checked["value"] and attack_drive_provider.is_valid():attack_drive_provider.call(self,null,0.)
		record.parameters[key] = checked["value"]
		if key == "luna_relation" and uses_relation_cards and _relation_cards_initialized:
			_relation_cards["LUNA"] = checked["value"]
		if key == "color" and _marker != null:
			_marker.color = checked["value"]
		return true
	if key == "gravity_scale":
		var checked: Dictionary = record.registry.normalize(record.category, key, value)
		if not checked["ok"]:
			return false
		gravity_scale = float(checked["value"])
		record.parameters[key] = gravity_scale
		return true
	if key in ["size", "speed"]:
		var checked: Dictionary = record.registry.normalize(record.category, key, value)
		if not checked["ok"]:
			return false
		var number := float(checked["value"])
		if key == "size" and not _try_resize(_active_body_size(number)):
			return false
		if key == "speed":
			drive_multiplier = number / 2.0
		record.parameters[key] = number
		return true
	if key in ["ai_enabled", "control_source"]:
		var checked: Dictionary = record.registry.normalize(record.category, key, value)
		if not checked["ok"]:
			return false
		record.parameters[key] = checked["value"]
		if key == "control_source":
			mirror_source_id = ""
		_stop_active_motion()
		return true
	if key == "alive" or key == "asleep":
		if not value is bool:
			return false
		record.parameters[key] = value
		if key == "alive" and value:
			life_suspended_remaining = 0.0
		elif not value:
			sleep_remaining = 0.0
			voluntary_rest=false
			if key == "alive": paralysis_remaining = 0.0
		if not _can_act():
			_stop_active_motion()
		return true
	if key not in Parameters.PHYSICS_FIELDS:
		return false
	var checked: Dictionary = record.registry.normalize(record.category, key, value)
	if not checked["ok"]:
		return false
	var mass := float(checked["value"]) if key == "mass" else _mass
	var bounciness := float(checked["value"]) if key == "bounciness" else _bounciness
	return configure_dynamics(mass, bounciness)


func configure_dynamics(mass: float, bounciness: float) -> bool:
	if not record.registry.normalize(record.category, "mass", mass)["ok"]:
		return false
	if not super.configure_dynamics(mass, bounciness):
		return false
	record.parameters["mass"] = mass
	record.parameters["bounciness"] = bounciness
	return true

# Capacity is independent from current HP. Only the HUD flow may call this on the player.
func set_max_health(value: Variant) -> bool:
	var checked: Dictionary = record.registry.normalize(record.category, "max_health", value)
	if not checked["ok"]:
		return false
	var cap: int = checked["value"]
	record.parameters["max_health"] = cap
	if int(get_parameter("health")) > cap:
		record.set_parameter("health", cap)
	return true


func life_snapshot() -> Dictionary:
	var data := {"alive": get_parameter("alive"), "asleep": record.get_parameter("asleep")}
	for key in ["health", "max_health"]:
		var spec: Dictionary = record.registry.get_spec(record.category, key)
		if not spec.is_empty() and get_parameter(key) != spec["default"]:
			data[key] = get_parameter(key)
	return data


func _restore_health(state: Dictionary) -> bool:
	var spec: Dictionary = record.registry.get_spec(record.category, "health")
	var health: Variant = state.get("health", spec["default"])
	var cap: Variant = state.get("max_health", spec["default"])
	if not record.registry.normalize(record.category,"max_health",cap)["ok"]:
		return false
	if typeof(health) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(health)) \
			or float(health) < spec["min"] or float(health) > spec["max"] or float(health) != floorf(float(health)):
		return false
	# Legacy saves could store health above their implicit default capacity.
	if not state.has("max_health") and state.has("health"):
		cap = maxi(int(cap), int(health))
	if (int(health) == 0 and state.get("alive") == true) or float(health) > float(cap) or not set_max_health(cap):
		return false
	return record.set_parameter("health", health)


func restore_life(state: Variant) -> bool:
	if not state is Dictionary or state.size() != 2 + int(state.has("health")) + int(state.has("max_health")):
		return false
	var alive: Variant = state.get("alive")
	var asleep: Variant = state.get("asleep")
	if not alive is bool or not asleep is bool:
		return false
	if not can_edit_parameter("alive") and not has_temporary_life_only() and alive != get_parameter("alive"):
		return false
	if not can_edit_parameter("asleep") and asleep != get_parameter("asleep"):
		return false
	if not _restore_health(state):
		return false
	record.parameters["alive"] = alive
	record.parameters["asleep"] = asleep
	return true


func supports_consumable_life() -> bool:
	return record.category in ["prop", "fridge"] or has_temporary_life_only()


func has_temporary_life_only() -> bool:
	return entity_id.begins_with("ORI_CREATED_") or entity_id == COMPOSED_PET_ID or entity_id.begins_with(COMPOSED_PET_ID + "_")


func can_suspend_life() -> bool:
	return supports_consumable_life() and get_parameter("alive") \
		and (not has_temporary_life_only() or (not is_attached() and not has_passenger()))


func suspend_life(seconds: float) -> bool:
	if not can_suspend_life() or not is_finite(seconds) or seconds <= 0.0:
		return false
	life_suspended_remaining = seconds
	if has_temporary_life_only():
		record.parameters["alive"] = false
		if magic_stasis_scaled_clock:magic_stasis_remaining=0.0
		sleep_remaining = 0.0
		voluntary_rest=false
		_stop_active_motion()
		return true
	if not set_parameter("alive", false):
		life_suspended_remaining = 0.0
		return false
	return true


func tick_life_suspension(delta: float) -> void:
	if life_suspended_remaining <= 0.0 or delta <= 0.0:
		return
	if delta < life_suspended_remaining:
		life_suspended_remaining -= delta
	else:
		resume_suspended_life()


func resume_suspended_life() -> void:
	if life_suspended_remaining <= 0.0:
		return
	if has_temporary_life_only():
		record.parameters["alive"] = true
		life_suspended_remaining = 0.0
	else:
		set_parameter("alive", true)


func _can_act() -> bool:
	return not stowed and not vortex_captured and magic_stasis_remaining <= 0.0 and paralysis_remaining <= 0.0 and float(get_meta("window_stagger",0.0))<=0.0 and get_parameter("alive") and not get_parameter("asleep") and not is_alchemically_frozen()


func _allows_ride() -> bool:
	return not has_meta(&"strong_hug_held") and not stowed and paralysis_remaining <= 0.0 and magic_stasis_remaining <= 0.0 and super._allows_ride() and get_parameter("rideable") == true \
		and (not has_temporary_life_only() or get_parameter("alive"))


func has_potion_flight() -> bool:
	return consumable_flight_remaining > 0.0 or jet_remaining > 0.0


func local_time_scale() -> float:
	if tempo_remaining <= 0.0:
		return 1.0
	return LOCAL_FAST if tempo_fast else LOCAL_SLOW


func motion_time_scale() -> float:
	return world_motion_scale * local_time_scale()


func start_tempo(seconds: float) -> void:
	tempo_fast = randf() >= 0.5
	tempo_remaining = seconds


func tick_tempo(delta: float) -> void:
	tempo_remaining = maxf(0.0, tempo_remaining - delta)


func supports_illusion_interest() -> bool:
	return record.category in HeroProfile.ANIMALS or record.category in ["emot", "emot_giant"]


func supports_alchemy_disposition() -> bool:
	return get_parameter("alive") and (record.category in HeroProfile.ANIMALS \
		or record.category in ["emot", "emot_giant", "fridge", "prop"])


func supports_animated_item() -> bool:
	return record.category in ["prop", "fridge"] and supports_consumable_life() \
		and not is_attached() and not has_passenger() \
		and get_parameter("control_source") == "NONE" and life_suspended_remaining <= 0.0


func start_animated_item(mode: String, source: String, seconds: float) -> bool:
	if not supports_animated_item() or mode not in ["COMPANION", "UMBRELLA"]:
		return false
	var original_alive: bool = alchemy_disposition.get("original_alive", get_parameter("alive"))
	var original_health: int = alchemy_disposition.get("original_health", get_parameter("health"))
	if not original_alive and not set_parameter("alive", true):
		return false
	var cooldown: float = alchemy_disposition.get("cooldown", 0.0) if mode == "UMBRELLA" else 0.0
	alchemy_disposition = {
		"mode": mode, "source": source, "remaining": seconds, "cooldown": cooldown,
		"original_alive": original_alive, "original_health": original_health,
	}
	return true


func _finish_animated_item() -> void:
	if not alchemy_disposition.has("original_alive"):
		return
	set_parameter("alive", alchemy_disposition["original_alive"])
	record.set_parameter("health", alchemy_disposition["original_health"])


func start_alchemy_disposition(mode: String, source: String, seconds: float) -> void:
	var cooldown: float = alchemy_disposition.get("cooldown", 0.0) if mode == "RAGE" else 0.0
	if alchemy_disposition.has("original_alive"):
		# A mood can change while the effect that keeps the item alive runs on.
		alchemy_disposition["attitude"] = {"mode": mode, "remaining": seconds}
		alchemy_disposition["cooldown"] = cooldown
		return
	alchemy_disposition = {"mode": mode, "source": source, "remaining": seconds, "cooldown": cooldown}


func tick_body_potions(delta: float,skip_zero_writes:=false) -> void:
	# F6 runs all clocks, even off-screen. Avoid reassigning exact zero
	# timers or reading life state for inactive effects; newly added
	# effect branches still execute normally. Adventure keeps its path.
	if not skip_zero_writes or energy_remaining!=0.0:energy_remaining = maxf(0.0, energy_remaining - delta)
	if sink_remaining > 0.0 and delta > 0.0:
		if not get_parameter("alive") or delta >= sink_remaining:
			finish_sink()
		else:
			sink_remaining -= delta
	if ghost_phased and delta > 0.0:
		ghost_remaining = maxf(0.0, ghost_remaining - delta)
		if ghost_remaining <= 0.0:
			_finish_ghost()
	if not skip_zero_writes or root_remaining!=0.0:root_remaining = maxf(0.0, root_remaining - delta) if motion.grounded and not is_attached() else 0.0
	if not skip_zero_writes or magnet_remaining!=0.0:magnet_remaining = maxf(0.0, magnet_remaining - delta) if get_parameter("alive") else 0.0
	if not skip_zero_writes or angel_remaining!=0.0:angel_remaining = maxf(0.0, angel_remaining - delta) if get_parameter("alive") else 0.0
	if alchemy_regen_remaining > 0.0 and delta > 0.0:
		var previous := alchemy_regen_remaining
		alchemy_regen_remaining = maxf(0.0, previous - delta)
		var restored := ceili(previous) - ceili(alchemy_regen_remaining)
		if restored > 0 and get_parameter("alive"):
			heal_body(restored)
	var had_potion_flight := has_potion_flight()
	if not skip_zero_writes or consumable_flight_remaining!=0.0:consumable_flight_remaining = maxf(0.0, consumable_flight_remaining - delta)
	if not skip_zero_writes or jet_remaining!=0.0:jet_remaining = maxf(0.0, jet_remaining - delta)
	if not skip_zero_writes or glide_remaining!=0.0:glide_remaining = maxf(0.0, glide_remaining - delta)
	if not skip_zero_writes or stone_remaining!=0.0:stone_remaining = maxf(0.0, stone_remaining - delta)
	if not alchemy_disposition.is_empty():
		alchemy_disposition["remaining"] = maxf(0.0, alchemy_disposition["remaining"] - delta)
		alchemy_disposition["cooldown"] = maxf(0.0, alchemy_disposition["cooldown"] - delta)
		var attitude: Dictionary = alchemy_disposition.get("attitude", {})
		if not attitude.is_empty():
			attitude["remaining"] = maxf(0.0, attitude["remaining"] - delta)
			if attitude["remaining"] == 0.0:
				alchemy_disposition.erase("attitude")
		if alchemy_disposition["remaining"] == 0.0 or not get_parameter("alive"):
			var source: String = alchemy_disposition["source"]
			_finish_animated_item()
			alchemy_disposition.clear()
			if get_parameter("alive") and not attitude.is_empty() and attitude["remaining"] > 0.0:
				start_alchemy_disposition(attitude["mode"], source, attitude["remaining"])
	if titan_remaining > 0.0:
		titan_remaining = maxf(0.0, titan_remaining - delta)
		if titan_remaining == 0.0:
			_apply_body_size(_active_body_size(float(get_parameter("size"))))
	if not potion_size_mode.is_empty() and delta > 0.0:
		potion_size_remaining = maxf(0.0, potion_size_remaining - delta)
		if potion_size_remaining == 0.0:
			_finish_size_potion()
	if had_potion_flight and not has_potion_flight():
		thrust_requested = false


func heal_body(amount: int) -> void:
	var health: int = get_parameter("health")
	var maximum: int = int(get_parameter("max_health"))
	if health < maximum:
		record.set_parameter("health", mini(maximum, health + amount))


func clear_body_potions() -> void:
	energy_remaining = 0.0
	finish_sink()
	if ghost_phased:
		ghost_remaining = 0.0
		_finish_ghost()
	root_remaining = 0.0
	magnet_remaining = 0.0
	angel_remaining = 0.0
	alchemy_regen_remaining = 0.0
	if has_potion_flight():
		thrust_requested = false
	consumable_flight_remaining = 0.0
	jet_remaining = 0.0
	glide_remaining = 0.0
	stone_remaining = 0.0
	tempo_remaining = 0.0
	_finish_animated_item()
	alchemy_disposition.clear()
	if titan_remaining > 0.0:
		titan_remaining = 0.0
		_apply_body_size(_active_body_size(float(get_parameter("size"))))
	if not potion_size_mode.is_empty():
		potion_size_remaining = 0.0
		_finish_size_potion()


func _finish_size_potion() -> void:
	var baseline: float = _reaction_body_size(float(get_parameter("size")))
	# A small body's exit stays open until there is room for the larger footprint.
	if baseline > body_size and not _can_resize(baseline):
		return
	potion_size_mode = ""
	_apply_body_size(baseline)


func _active_body_size(base_size: float) -> float:
	var mode := "TITAN" if titan_remaining > 0.0 else potion_size_mode
	return maxf(_potion_body_size(mode,base_size),_reaction_body_size(base_size)) if turning_red_factor>1.0 else _potion_body_size(mode,base_size)


func _reaction_body_size(base_size:float)->float:
	return maxf(base_size,minf(base_size*turning_red_factor,REACTION_MAX_SIZE))


static func _potion_body_size(mode: String, baseline: float) -> float:
	match mode:
		"SHRINK": return minf(baseline * SHRINK_FACTOR, 0.5)
		"GROW": return maxf(baseline,minf(baseline * GROW_FACTOR, TITAN_MAX_SIZE))
		"TITAN": return maxf(baseline,minf(baseline * TITAN_SIZE_FACTOR, TITAN_MAX_SIZE))
	return baseline


func can_apply_size_potion(mode: String) -> bool:
	if is_attached() or has_passenger():
		return false
	var requested := _potion_body_size(mode, float(get_parameter("size")))
	if turning_red_factor>1.0:requested=maxf(requested,_reaction_body_size(float(get_parameter("size"))))
	return is_equal_approx(requested, body_size) or _can_resize(requested)


func apply_size_potion(mode: String, seconds: float) -> void:
	if mode == "TITAN":
		titan_remaining = maxf(titan_remaining, seconds)
		potion_size_mode = ""
		potion_size_remaining = 0.0
	else:
		titan_remaining = 0.0
		potion_size_remaining = maxf(potion_size_remaining, seconds) if potion_size_mode == mode else seconds
		potion_size_mode = mode
	_apply_body_size(_active_body_size(float(get_parameter("size"))))


func _attachment_form_is_stable() -> bool:
	return not ghost_phased and sink_remaining <= 0.0 and root_remaining <= 0.0 and titan_remaining <= 0.0 and potion_size_mode.is_empty() and turning_red_factor<=1.0


func _mass_multiplier() -> float:
	var alchemy_mass:=TITAN_MASS_FACTOR if titan_remaining>0.0 else (STONE_MASS_FACTOR if stone_remaining>0.0 else 1.0)
	var form_mass:=1.0
	if turning_red_factor>1.0 and record!=null:
		var base:=maxf(.1,float(get_parameter("size")))
		form_mass=_reaction_body_size(base)/base
	return maxf(alchemy_mass,form_mass)


var size_scales_damage := false


func _size_scaled_damage(amount: int) -> int:
	if not size_scales_damage or amount <= 0:
		return amount
	var factor := clampf(1.0 / sqrt(maxf(body_size,.1)), .30, 1.65)
	return maxi(1,roundi(amount*factor))


func damage_from_impact(amount: int) -> int:
	var scaled := _size_scaled_damage(amount)
	return maxi(1, roundi(scaled * 0.45)) if stone_remaining > 0.0 and scaled > 0 else scaled


func start_glide(seconds: float) -> void:
	if glide_remaining <= 0.0 and motion.grounded and not is_attached() and _current_water() == null:
		motion.add_impulse(GLIDE_LIFT * _load_factor())
	glide_remaining = maxf(glide_remaining, seconds)


func set_vortex_captured(captured: bool) -> void:
	vortex_captured = captured
	if captured and magic_stasis_scaled_clock:magic_stasis_remaining=0.0
	visible = not captured and get_parameter("alive")
	_stop_active_motion()
	velocity = Vector2.ZERO
	_impulse_velocity = Vector2.ZERO


func apply_impulse(planar: Vector2, vertical: float = 0.0) -> bool:
	return not vortex_captured and magic_stasis_remaining <= 0.0 and sink_remaining <= 0.0 and super.apply_impulse(planar, vertical)


func can_sink() -> bool:
	if sink_remaining > 0.0:
		return true
	return motion.grounded and not is_attached() and not has_passenger() and _current_water() == null \
		and motion.elevation - SINK_DEPTH >= RECOVERY_HEIGHT \
		and fits_walls_at(position, motion.elevation - SINK_DEPTH, foot_radius()) \
		and motion._has_support(position, motion.elevation, surfaces, true)


func start_sink(seconds: float) -> void:
	if magic_stasis_scaled_clock:magic_stasis_remaining=0.0
	if sink_remaining <= 0.0:
		motion.elevation -= SINK_DEPTH
		motion.grounded = false
		motion.vertical_speed = 0.0
		_stop_active_motion()
		velocity = Vector2.ZERO
		_impulse_velocity = Vector2.ZERO
	sink_remaining = maxf(sink_remaining, seconds)
	_sync_potion_projection()
	_sync_projection()


func finish_sink() -> void:
	if sink_remaining <= 0.0:
		return
	sink_remaining = 0.0
	motion.elevation += SINK_DEPTH
	motion.grounded = motion._has_support(position, motion.elevation, surfaces, false)
	motion.vertical_speed = 0.0
	velocity = Vector2.ZERO
	_impulse_velocity = Vector2.ZERO
	_sync_potion_projection()
	_sync_projection()


func start_ghost(seconds: float) -> void:
	if magic_stasis_scaled_clock:magic_stasis_remaining=0.0
	if not ghost_phased and motion.grounded and _current_water() == null and root_remaining <= 0.0:
		motion.add_impulse(GLIDE_LIFT * _load_factor())
	ghost_phased = true
	ghost_remaining = maxf(ghost_remaining, seconds)
	_sync_potion_projection()


func _finish_ghost() -> void:
	if not _ghost_position_clear(position, motion.elevation):
		# Keep the body traversable while it is overlapping an obstacle.
		# Solid walls and floor contacts still apply during recovery.
		return
	ghost_phased = false
	_sync_potion_projection()


func _ghost_anchor_clear(point: Vector2, height: float) -> bool:
	return fits_walls_at(point, height, foot_radius())


func _ignores_wall_in_motion(wall: Dictionary) -> bool:
	return ghost_phased and wall.get("ghost_permeable", false)


func _ghost_position_clear(point: Vector2, feet: float) -> bool:
	if not fits_walls_at(point, feet, foot_radius()):
		return false
	for identity in world_registry.list_ids():
		var other = world_registry.get_entity(identity)
		if other == self or other.is_attached() or other.ghost_phased:
			continue
		var blocks_us: bool = other.body_obstacle_enabled and other in [step_obstacle, secondary_step_obstacle]
		var we_block: bool = body_obstacle_enabled and self in [other.step_obstacle, other.secondary_step_obstacle]
		if not blocks_us and not we_block:
			continue
		var bottom: float = other.motion.elevation
		var clearance: float = foot_radius() + other.foot_radius()
		if feet < bottom + other.body_height() and feet + body_height() > bottom \
				and point.distance_squared_to(other.position) < clearance * clearance:
			return false
	return true


func set_body_obstacle(enabled: bool) -> void:
	body_obstacle_enabled = enabled
	_sync_body_obstacle_layer()


func _sync_body_obstacle_layer() -> void:
	collision_layer = (collision_layer & ~BODY_OBSTACLE_LAYER) \
		| (BODY_OBSTACLE_LAYER if body_obstacle_enabled and not ghost_phased and sink_remaining <= 0.0 else 0)


func _sync_potion_projection() -> void:
	_sync_body_obstacle_layer()
	if is_instance_valid(_marker):
		_marker.modulate.a = 0.46 if ghost_phased or sink_remaining > 0.0 else 1.0
		queue_redraw()


func _air_gravity(gravity: float) -> float:
	# Sloth/umbrella property is a passive descent; it does not boost a
	# jump, flight thrust, water, or alter any stored GRAVITY parameter.
	if uses_module("SLOW_FALL") and motion.vertical_speed<0.0 and not (thrust_requested and can_fly()):
		return gravity*.20-motion.vertical_speed*2.7
	if (glide_remaining > 0.0 or ghost_remaining > 0.0) and not (thrust_requested and can_fly()):
		return gravity * GLIDE_GRAVITY - motion.vertical_speed * GLIDE_DRAG
	return gravity


func _thrust_acceleration() -> float:
	return JET_THRUST if jet_remaining > 0.0 else super._thrust_acceleration()


func can_fly() -> bool:
	if has_potion_flight() or temporary_ability == "FLY" or super.can_fly():
		return true
	if motion.fast_stationary:return record.has_enabled_ability_instance("FLY")
	for entry in record.get_component("ABILITY_SET").get("instances", {}).values():
		if entry["enabled"] and entry["ability_id"] == "FLY":
			return true
	return false


func can_swim() -> bool:
	if super.can_swim() or (motion.fast_stationary and temporary_ability=="SWIM"):
		return true
	if motion.fast_stationary:return record.has_enabled_ability_instance("SWIM")
	for entry in record.get_component("ABILITY_SET").get("instances", {}).values():
		if entry["enabled"] and entry["ability_id"] == "SWIM":
			return true
	return false


func _allows_pickup() -> bool:
	return not stowed and magic_stasis_remaining <= 0.0 and can_edit_parameter("pickable") and get_parameter("pickable") == true


func _try_release()->bool:
	if super._try_release():return true
	if not motion.fast_stationary or not is_riding():return false
	var mount:=_carrier
	var water:=_current_water()
	if water==null or not water.deep_basin:return false
	var independent:=can_swim() and _can_act()
	# A stranded passenger at an actual bed may step off the disabled
	# mount and use their ordinary tools there. This is not a free swim.
	var stranded:=not mount.can_swim() and mount.motion.grounded and is_equal_approx(mount.motion.elevation,water.bottom)
	if not independent and not stranded:return false
	var feet:=motion.elevation
	var level:=water.bottom if stranded and not independent else feet
	var distance:=maxf(DISMOUNT_DISTANCE,foot_radius()+mount.foot_radius()+3.)
	for axis:Vector2 in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
		var point:=position+axis*distance
		if not water.bounds.grow(-foot_radius()).has_point(point) or water.submerged_fraction(point,level,body_height())<=0.:continue
		if not fits_motion_walls_at(point,level) or not _clear_step(point,minf(feet,level),mount) or not _release_is_clear(point,level,feet):continue
		if stranded and not independent and not motion._has_support(point,level,surfaces,false):continue
		var falling_speed:=mount.motion.vertical_speed
		_detach_from_carrier()
		position=point
		motion.elevation=level
		motion.grounded=stranded and not independent
		motion.vertical_speed=0. if motion.grounded else falling_speed
		direction=Vector2.ZERO
		swim_intent=0.
		velocity=Vector2.ZERO
		_impulse_velocity=Vector2.ZERO
		_sync_projection()
		return true
	return false

func _release_is_clear(point: Vector2, floor: float, feet: float) -> bool:
	for identity in world_registry.list_ids():
		var other := world_registry.get_entity(identity) as AlphaSkeletonElevationBody2D
		if other == null or other == self or other == _carrier or (other.has_method("is_stowed") and other.call("is_stowed")):
			continue
		if floor >= other.motion.elevation + other.body_height() or other.motion.elevation >= feet + body_height():
			continue
		if point.distance_to(other.position) < foot_radius() + other.foot_radius():
			return false
	return true


func attachment_snapshot() -> Dictionary:
	return {
		"rideable": get_parameter("rideable"),
		"pickable": get_parameter("pickable"),
		"carrier_id": _carrier.entity_id if is_attached() else "",
		"carried": is_carried(),
	}


func _stop_active_motion() -> void:
	if attack_drive_provider.is_valid() and has_meta(&"meadow_attack_cycle"):attack_drive_provider.call(self,null,0.)
	if has_meta(&"meadow_shore_exact_goal"):remove_meta(&"meadow_shore_exact_goal")
	if volumetric_release_provider.is_valid() and (has_meta(&"meadow_volume_drive") or has_meta(&"meadow_shore_drive")):volumetric_release_provider.call(self)
	direction = Vector2.ZERO
	thrust_requested = false
	swim_intent = 0.0


func jump() -> void:
	if not _can_act() or root_remaining > 0.0 or has_meta(&"strong_hug_held"):
		return
	super.jump()


func can_fall_asleep() -> bool:
	# F6 physical hidden Emots do not stop being capable of sleep when
	# the observer leaves. Other scene providers keep the old visible gate.
	return get_parameter("alive") and (visible or (record.category=="emot" and has_meta(&"antimemetic_physical"))) and not stowed and not vortex_captured \
		and not is_attached() and not has_passenger() \
		and (motion.grounded or (can_swim() and _current_water() != null))


func try_fall_asleep(seconds: float, voluntary:=false) -> bool:
	if not is_finite(seconds) or seconds <= 0.0 or not can_fall_asleep():
		return false
	# A chosen nap must never turn an externally imposed sleep effect into
	# something the player can dismiss. Another forced sleep takes priority.
	if voluntary and sleep_remaining>0.0 and not voluntary_rest:return false
	voluntary_rest=voluntary
	sleep_remaining = maxf(sleep_remaining, minf(seconds, MAX_SLEEP_SECONDS))
	_stop_active_motion()
	return true


func wake_voluntary_rest()->bool:
	if sleep_remaining<=0.0 or not voluntary_rest:return false
	sleep_remaining=0.0
	voluntary_rest=false
	return true


func _can_use_rider_drive() -> bool:
	# F6: a living ridden body obeys the actual rider, irrespective of form.
	# Adventure keeps its established flight-only base behavior.
	return motion.fast_stationary or can_fly()


func _physics_process(delta: float) -> void:
	if world_motion_scale <= 0.0: return
	if magic_stasis_remaining > 0.0:
		if magic_stasis_scaled_clock and (not get_parameter("alive") or stowed or ghost_phased or vortex_captured or sink_remaining>0.0):
			magic_stasis_remaining=0.0
		else:
			var elapsed:=delta*motion_time_scale() if magic_stasis_scaled_clock else delta
			magic_stasis_remaining=maxf(0.0,magic_stasis_remaining-elapsed)
		return
	if vortex_captured or stowed:
		return
	if sink_remaining > 0.0:
		_stop_active_motion()
		velocity = Vector2.ZERO
		_impulse_velocity = Vector2.ZERO
		return
	delta *= motion_time_scale()
	if delta <= 0.0: return
	var substeps := maxi(1, ceili(delta * 60.0)) if world_motion_scale > 2.0 else 1
	# Proven rest is not a sleeping region. The actual support is checked
	# every tick; body contacts, all gameplay effect clocks, and real new
	# forces still run. With no XY or vertical motion the full integrator
	# would only reassign zero velocity and recheck the same live floor.
	var resting:=_can_coalesce_resting_consumable() if motion.fast_stationary else false
	if resting and not has_meta(&"temporal_discrete"):
		# A provider's existence is not a force. At known stationary XY/Z,
		# a fresh zero sample is stable for this body's native integration
		# (other bodies and the world clock do not advance inside its step).
		# A new nonzero gust preserves the full high-pace substeps below.
		if environmental_wind_provider.is_valid():
			if environmental_wind_scope_index is Dictionary and not environmental_wind_scope_index.has(location_id):
				environmental_wind=Vector3.ZERO
			else:
				environmental_wind=environmental_wind_provider.call()
			resting=environmental_wind==Vector3.ZERO
		if resting:
			_step_proven_resting_consumable(delta)
			return
	if substeps>1 and resting:substeps=1
	var landing := Vector3.INF
	var landing_region:=location_id
	var tracks_seam:=volumetric_crossing_provider.is_valid()
	for index in substeps:
		_step_world_motion(delta / float(substeps))
		if tracks_seam and location_id!=landing_region:
			landing=Vector3.INF
			landing_region=location_id
		if motion.landing_contact.is_finite(): landing = motion.landing_contact
	if landing.is_finite(): motion.landing_contact = landing


func _step_proven_resting_consumable(delta:float)->void:
	# Same observable clocks as _step_world_motion, without a move_and_collide
	# or a repeated gravity integration at exactly zero on a valid support.
	paralysis_remaining=0.
	sleep_remaining=maxf(0.,sleep_remaining-delta)
	if sleep_remaining<=0.:voluntary_rest=false
	_sync_ability_glow()
	_stop_active_motion()
	velocity=Vector2.ZERO
	motion.landing_contact=Vector3.INF
	if motion._safe_position!=position or motion._safe_elevation!=motion.elevation:
		motion._update_anchor(position,surfaces)
		_sync_projection()
	elif _marker.position.y != -motion.elevation:
		_sync_projection()

func _can_coalesce_resting_consumable()->bool:
	return motion.fast_stationary and record.category in ["food","drink"] and not get_parameter("alive") \
		and motion.grounded and motion.vertical_speed==0.0 and direction==Vector2.ZERO and _impulse_velocity==Vector2.ZERO \
		and not is_attached() and not has_passenger() and not is_squeezed() and loaf_rebound_remaining<=0.0 \
		and not thrust_requested and environmental_wind==Vector3.ZERO and gravity_scale*world_gravity_multiplier>=0.0 \
		and _current_water()==null and motion._stationary_supported(position,surfaces)


func apply_paralysis() -> bool:
	if not get_parameter("alive") or stowed or ghost_phased or vortex_captured or paralysis_remaining > 0.0:
		return false
	paralysis_remaining = PARALYSIS_SECONDS
	_stop_active_motion()
	velocity = Vector2.ZERO
	return true


func _step_world_motion(delta: float) -> void:
	tick_loaf_rebound(delta)
	paralysis_remaining = maxf(0.0, paralysis_remaining - delta) if get_parameter("alive") else 0.0
	sleep_remaining = maxf(0.0, sleep_remaining - delta)
	if sleep_remaining<=0.0:voluntary_rest=false
	_sync_ability_glow()
	# F6 temporal projection discretely commits the same body's support
	# positions. Ordinary movement must not interpolate those jumps.
	if has_meta(&"temporal_discrete"):
		_stop_active_motion()
		velocity=Vector2.ZERO
		_impulse_velocity=Vector2.ZERO
		return
	if not _can_act() or root_remaining > 0.0 or (voluntary_motion_block_provider.is_valid() and voluntary_motion_block_provider.call(self)):
		_stop_active_motion()
	elif has_meta(&"strong_hug_calm") and get_parameter("ai_enabled") and get_parameter("control_source")=="NONE":
		# A surrendered autonomous body rests its own drive, not gravity,
		# HP or its stored relationship card.
		_stop_active_motion()
	elif has_meta(&"meadow_lake_birth_drive") and not accepts_player_input() and not is_attached():
		# The lake's birth reflex uses ordinary collision/wading movement,
		# without editing saved AI, control or behavior fields.
		direction=get_meta(&"meadow_lake_birth_drive")
		thrust_requested=false
		swim_intent=0.0
	elif _can_use_rider_drive() and is_instance_valid(_rider) and not _rider.is_carried() and _rider.has_method("accepts_player_input") and _rider.accepts_player_input():
		if motion.fast_stationary and volumetric_release_provider.is_valid() and (has_meta(&"meadow_volume_drive") or has_meta(&"meadow_shore_drive")):volumetric_release_provider.call(self)
		direction = _rider.direction
		thrust_requested = can_fly() and _rider.swim_intent > 0.0
		if motion.fast_stationary:swim_intent=_rider.swim_intent if can_swim() else 0.0
	elif not companion_owner.is_empty() and get_parameter("ai_enabled") and get_parameter("control_source") == "NONE":
		var owner_body := world_registry.get_entity(companion_owner) as AlphaSkeletonElevationBody2D
		direction = Vector2.ZERO
		thrust_requested = false
		swim_intent = 0.0
		if motion.grounded and not is_attached() and _can_sense_social_target(owner_body):
			var follow_goal := owner_body.position
			var separation := foot_radius() + owner_body.foot_radius() + 14.0
			if not companion_follow_offset.is_zero_approx():
				var tentative := follow_goal + companion_follow_offset
				if motion._has_support(tentative,motion.elevation,surfaces,true) and fits_walls_at(tentative,motion.elevation,foot_radius()) and _is_dry(tentative,motion.elevation):
					follow_goal = tentative
					separation = 10.0
			direction = _approach_on_support(follow_goal,separation)
	elif get_parameter("ai_enabled"):
		var volume:Variant=null
		if volumetric_drive_provider.is_valid() and (has_meta(&"meadow_volume_drive") or has_meta(&"meadow_shore_drive") or can_fly() or can_swim()):
			volume=volumetric_drive_provider.call(self,delta)
		if volume is Vector2:
			direction=volume
		elif can_fly() and autonomous_flight_target.is_finite() and not magic_illusion_target.is_finite():
			var offset := Vector2(autonomous_flight_target.x, autonomous_flight_target.y) - position
			direction = (offset / 45.0).limit_length(0.35)
			thrust_requested = motion.elevation + motion.vertical_speed * 0.18 < autonomous_flight_target.z
			_autonomous_flight_engaged = true
		else:
			if _autonomous_flight_engaged:
				thrust_requested = false
				_autonomous_flight_engaged = false
			direction = _wander_on_support(delta)
	elif not mirror_source_id.is_empty():
		_drive_from_mirror()
	elif not accepts_player_input():
		_stop_active_motion()
	if volumetric_crossing_provider.is_valid() and can_swim() and not is_attached() and _current_water()!=null:
		var before:=Vector3(position.x,position.y,motion.elevation)
		var previous_recoveries:=recoveries
		super._physics_process(delta)
		if previous_recoveries==recoveries and before!=Vector3(position.x,position.y,motion.elevation):
			volumetric_crossing_provider.call(self,before)
	else:super._physics_process(delta)


func _move_with_contacts(drive: Vector2, delta: float, acceleration: float) -> void:
	if root_remaining > 0.0:
		_impulse_velocity = Vector2.ZERO
		drive = Vector2.ZERO
	super._move_with_contacts(drive, delta, acceleration)


func _wander_on_support(delta: float) -> Vector2:
	if not motion.grounded or is_attached():
		return Vector2.ZERO
	if magic_illusion_target.is_finite():
		return _approach_on_support(magic_illusion_target, foot_radius() + 14.0)
	var angel := sensed_angel()
	if angel != null:
		return _approach_on_support(angel.position, foot_radius() + angel.foot_radius() + 12.0)
	if _uses_alchemy_social_motion():
		var target := _alchemy_social_target()
		if target != null:
			return _alchemy_social_direction(target)
	if record.category == "mouse":
		var nearest := 180.0
		var flee := Vector2.ZERO
		for id in world_registry.list_ids():
			var cat = world_registry.get_entity(id)
			if cat == self or cat.stowed or cat.record.category != "cat" or cat.location_id != location_id:
				continue
			var gap: float = cat.position.distance_to(position)
			if gap < nearest:
				nearest = gap
				flee = (position - cat.position).normalized()
		if not flee.is_zero_approx():
			for angle in [0.0, 0.8, -0.8, 1.6, -1.6]:
				var heading: Vector2 = flee.rotated(angle)
				var ahead := position + heading * 22.0
				if can_walk_probe(ahead):
					return heading
			return Vector2.ZERO
	var social := _social_directive() if get_parameter("behavior_mode") in ["WANDER","AUTO"] else {}
	if not social.is_empty():
		if social.mode == "GUARD":
			return _approach_on_support(social.point, 8.0, true)
		if social.mode == "FLEE" and navigation == null:
			return _steer_on_support(delta, social)
		return brain.direction_for(self,world_registry,delta,social)
	if autonomous_destination.is_finite():
		var offset := autonomous_destination - position
		var step_length := WALK_SPEED * delta * movement_multiplier()
		# F6 lake choreography supplies transient per-instance gait only.
		var pace:=clampf(float(get_meta(&"meadow_lake_clone_pace",1.0)),.3,1.0)
		return offset.limit_length(step_length * pace) / step_length if step_length > 0.0 else Vector2.ZERO
	if profile_interest.is_finite():
		return _approach_on_support(profile_interest, profile_interest_gap)
	if music_interest.is_finite():
		var offset := music_interest - position
		if offset.length() <= 36.0:
			return Vector2.ZERO
		var approach := offset.normalized()
		var ahead := position + approach * 22.0
		if can_walk_probe(ahead):
			return approach
	if record.category == "soot_sprite" and get_parameter("behavior_mode") == "WANDER" and get_parameter("luna_relation") == "NEUTRAL":
		if soot_avoidance_source.is_finite():
			var away := (position - soot_avoidance_source).normalized()
			if away.is_zero_approx():
				away = Vector2.RIGHT
			for angle: float in [0.0, 0.65, -0.65, 1.3, -1.3]:
				var escape := away.rotated(angle)
				var ahead := position + escape * 22.0
				if can_walk_probe(ahead):
					return escape
			return Vector2.ZERO
		if soot_destination.is_finite():
			var heading := _approach_on_support(soot_destination, 3.0, true)
			var step_length := WALK_SPEED * delta * movement_multiplier()
			return heading * minf(1.0, position.distance_to(soot_destination) / maxf(step_length, 0.001))
	if ambient_destination.is_finite() and get_parameter("behavior_mode") == "WANDER" and get_parameter("luna_relation") == "NEUTRAL":
		var offset := ambient_destination - position
		var step_length := WALK_SPEED * delta * movement_multiplier()
		return offset.limit_length(step_length) / step_length if step_length > 0.0 else Vector2.ZERO
	return _steer_on_support(delta)


func _steer_on_support(delta: float, social: Dictionary = {}) -> Vector2:
	var heading := brain.direction_for(self, world_registry, delta, social)
	if brain.last_spatial_route:return heading
	if navigation == null and brain.last_resolved_mode == "FLEE" and not heading.is_zero_approx():
		# Rooms without a navigation grid still have walls and edges. Try
		# diagonals and then tangents instead of rechecking the blocked vector.
		for angle: float in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
			var escape := heading.rotated(angle)
			if _can_steer_on_support(escape):
				return escape
		return Vector2.ZERO
	for attempt in range(4):
		if heading.is_zero_approx():
			return Vector2.ZERO
		if _can_steer_on_support(heading):
			return heading
		brain.avoid_obstacle()
		heading = brain.direction_for(self, world_registry, 0.0, social)
	return Vector2.ZERO


func _can_steer_on_support(heading: Vector2) -> bool:
	var ahead := position + heading * 22.0
	return can_walk_probe(ahead)


func _approach_on_support(point: Vector2, gap: float, short_probe: bool = false) -> Vector2:
	var offset := point - position
	if offset.length() <= gap:
		return Vector2.ZERO
	var approach := offset.normalized()
	var probe := minf(22.0, offset.length()) if short_probe else 22.0
	for angle in [0.0, 0.65, -0.65]:
		var heading := approach.rotated(angle)
		var ahead := position + heading * probe
		if can_walk_probe(ahead):
			return heading
	return Vector2.ZERO


func can_attack_target(target:Node)->bool:
	return attack_drive_provider.is_valid() and is_instance_valid(target) and target!=self and target.has_method("can_directly_harm") and target.get_parameter("alive") and not target.stowed and not target.is_attached() and not target.ghost_phased and can_directly_harm(target.entity_id)

func attack_drive(target:Node,dt:float)->Variant:
	if attack_drive_provider.is_valid():return attack_drive_provider.call(self,target,dt)
	return Vector2.ZERO

func directed_spatial_drive(mode:String,target:Node,dt:float)->Variant:
	if directed_navigation_provider.is_valid():return directed_navigation_provider.call(self,mode,target,dt)
	return null

func _can_sense_directed_target(target:AlphaSkeletonElevationBody2D)->bool:
	if _can_sense_social_target(target):return true
	# Only directed social relations broaden height sensing on actual stair regions.
	return directed_height_region.is_valid() and directed_height_region.call(self) and target!=null and target!=self and not target.is_attached() and target.is_visible_in_tree() and target.has_method("get_parameter") and target.call("get_parameter","alive") and target.get("location_id")==location_id


func _can_sense_social_target(target: AlphaSkeletonElevationBody2D) -> bool:
	return target != null and target != self and target.is_visible_in_tree() and not target.is_attached() \
		and target.has_method("get_parameter") and target.call("get_parameter", "alive") \
		and target.get("location_id") == location_id \
		and absf(target.motion.elevation - motion.elevation) <= 16.0


func is_pursuing(identity: String) -> bool:
	if has_meta(&"strong_hug_held") or has_meta(&"strong_hug_calm"):return false
	if not _last_ecological_target.is_empty():_ecological_social_directive()
	return _can_act() and get_parameter("ai_enabled") and get_parameter("control_source") == "NONE" \
		and not alchemy_pauses_pursuit() and not _uses_alchemy_social_motion() \
		and not autonomous_destination.is_finite() and not magic_illusion_target.is_finite() \
		and brain.last_resolved_mode in ["CHASE","ATTACK"] and brain.last_target_id == identity


func sensed_angel() -> AlphaSkeletonElevationBody2D:
	if not is_instance_valid(angel_source) or angel_source.get("angel_remaining") <= 0.0 \
			or not _can_sense_social_target(angel_source) or is_attached() or has_passenger() \
			or not get_parameter("ai_enabled") or get_parameter("control_source") != "NONE":
		return null
	return angel_source


func alchemy_social_mode() -> String:
	var attitude: Dictionary = alchemy_disposition.get("attitude", {})
	return attitude.get("mode", alchemy_disposition.get("mode", ""))


func _uses_alchemy_social_motion() -> bool:
	if garden_calm and alchemy_social_mode() in ["RAGE", "UMBRELLA"]:
		return false
	return not alchemy_disposition.is_empty() and not is_attached() and not has_passenger() \
		and get_parameter("control_source") == "NONE"


func _alchemy_social_target() -> AlphaSkeletonElevationBody2D:
	var mode := alchemy_social_mode()
	var source := world_registry.get_entity(alchemy_disposition["source"]) as AlphaSkeletonElevationBody2D
	if mode in ["CHARM", "UMBRELLA"] and _can_sense_social_target(source):
		if mode == "UMBRELLA":
			var target := _nearest_social_target(true, source)
			if target != null:
				return target
			return source
		return source if position.distance_to(source.position) <= ALCHEMY_DISPOSITION_RANGE else null
	if mode == "COMPANION" and _can_sense_social_target(source):
		var threat := _nearest_social_target(false, source, true)
		if threat != null:
			return threat
		return source
	if mode == "RAGE":
		return _nearest_social_target(false, null)
	return null


func _nearest_social_target(exclude_luna: bool, source: AlphaSkeletonElevationBody2D,
		protect_source: bool = false) -> AlphaSkeletonElevationBody2D:
	var mode := alchemy_social_mode()
	if mode == "RAGE" and is_alchemically_wet():
		return null
	var nearest: AlphaSkeletonElevationBody2D
	var nearest_distance := INF
	for entry: Dictionary in world_registry.candidates_2d(entity_id, global_position, "ANY", ALCHEMY_DISPOSITION_RANGE, location_id):
		if entry["group"] == "LUNA" and (exclude_luna or luna_obscured):
			continue
		var target := world_registry.get_entity(entry["id"]) as AlphaSkeletonElevationBody2D
		if not _can_sense_social_target(target) or (mode == "RAGE" and not can_directly_harm(target.entity_id)):
			continue
		if protect_source and (target == source or not target.has_method("is_pursuing") \
				or not target.is_pursuing(source.entity_id) \
				or source.position.distance_to(target.position) > ALCHEMY_PROTECTION_RANGE):
			continue
		var distance := position.distance_squared_to(target.position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = target
	return nearest


func _alchemy_social_direction(target: AlphaSkeletonElevationBody2D) -> Vector2:
	if stowed:
		return Vector2.ZERO
	var gap := foot_radius() + target.foot_radius()
	var mode := alchemy_social_mode()
	if not can_directly_harm(target.entity_id):
		return _approach_on_support(target.position, gap + 12.0)
	if mode in ["CHARM", "UMBRELLA"] and target.entity_id == alchemy_disposition["source"]:
		return _approach_on_support(target.position, gap + 12.0)
	if position.distance_to(target.position) > gap + 7.0:
		return _approach_on_support(target.position, gap + 7.0)
	if alchemy_disposition["cooldown"] > 0.0 or not target.motion.grounded or target.has_passenger():
		return Vector2.ZERO
	var heading := position.direction_to(target.position)
	if mode == "COMPANION" and target.entity_id != alchemy_disposition["source"]:
		var source := world_registry.get_entity(alchemy_disposition["source"]) as AlphaSkeletonElevationBody2D
		if source != null:
			heading = (target.position - source.position).normalized()
	var landing := target.position + heading * 22.0
	var force := 45.0 * minf(target._effective_mass(), 1.0)
	if not heading.is_zero_approx() and target.can_walk_probe(landing) \
			and target.apply_impulse(heading * force):
		alchemy_disposition["cooldown"] = ALCHEMY_SHOVE_INTERVAL
	return Vector2.ZERO


func _update_wall_mask(feet: float) -> void:
	super._update_wall_mask(feet)
	if ghost_phased:
		return
	for obstacle in [step_obstacle, secondary_step_obstacle]:
		if not is_instance_valid(obstacle) or obstacle.is_attached() or _carrier == obstacle or obstacle.get("ghost_phased") == true:
			continue
		var bottom: float = obstacle.motion.elevation
		if feet < bottom + obstacle.body_height() and feet + body_height() > bottom:
			collision_mask |= BODY_OBSTACLE_LAYER


var mirror_source_id := ""
var _mirror_was_grounded := false


func can_mirror(candidate: Node) -> bool:
	if not is_instance_valid(candidate) or candidate == self or world_registry == null or not candidate.has_method("can_mirror") \
			or candidate.get_world_location_id() != get_world_location_id() or candidate.stowed:
		return false
	var seen := {entity_id:true}
	var cursor := candidate
	while is_instance_valid(cursor):
		if not cursor.has_method("can_mirror"):
			return false
		if seen.has(cursor.entity_id):
			return false
		seen[cursor.entity_id] = true
		if cursor.mirror_source_id.is_empty():
			return true
		cursor = world_registry.get_entity(cursor.mirror_source_id) as Node
	return true


func set_mirror_source(candidate: Node) -> bool:
	if get_parameter("ai_enabled") or not can_mirror(candidate):
		return false
	if not set_parameter("control_source","NONE"):
		return false
	mirror_source_id = candidate.entity_id
	_mirror_was_grounded = candidate.motion.grounded
	return true


func active_mirror_source() -> Node:
	if mirror_source_id.is_empty() or world_registry == null or get_parameter("ai_enabled"):
		return null
	var other := world_registry.get_entity(mirror_source_id) as Node
	if not can_mirror(other) or not other._can_act() or not other.visible or other.is_carried():
		return null
	return other


func _drive_from_mirror() -> void:
	var source := active_mirror_source()
	if source == null:
		_mirror_was_grounded = false
		_stop_active_motion()
		return
	direction = source.direction.limit_length()
	swim_intent = source.swim_intent if can_swim() else 0.0
	thrust_requested = can_fly() and source.thrust_requested
	if _mirror_was_grounded and not source.motion.grounded and source.motion.vertical_speed > 0.0 \
			and motion.grounded:
		jump()
	_mirror_was_grounded = source.motion.grounded


func accepts_player_input() -> bool:
	return _can_act() and not get_parameter("ai_enabled") and get_parameter("control_source") == "PLAYER"


func control_snapshot() -> Dictionary:
	var data := {"ai_enabled": get_parameter("ai_enabled"), "control_source": get_parameter("control_source")}
	if not mirror_source_id.is_empty():
		data["mirror_source"] = mirror_source_id
	return data


func restore_control(state: Variant) -> bool:
	if not state is Dictionary or state.size() != 2 + int(state.has("mirror_source")):
		return false
	var autonomy: Variant = state.get("ai_enabled")
	var source: Variant = state.get("control_source")
	if not autonomy is bool or not source is String or source not in ["NONE", "PLAYER"]:
		return false
	var mirror: Variant = state.get("mirror_source","")
	if not mirror is String or (state.has("mirror_source") and (source != "NONE" \
			or not mirror.is_valid_identifier() or mirror == entity_id or mirror.length() > 96)):
		return false
	record.parameters["ai_enabled"] = autonomy
	record.parameters["control_source"] = source
	mirror_source_id = mirror
	_mirror_was_grounded = false
	return true


func can_set_size(value: Variant) -> bool:
	var checked: Dictionary = record.registry.normalize(record.category, "size", value)
	return checked["ok"] and is_finite(_manual_resize_height(_active_body_size(float(checked["value"]))))


func _try_resize(value:float,allow_compression:=true)->bool:
	var head:=_manual_resize_height(value) if allow_compression else (BODY_HEIGHT*value if _can_resize(value) else NAN)
	if not is_finite(head):return false
	squeeze_height=head if head<BODY_HEIGHT*value-.01 else INF
	_apply_body_size(value)
	return apply_placement_headroom(head)


# Only an explicit SIZE edit can choose this distorted form. Automatic
# growth, temporary transformations and normal placement use _can_resize.
# One geometric envelope for intentional physical placement. Callers
# separately validate support, reach, nearby bodies and the transaction.
# Walking and automatic growth continue to use ordinary full-height fits.
func placement_headroom(point:Vector2,feet:float,size:float,allow_compression:=false)->float:
	if not point.is_finite() or not is_finite(feet) or not is_finite(size) or size<=0.:return NAN
	var full:=BODY_HEIGHT*size
	var radius:=FOOT_RADIUS*size
	if clears_walls(point,feet,radius,walls,full):return full
	if not allow_compression or size<MIN_SQUEEZE_SIZE or ghost_phased or not get_parameter("alive") or not (record.has_role("CREATURE") or record.category=="player") or is_attached() or has_passenger():return NAN
	var gap:=ceiling_clearance(point,feet,radius,true)
	if not is_finite(gap) or gap>=full-.01 or gap<full*MIN_SQUEEZE_RATIO:return NAN
	return gap if clears_walls(point,feet,radius,walls,gap) else NAN


func apply_placement_headroom(head:float)->bool:
	if not is_finite(head) or head<=0. or head>BODY_HEIGHT*body_size+.01:return false
	squeeze_height=head if head<BODY_HEIGHT*body_size-.01 else INF
	tick_loaf_rebound(0.)
	if squeeze_jammed():
		_stop_active_motion()
		_impulse_velocity=Vector2.ZERO
		velocity=Vector2.ZERO
	return true


func _manual_resize_height(value:float)->float:
	var head:=placement_headroom(position,motion.elevation,value,motion.grounded and not stowed)
	return head if is_finite(head) and _can_resize(value,head) else NAN


func _can_resize(value: float,head_height:=-1.0) -> bool:
	if head_height<0.:head_height=BODY_HEIGHT*value
	if is_attached() or has_passenger():
		return false
	var radius := FOOT_RADIUS * value
	if not clears_walls(position,motion.elevation,radius,walls,head_height):
		return false
	var state := motion.snapshot()
	var anchor: Array = state["anchor"]
	var anchor_point := Vector2(float(anchor[0]), float(anchor[1]))
	if not clears_walls(anchor_point,float(anchor[2]),radius,walls,head_height):
		return false
	var candidate := ElevationMotion.new()
	candidate.safe_margin = support_margin_for_size(value)
	if not candidate.load_snapshot(state, position, surfaces, RECOVERY_HEIGHT):
		return false
	if value > body_size and not stowed:
		for identity in world_registry.list_ids():
			var other = world_registry.get_entity(identity)
			if other == self or other.get("stowed") == true:
				continue
			if motion.elevation >= other.motion.elevation + other.body_height() or other.motion.elevation >= motion.elevation + head_height:
				continue
			if position.distance_to(other.position) < radius + other.foot_radius():
				return false
	return true


func movement_snapshot() -> Dictionary:
	return {"size": get_parameter("size"), "speed": get_parameter("speed")}


func valid_precise_size(value: Variant) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
		return false
	var spec: Dictionary = record.registry.get_spec(record.category, "size")
	return not spec.is_empty() and float(value) >= float(spec["min"]) and float(value) <= float(spec["max"])


# A portal validates the destination before applying its non-rounded size.
# The normal editor still uses the shared parameter step.
func apply_precise_size(value: float) -> void:
	record.parameters["size"] = value
	_apply_body_size(_active_body_size(value))


func restore_movement(state: Variant) -> bool:
	if not state is Dictionary or state.size() != 2 or not valid_precise_size(state.get("size")):
		return false
	var checked: Dictionary = record.registry.normalize(record.category, "speed", state.get("speed"))
	if not checked["ok"] or not is_equal_approx(float(state["speed"]), float(checked["value"])):
		return false
	var speed_value := float(state["speed"])
	apply_precise_size(float(state["size"]))
	drive_multiplier = speed_value / 2.0
	record.parameters["speed"] = speed_value
	return true


func editor_snapshot() -> Dictionary:
	var data := {"color": get_parameter("color").to_html()}
	for key in Parameters.BEHAVIOR_FIELDS:
		data[key] = record.get_parameter(key)
	if uses_relation_cards and _relation_cards_initialized:
		data["relationship_cards"] = _relation_cards.duplicate()
	return data


func restore_editor(state: Variant) -> bool:
	if not state is Dictionary or state.size() != Parameters.BEHAVIOR_FIELDS.size() + 1 + int(state.has("relationship_cards")):
		return false
	var encoded: Variant = state.get("color")
	if not encoded is String or encoded.length() != 8 or not Color.html_is_valid(encoded):
		return false
	var cards: Variant = state.get("relationship_cards", {})
	if state.has("relationship_cards"):
		if not uses_relation_cards or not cards is Dictionary or cards.size() > 32:
			return false
		for target: Variant in cards:
			if not target is String or not target.is_valid_identifier() or cards[target] not in RELATION_CARD_VALUES + ["LOVE"]:
				return false
	for key in Parameters.BEHAVIOR_FIELDS:
		if not set_parameter(key, state.get(key)):
			return false
	if state.has("relationship_cards"):
		set_relation_cards(cards)
	elif uses_relation_cards:
		_relation_cards_initialized = false
		_relation_cards.clear()
	return set_parameter("color", Color.html(encoded))


func is_alchemically_wet() -> bool:
	return thermal_state.get("mode") == "wet"


func is_alchemically_frozen() -> bool:
	return thermal_state.get("mode") == "frozen"


func alchemy_pauses_pursuit() -> bool:
	return sink_remaining > 0.0 or garden_calm or root_remaining > 0.0 or luna_obscured or is_alchemically_wet() or is_alchemically_frozen() or sensed_angel() != null


func movement_multiplier() -> float:
	var multiplier := drive_multiplier
	var mood := companion_mood
	if not companion_owner.is_empty() and mood < 0.5:
		multiplier *= lerpf(0.65, 1.0, mood * 2.0)
	if energy_remaining > 0.0:
		multiplier *= 2.0
	if sprinting:
		multiplier *= player_sprint_multiplier if accepts_player_input() else 1.45
	if thermal_state.get("mode") == "chill":
		multiplier *= 0.5
	if titan_remaining > 0.0:
		multiplier *= 0.52
	return multiplier


func take_nonlethal_damage(amount: int, scale_by_size:=true) -> void:
	if amount <= 0 or int(get_parameter("health")) <= 0:
		return
	sleep_remaining = 0.0
	voluntary_rest=false
	var minimum := maxi(1, int(record.registry.get_spec(record.category, "health")["min"]))
	record.set_parameter("health", maxi(minimum, int(get_parameter("health")) - (_size_scaled_damage(amount) if scale_by_size else amount)))


func _update_thermal_tint() -> void:
	if not is_instance_valid(_marker):
		return
	match thermal_state.get("mode", ""):
		"wet": _marker.self_modulate = Color("82aed4")
		"chill", "frozen": _marker.self_modulate = Color("a0d7fd")
		"heat", "burn": _marker.self_modulate = Color("ffb06d")
		_: _marker.self_modulate = Color.WHITE


func _draw() -> void:
	super._draw()
	var center := Vector2(0, -motion.elevation - body_height() * 0.42)
	if sleep_remaining > 0.0 and not has_meta(&"has_authored_rest_pose"):
		draw_string(ThemeDB.fallback_font, center + Vector2(7.0, -body_height() * 0.55), "z z",
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color("ddd0fa"))
	elif not companion_owner.is_empty() and companion_mood < 0.5 and get_parameter("alive"):
		var cue := center - Vector2(0, body_height() * 0.66)
		for offset: float in [-5.0, 0.0, 5.0]:
			draw_circle(cue + Vector2(offset, 0), 1.3, Color("a99dbb"))
	var radius := maxf(foot_radius(), 6.0) + 3.0
	if jet_remaining > 0.0 and thrust_requested and not is_attached() and _current_water() == null:
		var nozzle := Vector2(0.0, -motion.elevation + 2.0)
		draw_colored_polygon(PackedVector2Array([nozzle + Vector2(-5, 0), nozzle + Vector2(5, 0),
			nozzle + Vector2(1, 16)]), Color("ff9271"))
		draw_line(nozzle, nozzle + Vector2(1, 9), Color("fff1a3"), 2.0, true)
	elif glide_remaining > 0.0 and not motion.grounded and not is_attached() and _current_water() == null:
		draw_arc(center + Vector2(0, radius * 0.7), radius, 0.42, 2.72, 16, Color("bde4f5"), 1.6, true)
	if tempo_remaining > 0.0:
		var tint := Color("fcc277") if tempo_fast else Color("96d3ff")
		var end := 1.6 if tempo_fast else 0.65
		draw_arc(center, radius + 7.0, 0.1, end, 16, tint, 1.5, true)
		draw_arc(center, radius + 7.0, PI + 0.1, PI + end, 16, tint, 1.5, true)
	if not alchemy_disposition.is_empty():
		var tint := Color("f49b67") if alchemy_social_mode() in ["RAGE", "UMBRELLA"] else Color("dfb7fa")
		draw_arc(center, radius + 11.0, 0.0, TAU, 20, tint, 1.5, true)
	if sink_remaining > 0.0:
		var ground := Vector2(0.0, -motion.elevation - SINK_DEPTH)
		draw_arc(ground, radius + 4.0, 0.0, TAU, 19, Color("a1ae7f"), 2.0, true)
	if root_remaining > 0.0:
		var feet := Vector2(0.0, -motion.elevation)
		for side in [-1.0, 1.0]:
			var start := feet + Vector2(side * (radius + 5.0), 4)
			draw_polyline(PackedVector2Array([start, feet + Vector2(side * radius * 0.65, 0),
				feet + Vector2(side * radius * 0.45, -10)]), Color("8ac575"), 2.2, true)
	if magnet_remaining > 0.0:
		draw_arc(center, radius + 9.0, 0.2, 2.9, 16, Color("e9a2e1"), 1.8, true)
		draw_arc(center, radius + 9.0, 3.4, 6.1, 16, Color("a6cbf6"), 1.8, true)
	if stone_remaining > 0.0:
		draw_arc(center, radius + 4.0, 0.0, TAU, 8, Color("aaa6b5"), 3.0, true)
	match thermal_state.get("mode", ""):
		"wet":
			draw_circle(center, radius + 3.0, Color(0.38, 0.76, 0.98, 0.18))
			draw_arc(center, radius + 3.0, 0.0, TAU, 28, Color("93d8ff"), 1.6, true)
			draw_circle(center + Vector2(radius - 2.0, 3.0), 1.8, Color("bce9ff"))
			draw_circle(center + Vector2(-radius + 3.0, -4.0), 2.2, Color("bce9ff"))
		"frozen":
			var outline := PackedVector2Array([center + Vector2(-radius, 6), center + Vector2(-radius * 0.7, -radius),
				center + Vector2(3, -radius - 4), center + Vector2(radius, -radius * 0.3),
				center + Vector2(radius * 0.7, radius * 0.65), center + Vector2(-radius, 6)])
			draw_colored_polygon(outline, Color(0.45, 0.82, 1.0, 0.24))
			draw_polyline(outline, Color("a7dfff"), 1.6, true)
		"burn":
			for offset in [-5.0, 0.0, 5.0]:
				var root := center + Vector2(offset, -2.0)
				draw_line(root + Vector2(-1, 2), root + Vector2(2, -7.0 - absf(offset)), Color("ff8947"), 2.5, true)
	if electric_charge.is_empty() or not get_parameter("alive"):
		return
	var tint := Color("ffe783") if electric_charge["entry_damage"] > 0 else Color("b8c7e2")
	draw_arc(center, radius, -0.95, 0.85, 18, tint, 1.7, true)
	draw_arc(center, radius, 2.2, 4.0, 18, tint, 1.7, true)
