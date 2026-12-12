extends RefCounted
## Screen-space weight for the optical pane. It never writes the world camera.
const REST := Vector2(0.50, 0.52)
const MAX_TILT := 0.082 # 4.7 degrees
const TRAVEL_BOUNDS := Rect2(0.12, 0.14, 0.76, 0.75)
var center := REST
var tilt := 0.0
var dragging := false
var _target := REST
var _grab_offset := Vector2.ZERO
var _velocity := Vector2.ZERO
var _spin := 0.0


func grab(pointer: Vector2) -> void:
	dragging = true
	_grab_offset = center - pointer
	_target = center


func track(pointer: Vector2) -> void:
	if dragging:
		_target = (pointer + _grab_offset).clamp(TRAVEL_BOUNDS.position, TRAVEL_BOUNDS.end)


func release() -> void:
	dragging = false
	_target = REST


func reset() -> void:
	release()
	center = REST
	_velocity = Vector2.ZERO
	tilt = 0.0
	_spin = 0.0


func advance(delta: float) -> void:
	# Bounded fixed-size substeps cope with slow or uneven render frames.
	var remaining := clampf(delta, 0.0, 0.06)
	var response := 24.0 if dragging else 15.0
	while remaining > 0.0:
		var tick := minf(remaining, 1.0 / 120.0)
		remaining -= tick
		_velocity += ((_target - center) * response * response - _velocity * 1.90 * response) * tick
		center += _velocity * tick
		var sway := clampf(_velocity.x * 0.21, -MAX_TILT, MAX_TILT)
		_spin += ((sway - tilt) * 290.0 - _spin * 23.0) * tick
		tilt = clampf(tilt + _spin * tick, -MAX_TILT, MAX_TILT)
	if not dragging and center.distance_to(REST) < 0.00015 and _velocity.length() < 0.002 			and absf(tilt) < 0.002 and absf(_spin) < 0.02:
		reset()


func pane_uv(screen: Vector2, viewport_size: Vector2, art_aspect: float, zoom: float) -> Vector2:
	# Mirror the shader viewport transform: hit-test the art, not its bounding box.
	var height := maxf(viewport_size.y * 0.96, viewport_size.x * 0.53 / art_aspect)
	var size := Vector2(art_aspect, 1.0) * height * zoom
	var pivot := Vector2(lerpf(0.50, 0.465, smoothstep(1.0, 6.6, zoom)), 0.5)
	return (screen - center * viewport_size).rotated(-tilt) / size + pivot
