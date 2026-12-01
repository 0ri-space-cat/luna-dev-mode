extends RefCounted
## Durable, deduplicated counts for the three authored court cases.
## This ledger is separate from overload instability and recovery state.

const MAX_SERIAL := 2147483647
const MAX_REVIVALS := 100000
const INDECENCY := "INDECENCY"
const CRUELTY := "CRUELTY"
const EVASION := "DEATH_EVASION"
const CASES := [INDECENCY, CRUELTY, EVASION]
# Prototype balance. Each case is triggered independently and once per profile.
const FOREST_THRESHOLD := 36
const CRUELTY_THRESHOLD := 48
const DISTINCT_VICTIMS := 12
const REVIVAL_THRESHOLD := 32
const EFFECT_SECONDS := 240.0
const HEARING_INTERVAL := 360.0
const MAX_KILL_RECORDS := 256
const KILL_RECORDS_PER_VICTIM := 16

var forest_interactions := 0
var forest_case_adjudicated := false
var death_serial := 0
var death_evasions: Array[String] = []
var kills := {}
var closed_cases: Array[String] = []
var hearing := ""
var effect := ""
var effect_until := 0.0
var frost_ready_at := 0.0
var next_hearing_at := 0.0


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


func suspect_kill(episode_id: String) -> bool:
	if CRUELTY in closed_cases or kills.has(episode_id) \
			or not _valid_episode_id(episode_id, death_serial):
		return false
	if kills.size() >= MAX_KILL_RECORDS:
		return false
	kills[episode_id] = false
	return true


func confirm_kill(episode_id: String) -> bool:
	if not kills.has(episode_id) or kills[episode_id]:
		return false
	# A suspected death may still be revived or rolled back. Only a
	# confirmed death may displace a previous confirmed record.
	var victim := episode_id.get_slice(":", 1)
	var count := 0
	var oldest := ""
	var oldest_serial := MAX_SERIAL
	for recorded: String in kills:
		if not kills[recorded] or recorded.get_slice(":", 1) != victim:
			continue
		count += 1
		var serial := int(recorded.get_slice(":", 0).trim_prefix("D"))
		if oldest.is_empty() or serial < oldest_serial:
			oldest = recorded
			oldest_serial = serial
	if count >= KILL_RECORDS_PER_VICTIM:
		kills.erase(oldest)
	kills[episode_id] = true
	return true


func count_case(case_id: String) -> int:
	match case_id:
		INDECENCY:
			return forest_interactions
		CRUELTY:
			return kills.values().count(true)
		EVASION:
			return death_evasions.size()
	return 0


func next_case(now: float) -> String:
	if not hearing.is_empty():
		return hearing
	if now < next_hearing_at or not active_effect(now).is_empty():
		return ""
	if not forest_case_adjudicated and forest_interactions >= FOREST_THRESHOLD:
		return INDECENCY
	if CRUELTY not in closed_cases and count_case(CRUELTY) >= CRUELTY_THRESHOLD:
		var victims := {}
		for episode: String in kills:
			if kills[episode]:
				victims[episode.get_slice(":", 1)] = true
		if victims.size() >= DISTINCT_VICTIMS:
			return CRUELTY
	if EVASION not in closed_cases and death_evasions.size() >= REVIVAL_THRESHOLD:
		return EVASION
	return ""


func close_hearing(now: float) -> void:
	if hearing == INDECENCY:
		forest_case_adjudicated = true
	else:
		closed_cases.append(hearing)
	effect = hearing
	effect_until = now + EFFECT_SECONDS
	next_hearing_at = now + HEARING_INTERVAL
	hearing = ""


func active_effect(now: float) -> String:
	return effect if now < effect_until else ""


func clear_effect() -> void:
	effect = ""
	effect_until = 0.0
	frost_ready_at = 0.0


func snapshot() -> Dictionary:
	return {"death_serial": death_serial, "death_evasions": death_evasions.duplicate(),
		"forest_interactions": forest_interactions, "forest_case_adjudicated": forest_case_adjudicated,
		"cases": {"kills": kills.duplicate(), "closed": closed_cases.duplicate(), "hearing": hearing,
			"effect": effect, "effect_until": effect_until, "frost_ready_at": frost_ready_at,
			"next_hearing_at": next_hearing_at}}


func restore(value: Variant) -> bool:
	if not value is Dictionary or value.has("forest_interactions") != value.has("forest_case_adjudicated"):
		return false
	var count: Variant = value.get("forest_interactions", 0)
	var adjudicated: Variant = value.get("forest_case_adjudicated", false)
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
	return _restore_cases(value.get("cases", {}))


func _restore_cases(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	var records: Variant = state.get("kills", {})
	var completed: Variant = state.get("closed", [])
	var in_session: Variant = state.get("hearing", "")
	var sanction: Variant = state.get("effect", "")
	var until: Variant = state.get("effect_until", 0.0)
	var ready_at: Variant = state.get("frost_ready_at", 0.0)
	var next_at: Variant = state.get("next_hearing_at", 0.0)
	if not records is Dictionary or records.size() > MAX_KILL_RECORDS or not completed is Array \
			or not in_session is String or in_session not in [""] + CASES \
			or not sanction is String or sanction not in [""] + CASES \
			or not _valid_clock(until) or not _valid_clock(ready_at) or not _valid_clock(next_at):
		return false
	for episode in records:
		if not episode is String or not _valid_episode_id(episode, death_serial) or not records[episode] is bool:
			return false
	var done: Array[String] = []
	if forest_case_adjudicated:
		done.append(INDECENCY)
	for item in completed:
		if item not in [CRUELTY, EVASION] or item in done:
			return false
		done.append(item)
	if in_session in done or (not sanction.is_empty() and sanction not in done) \
			or (sanction.is_empty() != (float(until) == 0.0)) \
			or (sanction != INDECENCY and float(ready_at) != 0.0):
		return false
	kills = records.duplicate()
	closed_cases.assign(completed)
	hearing = in_session
	effect = sanction
	effect_until = float(until)
	frost_ready_at = float(ready_at)
	next_hearing_at = float(next_at)
	return true


func _valid_clock(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and float(value) >= 0.0


func _valid_episode_id(value: String, maximum_serial: int) -> bool:
	if value.length() > 128:
		return false
	var parts := value.split(":", false, 1)
	if parts.size() != 2 or not parts[0].begins_with("D") \
			or not parts[0].trim_prefix("D").is_valid_int() or not parts[1].is_valid_identifier():
		return false
	var serial := int(parts[0].trim_prefix("D"))
	return serial > 0 and serial <= maximum_serial
