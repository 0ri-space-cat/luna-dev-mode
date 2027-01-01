extends "res://alpha2d/scripts/skeleton/fauna_body_2d.gd"
## Amphibian movement and local social cues use the same physical body.

const SPECIES := "axolotl"
const MATE_REACH := 145.0
const CALL_RADIUS := 150.0
const CONTACT_SECONDS := 0.8
const Flute = preload("res://alpha2d/scripts/runtime2d/flute_2d.gd")
const Fauna = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")

var attention: Fauna
var luna_id := ""
var emotion := ""
var _call: AudioStreamPlayer2D
var _call_cooldown := 0.0


func _ready() -> void:
	super._ready()
	_call = AudioStreamPlayer2D.new()
	_call.max_distance = CALL_RADIUS
	_call.volume_db = -23.0
	_call.stream = Flute.tone("R")
	add_child(_call)


func refresh_form_marker() -> void:
	_marker.polygon = PackedVector2Array([Vector2(-19, -6), Vector2(-9, -17), Vector2(9, -18),
		Vector2(19, -13), Vector2(17, -4), Vector2(2, 0), Vector2(-9, -3)])
	for side in [-1.0, 1.0]:
		var gills := Line2D.new()
		gills.points = PackedVector2Array([Vector2(side * 9.0, -13), Vector2(side * 16.0, -22),
			Vector2(side * 14.0, -17), Vector2(side * 21.0, -19)])
		gills.width = 3.0
		gills.default_color = Color("#d97198")
		_marker.add_child(gills)


func can_court(other: Fauna) -> bool:
	return _can_act() and get_parameter("ai_enabled") and get_parameter("control_source") == "NONE" \
		and get_parameter("behavior_mode") != "FLEE" and get_parameter("luna_relation") != "AFRAID" \
		and _can_sense_social_target(other) and position.distance_squared_to(other.position) <= MATE_REACH * MATE_REACH \
		and segment_clears_walls(Vector3(position.x, position.y, motion.elevation + 7.0),
			Vector3(other.position.x, other.position.y, other.motion.elevation + 7.0), walls)


func loves_luna() -> bool:
	return get_parameter("luna_relation") == "LOVE" or (alchemy_disposition.get("mode") == "CHARM" \
		and alchemy_disposition.get("source") == luna_id and float(alchemy_disposition.get("remaining", 0.0)) > 0.0)


func follows_luna() -> bool:
	var mode: String = get_parameter("behavior_mode")
	return loves_luna() or (get_parameter("target_group") == "LUNA" and (mode == "FOLLOW" \
		or (mode == "AUTO" and get_parameter("luna_relation") == "FRIEND")))


func cue(state: String) -> void:
	if state == emotion:
		return
	if state in ["INTEREST", "AFFECTION", "JEALOUS"] and _call_cooldown <= 0.0 and is_instance_valid(_call):
		_call.pitch_scale = 0.65 if state == "JEALOUS" else 1.15
		_call.play()
		_call_cooldown = 2.0
	emotion = state
	queue_redraw()


func _physics_process(delta: float) -> void:
	_call_cooldown = maxf(0.0, _call_cooldown - delta)
	super._physics_process(delta)


func _wander_on_support(delta: float) -> Vector2:
	if record.category != SPECIES:
		return super._wander_on_support(delta)
	swim_intent = 0.0
	if get_parameter("luna_relation") in ["HOSTILE", "AFRAID"] or get_parameter("behavior_mode") in ["IDLE", "FLEE", "CHASE"] \
			or alchemy_disposition.get("mode") in ["RAGE", "UMBRELLA", "COMPANION"]:
		return super._wander_on_support(delta)
	var traveler := world_registry.get_entity(luna_id) as AlphaSkeletonElevationBody2D
	var destination := music_interest
	if is_instance_valid(traveler) and not destination.is_finite() and follows_luna() \
			and traveler.get("location_id") == location_id:
		destination = traveler.position
	var gap := 37.0
	if destination.is_finite() and is_instance_valid(traveler) and traveler.direction.is_zero_approx() \
			and position.distance_to(destination) <= 75.0 \
			and is_instance_valid(attention) and can_court(attention) and not loves_luna() \
			and attention.get("attention") == self:
		destination = attention.position
		gap = 20.0 + attention.foot_radius()
	# A pair swims alongside one another at the bank during the same local window.
	# An active player stimulus or edited FOLLOW keeps precedence.
	if not destination.is_finite() and ambient_destination.is_finite() and ambient_destination.x < birth_point.x:
		destination = ambient_destination
		gap = 3.0
	if not destination.is_finite() and is_instance_valid(attention) and can_court(attention):
		destination = attention.position
		gap = 20.0
	if not destination.is_finite():
		destination = ambient_destination
		gap = 3.0
	if not destination.is_finite():
		return super._wander_on_support(delta)
	var water := _current_water()
	var heading := position.direction_to(destination) if position.distance_to(destination) > gap else Vector2.ZERO
	if water != null:
		var target_height := water.surface + (3.0 if not water.bounds.has_point(destination) else -4.0)
		var lift := GRAVITY * gravity_scale * world_gravity_multiplier / SWIM_ACCELERATION
		swim_intent = clampf(lift + (target_height - motion.elevation - motion.vertical_speed * 0.13) / 9.0, -0.5, 1.0)
		if not water.bounds.has_point(position + heading * 8.0) and motion.elevation < water.surface - 0.5:
			return Vector2.ZERO
		return heading if _clear_step(position + heading * 12.0, motion.elevation) else Vector2.ZERO
	if heading.is_zero_approx() or not _clear_step(position + heading * 12.0, motion.elevation):
		return Vector2.ZERO
	return heading


func _draw() -> void:
	super._draw()
	if entity_id in ["W1_AXOLOTL_GOLD", "W1_AXOLOTL_ROSE"]:
		var flower := Vector2(3.0, -motion.elevation - body_height() * 0.72)
		draw_circle(flower, 3.0, Color("#ead2f5"))
		draw_circle(flower, 1.25, Color("#efcb78"))
	if emotion.is_empty() or not _can_act():
		return
	var glyph := "♥" if emotion == "AFFECTION" else ("!" if emotion == "JEALOUS" else "♪")
	draw_string(ThemeDB.fallback_font, Vector2(-4.0, -motion.elevation - body_height() - 13.0), glyph,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("#f0a3bc"))
