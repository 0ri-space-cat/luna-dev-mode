extends RefCounted
## Timed reactions on physical bodies. Ice surfaces are owned by their locations.

const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Fauna = preload("res://scripts/skeleton/fauna_body_2d.gd")
const MaterialProfile = preload("res://scripts/core/material_profile.gd")
const Profile = preload("res://scripts/runtime2d/consumable_profile_2d.gd")


static func accepts_inactive(body: Body, effect: String) -> bool:
	if body.life_suspended_remaining > 0.0:
		return false
	var mode: String = body.thermal_state.get("mode", "")
	match effect:
		"HYDRO":
			return mode in ["burn", "heat"]
		"PYRO":
			return body.record.category in ["prop", "fridge"] and MaterialProfile.is_flammable(body.get_parameter("material"))
		"CLEAR":
			return not mode.is_empty()
	return false


static func apply(body: Body, effect: String, seconds: int) -> void:
	var previous: String = body.thermal_state.get("mode", "")
	var mode := ""
	if effect == "HYDRO":
		# A splash first puts out existing fire. A separate dose can form the bubble.
		if previous != "burn" and body.get_parameter("alive"):
			mode = "wet"
	elif not body.is_alchemically_wet() and body._current_water() == null:
		mode = "burn" if MaterialProfile.is_flammable(body.get_parameter("material")) else "heat"
	elif previous == "wet":
		# Wetness from Hydro still expires on its original active-time clock.
		return
	if mode.is_empty():
		body.thermal_state = {}
	else:
		var duration := float(seconds)
		if previous == mode:
			duration = maxf(duration, float(body.thermal_state["remaining"]))
		body.thermal_state = {"mode": mode, "remaining": duration}


static func tick_body(body: Body, delta: float) -> void:
	if delta <= 0.0 or body.thermal_state.is_empty():
		return
	var state := body.thermal_state
	var mode: String = state["mode"]
	if (mode in ["burn", "heat"] and body._current_water() != null) \
			or (not body.get_parameter("alive") and not accepts_inactive(body, "PYRO")):
		body.thermal_state = {}
		return
	var previous: float = state["remaining"]
	var remaining := maxf(0.0, previous - delta)
	if mode == "burn" and body.get_parameter("alive") and (body is Fauna or body.record.category == "player"):
		var ticks := ceili(previous - 0.00001) - ceili(remaining - 0.00001)
		if ticks > 0:
			body.take_nonlethal_damage(ticks * 2)
	if remaining > 0.0:
		state["remaining"] = remaining
	else:
		body.thermal_state = {}


static func valid_state(state: Variant, body: Body) -> bool:
	if not state is Dictionary:
		return false
	if state.is_empty():
		return true
	var mode: Variant = state.get("mode")
	var remaining: Variant = state.get("remaining")
	if state.size() != 2 or mode not in ["wet", "heat", "burn"] \
			or typeof(remaining) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(remaining)):
		return false
	if not body.get_parameter("alive") and (mode != "burn" or not accepts_inactive(body, "PYRO")):
		return false
	var maximum := Profile.HYDRO_LIMIT if mode == "wet" else Profile.PYRO_LIMIT
	return float(remaining) > 0.0 and float(remaining) <= maximum
