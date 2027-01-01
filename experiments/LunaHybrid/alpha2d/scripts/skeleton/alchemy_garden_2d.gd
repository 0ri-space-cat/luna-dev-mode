extends Node2D

const Duration = preload("res://alpha2d/scripts/runtime2d/active_duration_2d.gd")
const Profile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const RADIUS := 160.0
const HEIGHT := 20.0

var time := Duration.new(Profile.GARDEN_LIMIT)
var center := Vector2.ZERO
var height := 0.0


func grow_at(point: Vector2, elevation: float, seconds: float) -> void:
	center = point
	height = elevation
	time.restore(seconds)
	queue_redraw()


func tick(delta: float) -> int:
	if time.remaining <= 0.0 or delta <= 0.0:
		return 0
	var before := ceili(time.remaining)
	time.tick(delta)
	queue_redraw()
	return before - ceili(time.remaining)


func snapshot() -> Dictionary:
	return {} if time.remaining <= 0.0 else {
		"x": center.x, "y": center.y, "height": height, "remaining": time.remaining,
	}


static func valid_snapshot(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	if state.is_empty():
		return true
	if state.size() != 4:
		return false
	for key in ["x", "y", "height", "remaining"]:
		var value: Variant = state.get(key)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or absf(float(value)) > 100000.0:
			return false
	return float(state["remaining"]) > 0.0 and float(state["remaining"]) <= Profile.GARDEN_LIMIT


func restore(state: Dictionary) -> void:
	if state.is_empty():
		time.restore(0.0)
		queue_redraw()
	else:
		grow_at(Vector2(float(state["x"]), float(state["y"])), float(state["height"]), float(state["remaining"]))


func _draw() -> void:
	if time.remaining <= 0.0:
		return
	var point := center - Vector2(0, height)
	var fade := minf(1.0, time.remaining / 2.0)
	draw_set_transform(point, 0.0, Vector2(1.0, 0.68))
	draw_circle(Vector2.ZERO, RADIUS, Color(0.35, 0.72, 0.38, fade * 0.22))
	for index in 46:
		var offset := Vector2.from_angle(float(index) * 2.39996) * RADIUS * sqrt(float(index) / 46.0)
		draw_line(offset, offset + Vector2(-2, -7), Color(0.4, 0.75, 0.39, fade), 1.5, true)
		draw_circle(offset + Vector2(-2, -7), 2.4, Color(0.98, 0.8, 0.76, fade))
