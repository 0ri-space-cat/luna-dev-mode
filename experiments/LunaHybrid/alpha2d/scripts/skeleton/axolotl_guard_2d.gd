extends "res://alpha2d/scripts/skeleton/axolotl_body_2d.gd"
## The waterfall guardian is an ordinary living Entity with a saved body.

const CATEGORY := "giant_axolotl"
const ROAR_SECONDS := 0.9

var _roar_audio: AudioStreamPlayer2D
var _roar_remaining := 0.0


func _ready() -> void:
	super._ready()
	_roar_audio = AudioStreamPlayer2D.new()
	_roar_audio.max_distance = 320.0
	_roar_audio.volume_db = -13.0
	_roar_audio.stream = _roar_sample()
	add_child(_roar_audio)


func play_editor_roar() -> void:
	play_guard_roar()


func play_guard_roar() -> void:
	# Local feedback for an actual reaction, not an extra attack or access flag.
	_roar_remaining = ROAR_SECONDS
	_roar_audio.play()
	queue_redraw()


func clear_editor_roar() -> void:
	_roar_remaining = 0.0
	if is_instance_valid(_roar_audio):
		_roar_audio.stop()
	queue_redraw()


static func _roar_sample() -> AudioStreamWAV:
	# Temporary graybox sound, deliberately distinct from the four flute notes.
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var frames := 13230
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for index in range(frames):
		var seconds := float(index) / float(sample.mix_rate)
		var envelope := minf(1.0, float(index) / 850.0) * minf(1.0, float(frames - index) / 4400.0)
		var phase := TAU * (155.0 * seconds - 42.0 * seconds * seconds)
		var growl := sin(phase + sin(TAU * 17.0 * seconds) * 0.42) * 0.60 \
			+ sin(phase * 2.03) * 0.24 + sin(phase * 3.08) * 0.16
		bytes.encode_s16(index * 2, roundi(growl * envelope * 8500.0))
	sample.data = bytes
	return sample


func _physics_process(delta: float) -> void:
	if _roar_remaining > 0.0:
		_roar_remaining = maxf(0.0, _roar_remaining - delta)
		queue_redraw()
	super._physics_process(delta)


func _draw() -> void:
	super._draw()
	if _roar_remaining <= 0.0:
		return
	var progress := 1.0 - _roar_remaining / ROAR_SECONDS
	var center := Vector2(0, -motion.elevation - body_height())
	var tint := Color(1.0, 0.68, 0.51, 1.0 - progress)
	for index in range(2):
		draw_arc(center, 16.0 + index * 8.0 + progress * 22.0, PI + 0.4, TAU - 0.4, 24, tint, 2.0, true)


func can_edit_parameter(key: String) -> bool:
	return key == "health" or (key not in Parameters.ATTACHMENT_FIELDS and super.can_edit_parameter(key))


func set_parameter(key: String, value: Variant) -> bool:
	if key == "health":
		return record.set_parameter(key, value)
	return super.set_parameter(key, value)


func refresh_form_marker() -> void:
	_marker.polygon = PackedVector2Array([Vector2(-20, -2), Vector2(-25, -9), Vector2(-22, -21),
		Vector2(-14, -27), Vector2(10, -26), Vector2(24, -18), Vector2(22, -6), Vector2(13, 0)])
	var gills := Line2D.new()
	gills.points = PackedVector2Array([Vector2(-22, -16), Vector2(-34, -21), Vector2(-21, -19),
		Vector2(-28, -31), Vector2(-15, -23)])
	gills.width = 4.0
	gills.default_color = Color("cc609e")
	_marker.add_child(gills)
