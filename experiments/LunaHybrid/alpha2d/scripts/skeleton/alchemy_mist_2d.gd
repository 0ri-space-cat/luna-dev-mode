extends Node2D
## Temporary fog in a bounded volume of the existing planar world.

const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Profile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const MAX_CLOUDS := 3
const RADIUS := 106.0
const HEIGHT_SCALE := 2.65

var _clouds: Array[Dictionary] = []


func release_at(point: Vector2, height: float, location: String, seconds: float) -> void:
	if _clouds.size() >= MAX_CLOUDS:
		_clouds.pop_front()
	_clouds.append({"point": point, "height": height, "location": location, "remaining": seconds})
	queue_redraw()


func tick(delta: float) -> void:
	if delta <= 0.0 or _clouds.is_empty():
		return
	for index in range(_clouds.size() - 1, -1, -1):
		var cloud := _clouds[index]
		cloud["remaining"] -= delta
		if cloud["remaining"] <= 0.0:
			_clouds.remove_at(index)
	queue_redraw()


func obscures(observer: Body, luna: Body) -> bool:
	if _clouds.is_empty() or observer == luna or observer.location_id != luna.location_id:
		return false
	var from := _eye(observer)
	var to := _eye(luna)
	for cloud in _clouds:
		if cloud["location"] != luna.location_id:
			continue
		var point: Vector2 = cloud["point"]
		var center := Vector3(point.x, point.y, (cloud["height"] + 15.0) * HEIGHT_SCALE)
		var closest := Geometry3D.get_closest_point_to_segment(center, from, to) if not from.is_equal_approx(to) else from
		if center.distance_squared_to(closest) <= RADIUS * RADIUS:
			return true
	return false


static func _eye(body: Body) -> Vector3:
	return Vector3(body.position.x, body.position.y, (body.motion.elevation + body.body_height() * 0.7) * HEIGHT_SCALE)


func snapshot() -> Array[Dictionary]:
	var data: Array[Dictionary] = []
	for cloud in _clouds:
		var point: Vector2 = cloud["point"]
		data.append({"point": [point.x, point.y], "height": cloud["height"],
			"location": cloud["location"], "remaining": cloud["remaining"]})
	return data


static func valid_snapshot(state: Variant, location_at: Callable) -> bool:
	if not state is Array or state.size() > MAX_CLOUDS:
		return false
	for cloud in state:
		if not cloud is Dictionary or cloud.size() != 4:
			return false
		var point: Variant = cloud.get("point")
		if not point is Array or point.size() != 2 or not _number_in(point[0], -100000.0, 100000.0) \
				or not _number_in(point[1], -100000.0, 100000.0):
			return false
		if cloud.get("location") != location_at.call(Vector2(point[0], point[1])) \
				or not _number_in(cloud.get("height"), -1000.0, 100000.0) \
				or not _number_in(cloud.get("remaining"), 0.0, Profile.MIST_LIMIT) or cloud["remaining"] <= 0.0:
			return false
	return true


static func _number_in(value: Variant, minimum: float, maximum: float) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) \
		and float(value) >= minimum and float(value) <= maximum


func restore(state: Array) -> void:
	_clouds.clear()
	for cloud in state:
		release_at(Vector2(cloud["point"][0], cloud["point"][1]), cloud["height"],
			cloud["location"], float(cloud["remaining"]))
	queue_redraw()


func _draw() -> void:
	for cloud in _clouds:
		var fade := clampf(float(cloud["remaining"]) / 2.0, 0.0, 1.0)
		var center: Vector2 = cloud["point"] - Vector2(0.0, cloud["height"] + 15.0)
		draw_set_transform(center, 0.0, Vector2(1.0, 0.69))
		draw_circle(Vector2.ZERO, RADIUS, Color(0.66, 0.35, 0.97, 0.19 * fade))
		draw_circle(Vector2(-12, 0), RADIUS * 0.78, Color(0.43, 0.65, 0.98, 0.2 * fade))
		draw_circle(Vector2(19, -6), RADIUS * 0.66, Color(0.81, 0.44, 0.97, 0.19 * fade))
		draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 48, Color(0.72, 0.62, 0.98, 0.54 * fade), 1.8, true)
