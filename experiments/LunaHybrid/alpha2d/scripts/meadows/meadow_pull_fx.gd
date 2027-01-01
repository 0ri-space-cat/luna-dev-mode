extends Node2D
## Short blue/turquoise echo after a successful physical pull.
const LENGTH := .34
var _life := 0.0
var _from: Vector2
var _toward: Vector2


func play_at(start: Vector2, end: Vector2) -> void:
	_from = start
	_toward = end
	z_index = 5
	_life = LENGTH
	queue_redraw()


func _process(dt: float) -> void:
	_life -= dt
	if _life <= 0.0: queue_free()
	else: queue_redraw()


func _draw() -> void:
	if _life <= 0.0 or _from.is_equal_approx(_toward): return
	var t := 1.0 - _life / LENGTH
	var ink := Color("#a5fffc")
	ink.a = (1.0-t)*.78
	var start := to_local(_from)
	var end := to_local(_toward)
	var heading := start.direction_to(end)
	var tangent := heading.orthogonal()
	for i in 4:
		var step := clampf(t * 1.30 + float(i)*.12,0.0,1.0)
		var pin := start.lerp(end,step)
		var edge := lerpf(8.0,3.0,step)
		var tips := PackedVector2Array([pin-heading*edge+tangent*edge, pin, pin-heading*edge-tangent*edge])
		draw_polyline(tips,Color("#4a53a5")*Color(1,1,1,ink.a),4.0,true)
		draw_polyline(tips,ink,1.8,true)
