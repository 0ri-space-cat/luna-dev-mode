extends RefCounted
## Timed reactions on physical bodies. Ice surfaces are owned by their locations.

const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Fauna = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const MaterialProfile = preload("res://alpha2d/scripts/core/material_profile.gd")
const Profile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const COLD_LIMITS := {"chill": Profile.CHILL_LIMIT, "frozen": Profile.ICE_LIMIT}
const PLAYER_ICE_LIMIT := 8
const PLAYER_SHORT_ICE_LIMIT := 5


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


static func can_chill(body: Body) -> bool:
	return body != null and body.get_parameter("alive") and (body is Fauna or body.record.category in [
		"player", "cat", "mouse", "yeti", "trollik", "fox", "slime_fox", "lizard",
		"glitch_fox", "return_cat", "double_rabbit", "arcane_creature"])


static func apply(body: Body, effect: String, seconds: int) -> void:
	var previous: String = body.thermal_state.get("mode", "")
	var mode := ""
	if effect in ["CHILL", "ICE"]:
		if previous == "frozen" and effect == "CHILL":
			return
		mode = "chill" if effect == "CHILL" else "frozen"
		if mode == "frozen" and body.record.category == "player":
			seconds = mini(seconds, PLAYER_SHORT_ICE_LIMIT if seconds <= Profile.FREEZE_LIMIT else PLAYER_ICE_LIMIT)
	elif previous == "frozen":
		if effect == "PYRO":
			body.thermal_state = {}
		return
	elif effect == "HYDRO":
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


static func tick_body(body: Body, delta: float, lethal_fauna := false, player_damage:=Callable()) -> void:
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
			if lethal_fauna and body is Fauna:
				(body as Fauna).take_fire_damage(ticks * 2)
				if not body.get_parameter("alive"):
					return # Death already cleared the burn.
			elif body.record.category=="player" and player_damage.is_valid():
				player_damage.call(body,ticks*2)
				if not body.get_parameter("alive"):return
			else:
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
	if state.size() != 2 or mode not in ["wet", "heat", "burn", "chill", "frozen"] \
			or typeof(remaining) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(remaining)):
		return false
	if not body.get_parameter("alive") and (mode != "burn" or not accepts_inactive(body, "PYRO")):
		return false
	if COLD_LIMITS.has(mode) and not can_chill(body):
		return false
	var maximum: int = COLD_LIMITS.get(mode, Profile.HYDRO_LIMIT if mode == "wet" else Profile.PYRO_LIMIT)
	if mode == "frozen" and body.record.category == "player":
		maximum = PLAYER_ICE_LIMIT
	return float(remaining) > 0.0 and float(remaining) <= maximum
