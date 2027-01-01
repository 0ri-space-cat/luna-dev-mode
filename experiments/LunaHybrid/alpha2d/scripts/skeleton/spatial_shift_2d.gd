extends Node2D
## A projected position in the current Adventure camera, resolved to real support.

const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const MIN_SHIFT := 26.0
const ATTEMPTS := 56
const FLASH_SECONDS := 0.36
const CHANNELS := [Color("74e6fb"), Color("dc8df5"), Color("eea4be")]

var home: Node
var _remaining := 0.0
var _marks := PackedVector2Array()


static func accepts(body: Body) -> bool:
	return body != null and body.visible and not body.is_attached() and not body.has_passenger()


func shift(body: Body) -> bool:
	_start_flash(body)
	var from := _marks[0]
	var frame := visible_world()
	var room: Rect2 = home._room_view.bounds
	var address: String = home._entity_location(body.position)
	if not frame.has_point(from) or (room.has_area() and not room.has_point(body.position)):
		return false
	var landing := _choose_landing(body, frame, room, address)
	if not landing.is_finite():
		return false
	_land(body, landing, address)
	return true


func phase_shift(body: Body, landing: Vector3) -> bool:
	_start_flash(body)
	var point := Vector2(landing.x, landing.y)
	var address: String = home._entity_location(body.position)
	if not landing.is_finite() or home._phase_scene(point) != home._phase_scene(body.position) \
			or not _safe_landing(body, point, landing.z, address):
		return false
	_land(body, landing, address)
	return true


func _start_flash(body: Body) -> void:
	_marks = PackedVector2Array([_project(body.position, body.motion.elevation, body.body_height())])
	_remaining = FLASH_SECONDS
	queue_redraw()


func _land(body: Body, landing: Vector3, address: String) -> void:
	var point := Vector2(landing.x, landing.y)
	if body == home.actor:
		home._move_home_travelers(point, address, landing.z)
	else:
		body.position = point
		body.motion.reset_on_surface(point, landing.z)
		body._stop_active_motion()
		body._impulse_velocity = Vector2.ZERO
		body.velocity = Vector2.ZERO
		body.location_id = address
		body._sync_projection()
	_marks.append(_project(point, landing.z, body.body_height()))


func visible_world() -> Rect2:
	var camera: Camera2D = home._camera
	camera.force_update_scroll()
	var screen := get_viewport_rect()
	if home.game_mode == "WINDOWED":
		var margin: Vector2 = screen.size * home.WindowFrame.INSET
		screen = Rect2(screen.position + margin, screen.size - margin * 2.0)
	return camera.get_canvas_transform().affine_inverse() * screen


func _choose_landing(body: Body, frame: Rect2, room: Rect2, address: String) -> Vector3:
	var radius := body.foot_radius()
	var visible_feet := frame.grow(-radius)
	var head_margin := maxf(0.0, body.body_height() - radius)
	visible_feet.position.y += head_margin
	visible_feet.size.y -= head_margin
	var patches: Array[Dictionary] = []
	for surface: Dictionary in home._surfaces:
		if not surface.get("safe", true):
			continue
		var bounds: Rect2 = surface["bounds"]
		if bounds.size.x <= body.motion.safe_margin * 2.0 or bounds.size.y <= body.motion.safe_margin * 2.0:
			continue
		var height: float = surface["height"]
		var in_view := Rect2(visible_feet.position + Vector2(0, height), visible_feet.size)
		var usable := in_view.intersection(bounds.grow(-body.motion.safe_margin))
		if room.has_area():
			usable = usable.intersection(room.grow(-radius))
		if usable.has_area():
			patches.append({"bounds": usable, "height": height})
	if patches.is_empty():
		return Vector3.INF
	for attempt in ATTEMPTS:
		var patch: Dictionary = patches[randi_range(0, patches.size() - 1)]
		var bounds: Rect2 = patch["bounds"]
		var point := Vector2(randf_range(bounds.position.x, bounds.end.x), randf_range(bounds.position.y, bounds.end.y))
		if _valid_landing(body, point, patch["height"], address):
			return Vector3(point.x, point.y, patch["height"])
	for patch in patches:
		var point: Vector2 = patch["bounds"].get_center()
		if _valid_landing(body, point, patch["height"], address):
			return Vector3(point.x, point.y, patch["height"])
	return Vector3.INF


func _valid_landing(body: Body, point: Vector2, height: float, address: String) -> bool:
	return point.distance_squared_to(body.position) >= MIN_SHIFT * MIN_SHIFT and _safe_landing(body, point, height, address)


func _safe_landing(body: Body, point: Vector2, height: float, address: String) -> bool:
	if home._entity_location(point) != address or not body._is_dry(point, height) \
			or not body.fits_walls_at(point, height, body.foot_radius()):
		return false
	if not body.motion._has_support(point, height, home._surfaces, true):
		return false
	for identity in home.entities.list_ids():
		var other := home.entities.get_entity(identity) as Body
		if other == body or not other.visible:
			continue
		if height + body.body_height() <= other.motion.elevation or height >= other.motion.elevation + other.body_height():
			continue
		var gap := body.foot_radius() + other.foot_radius()
		if point.distance_squared_to(other.position) < gap * gap:
			return false
	return true


static func _project(point: Vector2, height: float, body_height: float) -> Vector2:
	return point - Vector2(0, height + body_height * 0.5)


func tick(delta: float) -> void:
	if delta <= 0.0 or _remaining <= 0.0:
		return
	_remaining = maxf(0.0, _remaining - delta)
	queue_redraw()


func clear() -> void:
	_remaining = 0.0
	_marks.clear()
	queue_redraw()


func _draw() -> void:
	if _remaining <= 0.0:
		return
	var life := _remaining / FLASH_SECONDS
	for mark in _marks:
		for index in CHANNELS.size():
			var color: Color = CHANNELS[index]
			color.a = life * 0.85
			var offset := Vector2((index - 1) * (6.0 + life * 7.0), -9.0 + index * 9.0)
			draw_rect(Rect2(mark + offset - Vector2(11, 1), Vector2(22.0 - index * 4.0, 3)), color)
			draw_rect(Rect2(mark - offset + Vector2(13, -2), Vector2(4, 4)), color)
