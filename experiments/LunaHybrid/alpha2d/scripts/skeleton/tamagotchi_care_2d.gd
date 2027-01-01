extends RefCounted

# Graybox tuning in active seconds. Only a pet kept inside the device
# spends these reserves, and a suspended world does not advance them.
const FED_SECONDS := 20.0 * 60.0
const HUNGRY_WARNING_SECONDS := 5.0 * 60.0
const MOOD_DRAIN_PER_SECOND := 1.0 / (40.0 * 60.0)
const STARTING_MOOD := 0.8
const FEED_HEAL := 10
const MOOD_GAIN := {"treat": 0.1, "sleep": 0.2, "wash": 0.15, "play": 0.2}

var hunger_remaining := FED_SECONDS
var mood := STARTING_MOOD


func advance(delta: float) -> void:
	var until_hungry := maxf(0.0, hunger_remaining - HUNGRY_WARNING_SECONDS)
	var hungry_time := maxf(0.0, delta - until_hungry)
	hunger_remaining = maxf(0.0, hunger_remaining - delta)
	mood = maxf(0.0, mood - (delta + 2.0 * hungry_time) * MOOD_DRAIN_PER_SECOND)


func interact(action: String) -> bool:
	if not MOOD_GAIN.has(action):
		return false
	if action == "treat":
		hunger_remaining = FED_SECONDS
	mood = minf(1.0, mood + float(MOOD_GAIN[action]))
	return true


func snapshot(identity: String) -> Dictionary:
	return {"id": identity, "hunger_remaining": hunger_remaining, "mood": mood}


func restore(raw: Variant, identity: String) -> bool:
	if not raw is Dictionary:
		return false
	if raw.is_empty():
		return true
	if identity.is_empty() or raw.size() != 3 or raw.get("id") != identity:
		return false
	var hunger: Variant = raw.get("hunger_remaining")
	var saved_mood: Variant = raw.get("mood")
	if not _within(hunger, FED_SECONDS) or not _within(saved_mood, 1.0):
		return false
	hunger_remaining = float(hunger)
	mood = float(saved_mood)
	return true


static func _within(value: Variant, maximum: float) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) \
		and float(value) >= 0.0 and float(value) <= maximum
