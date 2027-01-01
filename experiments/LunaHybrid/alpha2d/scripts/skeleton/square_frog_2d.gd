extends "res://alpha2d/scripts/skeleton/fauna_body_2d.gd"
## Local shoreline hops use the same motion and contacts as every other body.

var bank_point := Vector2.ZERO
var listener_id := ""
var _rest := 1.2
var _croak: AudioStreamPlayer2D
var _croak_rest := 0.0
static var _sample: AudioStreamWAV


func _ready() -> void:
	super._ready()
	if _sample == null:
		_sample = _make_croak()
	_croak = AudioStreamPlayer2D.new()
	_croak.stream = _sample
	_croak.volume_db = -19.0
	_croak.max_distance = 125.0
	add_child(_croak)
	for x in [-6.0, 6.0]:
		var eye := Polygon2D.new()
		eye.polygon = PackedVector2Array([Vector2(x - 1.5, -17), Vector2(x + 1.5, -17),
			Vector2(x + 1.5, -14), Vector2(x - 1.5, -14)])
		eye.color = Color("373448")
		_marker.add_child(eye)


func _wander_on_support(delta: float) -> Vector2:
	if not motion.grounded or is_attached():
		return Vector2.ZERO
	if position.distance_to(birth_point) > 37.0 or get_parameter("behavior_mode") != "WANDER" \
			or get_parameter("luna_relation") != "NEUTRAL" or get_parameter("control_source") != "NONE" \
			or music_interest.is_finite() or magic_illusion_target.is_finite():
		return super._wander_on_support(delta)
	_rest -= delta
	_croak_rest = maxf(0.0, _croak_rest - delta)
	if _rest > 0.0:
		return Vector2.ZERO
	_rest = 1.2
	var toward := bank_point if position.distance_squared_to(birth_point) <= position.distance_squared_to(bank_point) else birth_point
	var height := motion.elevation
	if not _is_dry(toward, height) or not _clear_step(toward, height) \
			or not motion._has_support(toward, height, surfaces, true):
		return Vector2.ZERO
	var mass := _total_mass()
	var kick := ((toward - position) * 2.8).limit_length(48.0) * mass
	if apply_impulse(kick, 128.0 * mass):
		var listener := world_registry.get_entity(listener_id) as AlphaSkeletonElevationBody2D
		if _croak_rest == 0.0 and listener != null and listener.location_id == location_id \
				and listener.position.distance_squared_to(position) < 125.0 ** 2:
			_croak.play()
			_croak_rest = 5.0
	return Vector2.ZERO


static func _make_croak() -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(2800 * 2)
	for index in 2800:
		var t := float(index) / sample.mix_rate
		var envelope := minf(1.0, t * 170.0) * exp(-24.0 * t)
		var pulse := 0.6 + 0.4 * cos(TAU * 26.0 * t)
		var phase := TAU * (155.0 * t - 210.0 * t * t)
		data.encode_s16(index * 2, roundi(sin(phase) * pulse * envelope * 8500.0))
	sample.data = data
	return sample
