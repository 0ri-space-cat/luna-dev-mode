extends RefCounted
## One minute of position samples. A gap in grounded movement stays a gap.

const SAMPLE_SECONDS := 1.0
const LOOKBACK := 60
const MAX_TICK := 1000000000
const COORDINATE_LIMIT := 100000.0

var _tick := 0
var _until_sample := 0.0
var _tracks := {}
var _instances := {}


func advance(delta: float) -> bool:
	if delta <= 0.0 or not is_finite(delta):
		return false
	_until_sample -= minf(delta, 0.25)
	if _until_sample > 0.00001:
		return false
	_until_sample += SAMPLE_SECONDS
	_tick += 1
	return true


func observe(identity: String, instance: int, scene: String, point: Vector3) -> void:
	var track: Dictionary = _tracks.get(identity, {})
	if track.get("scene") != scene or _instances.get(identity, instance) != instance:
		track = {"scene": scene, "samples": []}
		_tracks[identity] = track
	_instances[identity] = instance
	var samples: Array = track["samples"]
	var sample: Array = [_tick, point.x, point.y, point.z] if point.is_finite() else [_tick]
	# Consecutive samples at the same position represent one continuous interval.
	if samples.is_empty() or samples.back().slice(1) != sample.slice(1):
		samples.append(sample)
	var horizon := _tick - LOOKBACK
	while samples.size() > 1 and samples[1][0] <= horizon:
		samples.pop_front()
	if samples[0][0] < horizon:
		samples[0][0] = horizon


func bind(identity: String, instance: int, scene: String) -> void:
	if not _tracks.has(identity):
		return
	if _tracks[identity]["scene"] != scene:
		forget(identity)
	else:
		_instances[identity] = instance


func forget(identity: String) -> void:
	_tracks.erase(identity)
	_instances.erase(identity)


func keep_live(ids: Array[String]) -> void:
	for identity in _tracks.keys():
		if not ids.has(identity):
			forget(identity)


func past_position(identity: String, instance: int, scene: String, seconds: int = LOOKBACK) -> Vector3:
	if seconds < 1 or seconds > LOOKBACK:
		return Vector3.INF
	var track: Dictionary = _tracks.get(identity, {})
	if track.get("scene") != scene or _instances.get(identity, instance) != instance:
		return Vector3.INF
	var samples: Array = track["samples"]
	for index in range(samples.size() - 1, -1, -1):
		var sample: Array = samples[index]
		if sample[0] <= _tick - seconds:
			return Vector3(sample[1], sample[2], sample[3]) if sample.size() == 4 else Vector3.INF
	return Vector3.INF


func snapshot() -> Dictionary:
	if _tracks.is_empty():
		return {}
	return {"tick": _tick, "until_sample": _until_sample, "tracks": _tracks.duplicate(true)}


func restore(data: Variant, maximum_bodies: int) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		_tick = 0
		_until_sample = 0.0
		_tracks.clear()
		_instances.clear()
		return true
	if data.size() != 3 or not _whole_in(data.get("tick"), 1, MAX_TICK) \
			or not _number_in(data.get("until_sample"), 0.0, SAMPLE_SECONDS + 0.0001):
		return false
	var tick := int(data["tick"])
	var tracks: Variant = data.get("tracks")
	if not tracks is Dictionary or tracks.size() > maximum_bodies:
		return false
	for identity in tracks:
		if not identity is String or identity.length() > 96 or not identity.is_valid_identifier():
			return false
		var track: Variant = tracks[identity]
		if not track is Dictionary or track.size() != 2 or not track.get("scene") is String \
				or track["scene"].is_empty() or track["scene"].length() > 160:
			return false
		var samples: Variant = track.get("samples")
		if not samples is Array or samples.is_empty() or samples.size() > LOOKBACK + 1:
			return false
		var previous := maxi(0, tick - LOOKBACK - 1)
		for sample in samples:
			if not sample is Array or sample.size() not in [1, 4] \
					or not _whole_in(sample[0], previous + 1, tick):
				return false
			for index in range(1, sample.size()):
				if not _number_in(sample[index], -COORDINATE_LIMIT, COORDINATE_LIMIT):
					return false
			previous = int(sample[0])
	_tick = tick
	_until_sample = float(data["until_sample"])
	_tracks = tracks.duplicate(true)
	_instances.clear()
	return true


static func _whole_in(value: Variant, low: int, high: int) -> bool:
	return _number_in(value, low, high) and float(value) == floorf(float(value))


static func _number_in(value: Variant, low: float, high: float) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) \
		and float(value) >= low and float(value) <= high
