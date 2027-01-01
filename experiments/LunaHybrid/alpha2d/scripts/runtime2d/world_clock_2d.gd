extends RefCounted
## Shared time of day and SLOW / NORMAL / FAST simulation speed.
## Only game-simulation adapters read this factor: UI and real OS time are never
## touched, and recovery cooldowns keep advancing in unscaled real time.
## The rates are engineering placeholders pending author balancing.

signal mode_changed(mode: String)
signal pace_changed(pace: float)
signal superposition_changed(active: bool)
signal minute_changed(minute: int)

const SLOW := "SLOW"
const NORMAL := "NORMAL"
const FAST := "FAST"
const SCALES := {SLOW: 0.5, NORMAL: 1.0, FAST: 2.0}
const MAX_PACE_SCALE := 8.0
const SUPERPOSITION_IDLE_RATE := 3.0
const SUPERPOSITION_MINUTES_PER_SECOND := 300.0 # one calendar cycle in 4.8 real seconds
const MINUTES_PER_DAY := 24 * 60
const MORNING_MINUTE := 6 * 60
const START_MINUTE := 9 * 60
const EVENING_MINUTE := 18 * 60
const NIGHT_MINUTE := 22 * 60
const MINUTES_PER_SIM_SECOND := 1.0

enum Phase { MORNING, DAY, EVENING, NIGHT }

var mode := NORMAL
var _pace_scale := -1.0
var _superposition := false
# Meadows may deliberately exempt the player from the world pace.
var affects_luna := false
var _day_minute: float = float(START_MINUTE)


func set_mode(requested: String) -> bool:
	if not SCALES.has(requested):
		return false
	var previous := scale()
	var previous_mode := mode
	_clear_superposition()
	mode = requested
	_pace_scale = -1.0
	if mode != previous_mode: mode_changed.emit(mode)
	if previous != scale(): pace_changed.emit(scale())
	return true


func set_pace_scale(value: float) -> bool:
	if not is_finite(value) or value < 0.0 or value > MAX_PACE_SCALE:
		return false
	var previous := scale()
	var previous_mode := mode
	_clear_superposition()
	_pace_scale = value
	for legacy: String in SCALES:
		if value == float(SCALES[legacy]):
			mode = legacy
			_pace_scale = -1.0
			break
	if mode != previous_mode: mode_changed.emit(mode)
	if previous != scale(): pace_changed.emit(scale())
	return true


func superposition_active() -> bool:
	return _superposition


func _clear_superposition() -> void:
	if _superposition:
		_superposition = false
		superposition_changed.emit(false)


func enter_superposition() -> void:
	if _superposition:return
	set_pace_scale(MAX_PACE_SCALE)
	_superposition = true
	superposition_changed.emit(true)


func scale() -> float:
	return _pace_scale if _pace_scale >= 0.0 else float(SCALES.get(mode, 1.0))


func luna_scale() -> float:
	return scale() if affects_luna else 1.0


func luna_delta(unscaled_delta: float) -> float:
	if not is_finite(unscaled_delta) or unscaled_delta < 0.0:
		return 0.0
	return unscaled_delta * luna_scale()


static func exact_time(value: Variant) -> int:
	if not value is String: return -1
	var parts: PackedStringArray = value.split(":",true)
	if parts.size()!=2 or parts[0].length()!=2 or parts[1].length()!=2: return -1
	for part: String in parts:
		for character: String in part:
			if character not in "0123456789": return -1
	var hour:=int(parts[0])
	var minute:=int(parts[1])
	return hour*60+minute if hour<24 and minute<60 else -1


func sim_delta(unscaled_delta: float) -> float:
	if not is_finite(unscaled_delta) or unscaled_delta < 0.0:
		return 0.0
	return unscaled_delta * scale()


func advance(unscaled_delta: float) -> void:
	var elapsed_minutes := unscaled_delta * SUPERPOSITION_MINUTES_PER_SECOND if _superposition else sim_delta(unscaled_delta) * MINUTES_PER_SIM_SECOND
	if is_finite(elapsed_minutes) and elapsed_minutes > 0.0:
		set_time_of_day(fposmod(_day_minute + elapsed_minutes, float(MINUTES_PER_DAY)))


func precise_minute_of_day() -> float:
	return _day_minute


func minute_of_day() -> int:
	return int(_day_minute)


func phase() -> Phase:
	var minute := minute_of_day()
	if minute < MORNING_MINUTE or minute >= NIGHT_MINUTE:
		return Phase.NIGHT
	if minute < START_MINUTE:
		return Phase.MORNING
	if minute < EVENING_MINUTE:
		return Phase.DAY
	return Phase.EVENING


func set_time_of_day(minute: float) -> bool:
	if not is_finite(minute) or minute < 0.0 or minute >= MINUTES_PER_DAY:
		return false
	var previous := minute_of_day()
	_day_minute = minute
	if minute_of_day() != previous:
		minute_changed.emit(minute_of_day())
	return true


static func is_valid_window(start: Variant, end: Variant) -> bool:
	return _is_whole_minute(start) and _is_whole_minute(end) and int(start) != int(end)


static func _is_whole_minute(value: Variant) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and number >= 0.0 and number < MINUTES_PER_DAY and floorf(number) == number


## The start is inclusive, the end exclusive. A descending interval crosses midnight.
func is_in_window(start: int, end: int) -> bool:
	if not is_valid_window(start, end):
		return false
	var now := minute_of_day()
	if start < end:
		return now >= start and now < end
	return now >= start or now < end


func snapshot() -> Dictionary:
	var data := {"mode": mode, "day_minute": _day_minute}
	# Legacy states and other scenes remain identical unless explicitly enabled.
	if affects_luna: data["affects_luna"] = true
	if _pace_scale >= 0.0: data["pace_scale"] = _pace_scale
	if _superposition: data["superposition"] = true
	return data


func restore(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var requested_mode: Variant = data.get("mode", null)
	if typeof(requested_mode) != TYPE_STRING or not SCALES.has(requested_mode):
		return false
	var saved_minute: Variant = data.get("day_minute", START_MINUTE)
	if typeof(saved_minute) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var requested_minute := float(saved_minute)
	if not is_finite(requested_minute) or requested_minute < 0.0 or requested_minute >= MINUTES_PER_DAY:
		return false
	var requested_affects: Variant = data.get("affects_luna",false)
	if not requested_affects is bool: return false
	var requested_pace: Variant = data.get("pace_scale",-1.0)
	if data.has("pace_scale") and (typeof(requested_pace) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(requested_pace)) or float(requested_pace)<0.0 or float(requested_pace)>MAX_PACE_SCALE): return false
	var requested_superposition: Variant = data.get("superposition",false)
	if not requested_superposition is bool or (requested_superposition and float(requested_pace)!=MAX_PACE_SCALE):return false
	var previous_superposition := _superposition
	var previous_pace := scale()
	var previous_mode := mode
	var previous_minute := minute_of_day()
	mode = str(requested_mode)
	_pace_scale = float(requested_pace)
	_superposition = requested_superposition
	affects_luna = requested_affects
	_day_minute = requested_minute
	if mode != previous_mode:
		mode_changed.emit(mode)
	if previous_pace != scale():
		pace_changed.emit(scale())
	if previous_superposition != _superposition:superposition_changed.emit(_superposition)
	if minute_of_day() != previous_minute:
		minute_changed.emit(minute_of_day())
	return true
