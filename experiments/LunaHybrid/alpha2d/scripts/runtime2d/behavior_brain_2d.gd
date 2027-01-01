extends RefCounted
## Bounded, data-driven 2D motion brain. Authored static collision is planned
## by GridNavigation2D; actual actor collisions stay in CharacterBody2D.
## No species, geography, scripted NPC routes or secret placements live here.

const PIXELS_PER_UNIT := 80.0
const REPLAN_INTERVAL := 0.35
const GOAL_REPLAN_DISTANCE := 24.0
const WAYPOINT_REACHED := 10.0
const FLEE_DISTANCE := 160.0

var _wander_timer := 0.0
var _wander_direction := Vector2.RIGHT
var _route := PackedVector2Array()
var _route_cursor := 0
var _route_timer := 0.0
var _route_target := Vector2.ZERO
var _route_mode := ""
var _route_revision := -1
var _route_flying := false
var _route_swimming := false
var _route_climbing := false
var _route_navigation

var last_target_id := ""
var last_resolved_mode := "IDLE"
# Optional physical 2D+height steering, only supplied by the F6 host.
var last_spatial_route := false


func direction_for(actor: CharacterBody2D, registry, delta: float, social: Dictionary = {}) -> Vector2:
	last_target_id = ""
	last_resolved_mode = "IDLE"
	last_spatial_route = false
	if registry == null or actor.record == null:
		return Vector2.ZERO
	var mode := str(social.get("mode", actor.get_parameter("behavior_mode")))
	if mode == "AUTO":
		match str(actor.get_parameter("luna_relation")):
			"FRIEND", "LOVE": mode = "FOLLOW" if not actor.get("uses_relation_cards") else "WANDER"
			"HOSTILE": mode = "CHASE"
			"AFRAID": mode = "FLEE"
			_: mode = "WANDER"
	last_resolved_mode = mode
	if mode == "IDLE":
		return Vector2.ZERO
	if mode == "WANDER":
		return _wander(delta)
	if mode not in ["FOLLOW", "CHASE", "FLEE", "ATTACK"]:
		return Vector2.ZERO

	var distance_px: float = float(actor.get_parameter("sense_range")) * PIXELS_PER_UNIT
	var target_group := str(actor.get_parameter("target_group")) if social.is_empty() else "ANY"
	var options: Array[Dictionary] = registry.candidates_2d(
		str(actor.record.id), actor.global_position, target_group,
		distance_px, actor.location_id, 24)
	var winner := ""
	var nearest_sq := INF
	var target_position := Vector2.ZERO
	var passenger_id:=""
	if actor.has_method("has_passenger") and actor.has_passenger() and actor.get("motion")!=null and actor.motion.fast_stationary:
		passenger_id=actor._rider.entity_id
	for entry in options:
		# A carried or seated passenger is part of the carrier's own
		# compound physical body, not the closest independent prey.
		# Keep the Adventure candidate ordering untouched.
		if entry["id"]==passenger_id:continue
		if not social.is_empty() and entry["id"] != social["target"]:
			continue
		if mode=="ATTACK" and (not actor.has_method("can_attack_target") or not actor.can_attack_target(registry.get_entity(entry["id"]))):continue
		if mode in ["CHASE","ATTACK"] and entry["group"] == "LUNA" \
				and actor.has_method("alchemy_pauses_pursuit") and actor.alchemy_pauses_pursuit():
			continue
		var d: float = actor.global_position.distance_squared_to(entry["position"])
		if d < nearest_sq:
			nearest_sq = d
			winner = str(entry["id"])
			target_position = entry["position"]
	if winner.is_empty():
		if mode=="ATTACK" and actor.has_method("attack_drive"):actor.attack_drive(null,delta)
		return Vector2.ZERO
	last_target_id = winner
	if mode=="ATTACK":
		if not actor.has_method("attack_drive"):return Vector2.ZERO
		var attack:Variant=actor.attack_drive(registry.get_entity(winner),delta)
		if attack is Vector2:
			last_spatial_route=true
			return attack
		# Approach on the same real navigation as a pursuit; the attack
		# controller owns anticipation, the contact and the retreat.
		mode="CHASE"
	if actor.has_method("directed_spatial_drive"):
		var spatial: Variant = actor.directed_spatial_drive(mode,registry.get_entity(winner),delta)
		if spatial is Vector2:
			last_spatial_route = true
			return spatial
	var difference: Vector2 = target_position - actor.global_position
	if difference.length_squared() < 0.01:
		return Vector2.ZERO

	if mode == "FOLLOW":
		var following_gap: float = float(actor.get_parameter("follow_distance")) * PIXELS_PER_UNIT
		var physical_gap := 0.0
		if actor.has_method("pursuit_clearance"):
			physical_gap = float(actor.pursuit_clearance(registry.get_entity(winner)))
		var remaining := difference.length() - maxf(following_gap, physical_gap)
		if remaining <= 0.0:
			return Vector2.ZERO
		if physical_gap > following_gap:
			# Resized followers cannot reach a configured gap inside the target.
			# Ease to the outside of its footprint rather than keep pushing it.
			var goal := target_position - difference.normalized() * physical_gap
			return _navigated_direction(actor, goal, mode, delta) * clampf(remaining / 14.0, 0.0, 1.0)

	if mode == "FLEE":
		if difference.length() >= distance_px * 0.9:
			return Vector2.ZERO
		# A fleeing actor must NOT run 10 A* searches every physics frame.
		# Keep the chosen escape destination until it is reached or a replanning
		# interval, navigation revision or movement ability requires an update.
		var nav: Variant = actor.get("navigation")
		var destination: Vector2 = _route_target
		var recalculate: bool = (
			_route_timer <= 0.0
			or _route_mode != "FLEE"
			or nav != _route_navigation
			or (nav != null and nav.revision != _route_revision)
			or (destination != actor.global_position
				and destination.distance_squared_to(actor.global_position) < 20.0 * 20.0)
		)
		if recalculate:
			destination = _flee_goal(actor, -difference.normalized())
		return _navigated_direction(actor, destination, mode, delta)
	if mode == "CHASE" and (actor.has_method("pursuit_clearance") or actor.get("spaced_pursuit")==true):
		var target: Variant = registry.get_entity(winner)
		var gap := float(actor.pursuit_clearance(target)) if actor.has_method("pursuit_clearance") else float(actor.foot_radius()+target.foot_radius()+12.0)
		var remaining := difference.length() - gap
		if remaining <= 0.0:
			return Vector2.ZERO
		# Approach the outside of the target instead of routing onto its occupied
		# feet. Ease the final pace, so tiny separation changes don't cause e.g.
		# the fox to flip walk/idle every physics tick.
		var goal := target_position - difference.normalized() * gap
		return _navigated_direction(actor, goal, mode, delta) * clampf(remaining / 14.0, 0.0, 1.0)
	return _navigated_direction(actor, target_position, mode, delta)


func avoid_obstacle() -> void:
	# Collision with actors may require a new plan even when the target did not
	# move. Static barriers are handled by the grid on the next recalculation.
	_route_timer = 0.0
	_wander_direction = _wander_direction.rotated(2.27)
	_wander_timer = 1.7


func _navigated_direction(actor: CharacterBody2D, goal: Vector2, mode: String,
		delta: float) -> Vector2:
	var navigation: Variant = actor.get("navigation")
	if navigation == null:
		_route = PackedVector2Array()
		return (goal - actor.global_position).normalized()

	var can_fly: bool = actor.has_ability("FLY")
	var can_swim: bool = actor.has_ability("SWIM")
	var can_climb: bool = actor.has_ability("CLIMB")
	_route_timer -= maxf(delta, 0.0)
	var should_replan: bool = (
		_route_timer <= 0.0
		or navigation != _route_navigation
		or navigation.revision != _route_revision
		or mode != _route_mode
		or can_fly != _route_flying
		or can_swim != _route_swimming
		or can_climb != _route_climbing
		or goal.distance_squared_to(_route_target) > GOAL_REPLAN_DISTANCE * GOAL_REPLAN_DISTANCE
	)
	if should_replan:
		_route = navigation.get_path(actor.global_position, goal, can_fly, can_swim, can_climb)
		_route_cursor = 0
		_route_timer = REPLAN_INTERVAL
		_route_target = goal
		_route_mode = mode
		_route_navigation = navigation
		_route_revision = navigation.revision
		_route_flying = can_fly
		_route_swimming = can_swim
		_route_climbing = can_climb
	if _route.is_empty():
		# Never try walking straight through an authored solid if no path exists.
		return Vector2.ZERO
	while _route_cursor < _route.size() and actor.global_position.distance_to(
			_route[_route_cursor]) <= WAYPOINT_REACHED:
		_route_cursor += 1
	if _route_cursor >= _route.size():
		return Vector2.ZERO
	return (_route[_route_cursor] - actor.global_position).normalized()


func _flee_goal(actor: CharacterBody2D, away: Vector2) -> Vector2:
	var navigation: Variant = actor.get("navigation")
	if navigation == null:
		return actor.global_position + away * FLEE_DISTANCE
	# Search a handful of alternative headings around blocking geometry.
	# Queries are bounded and only use the actor's real FLY/ground mobility.
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		for travel in [FLEE_DISTANCE, FLEE_DISTANCE * 0.5]:
			var destination: Vector2 = actor.global_position + away.rotated(angle) * travel
			if navigation.is_walkable(destination, actor.has_ability("FLY"), actor.has_ability("SWIM"),
				actor.has_ability("CLIMB")):
				if not navigation.get_path(actor.global_position, destination,
						actor.has_ability("FLY"), actor.has_ability("SWIM"),
						actor.has_ability("CLIMB")).is_empty():
					return destination
	return actor.global_position


func _wander(delta: float) -> Vector2:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = 1.7
		_wander_direction = _wander_direction.rotated(1.27)
	return _wander_direction
