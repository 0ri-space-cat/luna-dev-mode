extends Node2D
## Presentation only: called after the local timeline successfully commits.
const BUTTON = preload("res://alpha2d/assets/meadows_slice/ui/tools/showcase/time-button.webp")
const LENGTH := 0.62
const PRESS_END := 0.13
const CORAL := Color("#fb8b87")
const PLUM := Color("#533051")
const IVORY := Color("#fff0dd")

var _origin := Vector2.INF
var _from := Vector2.INF
var _to := Vector2.INF
var _age := 0.0


func play_at(origin: Vector2, old_point := Vector2.INF, final_point := Vector2.INF) -> void:
	if not origin.is_finite():
		return
	_origin = origin
	_from = old_point
	_to = final_point
	_age = 0.0
	z_index = 7
	queue_redraw()


func _process(delta: float) -> void:
	if not _origin.is_finite():
		return
	_age += maxf(0.0, delta)
	if _age >= LENGTH:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	if not _origin.is_finite():
		return
	var anchor := to_local(_origin)
	var cap := smoothstep(0.0, 0.055, _age) * (1.0 - smoothstep(0.060, PRESS_END, _age))
	var rebound := sin(PI * smoothstep(0.087, 0.20, _age)) * 0.06
	var body_size := BUTTON.get_size() * (50.0 / maxf(BUTTON.get_width(), BUTTON.get_height()))
	body_size *= Vector2(1.0 + cap * 0.055, 1.0 - cap * 0.20 + rebound)
	var fade := 1.0 - smoothstep(0.22, 0.49, _age)
	var lower_edge := anchor + Vector2(0, 18)
	draw_texture_rect(BUTTON, Rect2(lower_edge - Vector2(body_size.x * .5, body_size.y), body_size), false, Color(1.0, 1.0, 1.0, fade))
	var t := clampf((_age - 0.10) / (LENGTH - 0.10), 0.0, 1.0)
	if t <= 0.0 or t >= 1.0:
		return
	var ink := smoothstep(0.0, .12, t) * (1.0 - smoothstep(.50, 1.0, t))
	if _from.is_finite() and _to.is_finite():
		var start := to_local(_from)
		var finish := to_local(_to)
		if start.distance_to(finish) > 10.0:
			_draw_return(start, finish, t, ink)
			_draw_echo_ring(finish, t, ink * .70)
			return
		_draw_echo_ring(finish, t, ink)
	else:
		_draw_echo_ring(anchor + Vector2(0, 8), t, ink)


func _draw_return(start: Vector2, finish: Vector2, t: float, ink: float) -> void:
	var forward := start.direction_to(finish)
	var across := forward.orthogonal()
	var span := start.distance_to(finish)
	for i in range(4):
		var progress := clampf(smoothstep(0.0, .80, t) - float(i) * .115, 0.0, 1.0)
		if progress <= 0.0:
			continue
		var point := start.lerp(finish, progress) + across * sin(progress * PI) * minf(16.0, span * .17)
		var edge := 8.0 - float(i)
		var alpha := ink * (1.0 - float(i) * .16)
		var wing := point - forward * edge
		var ends := PackedVector2Array([wing + across * edge * .62, point, wing - across * edge * .62])
		draw_polyline(ends, Color(PLUM, alpha * .90), 5.0, true)
		draw_polyline(ends, Color(IVORY if i == 0 else CORAL, alpha), 2.2, true)


func _draw_echo_ring(center: Vector2, t: float, ink: float) -> void:
	for i in range(2):
		var rad := lerpf(34.0 - i * 8.0, 5.0, smoothstep(0.0, 1.0, t))
		var spin := -.4 - t * 1.8 + i * PI
		draw_arc(center, rad, spin, spin + 1.3, 18, Color(PLUM, ink * .64), 5.0, true)
		draw_arc(center, rad, spin, spin + 1.3, 18, Color(CORAL if i == 0 else IVORY, ink), 2.0, true)
