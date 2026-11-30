extends RefCounted
## Durable, deduplicated counts for the three authored court cases.
## This ledger is separate from overload instability and recovery state.

const MAX_SERIAL := 2147483647
const MAX_REVIVALS := 100000

var forest_interactions := 0
var forest_case_adjudicated := false
var death_serial := 0
var death_evasions: Array[String] = []


func record_forest_interaction() -> bool:
	if forest_case_adjudicated or forest_interactions >= MAX_SERIAL:
		return false
	forest_interactions += 1
	return true


func begin_death_episode(entity_id: String) -> String:
	if not entity_id.is_valid_identifier() or death_serial >= MAX_SERIAL:
		return ""
	death_serial += 1
	return "D%d:%s" % [death_serial, entity_id]


func record_death_evasion(episode_id: String) -> bool:
	if not _valid_episode_id(episode_id, death_serial) \
			or death_evasions.has(episode_id) or death_evasions.size() >= MAX_REVIVALS:
		return false
	death_evasions.append(episode_id)
	return true


func snapshot() -> Dictionary:
	return {"death_serial": death_serial, "death_evasions": death_evasions.duplicate(),
		"forest_interactions": forest_interactions, "forest_case_adjudicated": forest_case_adjudicated}


func restore(value: Variant) -> bool:
	if not value is Dictionary or value.size() not in [2, 4]:
		return false
	var count: Variant = value.get("forest_interactions", 0)
	var adjudicated: Variant = value.get("forest_case_adjudicated", false)
	if value.size() == 4 and (not value.has("forest_interactions") or not value.has("forest_case_adjudicated")):
		return false
	if typeof(count) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(count)) \
			or float(count) < 0.0 or float(count) > MAX_SERIAL or floorf(float(count)) != float(count) \
			or not adjudicated is bool or (adjudicated and count <= 0):
		return false
	var serial: Variant = value.get("death_serial")
	var episodes: Variant = value.get("death_evasions")
	if typeof(serial) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(serial)) \
			or float(serial) < 0.0 or float(serial) > MAX_SERIAL or floorf(float(serial)) != float(serial) \
			or not episodes is Array or episodes.size() > MAX_REVIVALS:
		return false
	var seen := {}
	for episode in episodes:
		if not episode is String or not _valid_episode_id(episode, int(serial)) or seen.has(episode):
			return false
		seen[episode] = true
	forest_interactions = int(count)
	forest_case_adjudicated = adjudicated
	death_serial = int(serial)
	death_evasions.assign(episodes)
	return true


func _valid_episode_id(value: String, maximum_serial: int) -> bool:
	if value.length() > 128:
		return false
	var parts := value.split(":", false, 1)
	if parts.size() != 2 or not parts[0].begins_with("D") \
			or not parts[0].trim_prefix("D").is_valid_int() or not parts[1].is_valid_identifier():
		return false
	var serial := int(parts[0].trim_prefix("D"))
	return serial > 0 and serial <= maximum_serial
