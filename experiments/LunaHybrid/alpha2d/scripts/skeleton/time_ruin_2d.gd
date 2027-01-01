extends RefCounted
## An authored local recording from before Luna arrived. The Time Button
## restores this structure through ordinary support and wall data.

const Timeline = preload("res://alpha2d/scripts/runtime2d/world_timeline_2d.gd")
const Body = preload("res://alpha2d/scripts/skeleton/elevation_body_2d.gd")
const APPROACH := Rect2(1920, 1385, 80, 85)
const FLOOR := {"bounds": Rect2(1994, 1385, 125, 85), "height": 0.0}
const THRESHOLD := Rect2(1955, 1400, 40, 54)
const RECORD := Vector2(2083, 1427)
const WALLS: Array[Dictionary] = [
	{"bounds": Rect2(1994, 1385, 125, 9), "height": 42.0, "layer": 2},
	{"bounds": Rect2(1994, 1461, 125, 9), "height": 42.0, "layer": 2},
	{"bounds": Rect2(2110, 1385, 9, 85), "height": 42.0, "layer": 2},
	{"bounds": Rect2(1994, 1394, 8, 13), "height": 42.0, "layer": 2},
	{"bounds": Rect2(1994, 1449, 8, 12), "height": 42.0, "layer": 2},
]
const TIME_SINCE_COLLAPSE := 17.0

var standing := false
var _history := Timeline.new()
var _host: Node2D
var _colliders: Array[StaticBody2D] = []


func setup(host: Node2D) -> void:
	_host = host
	_history.reset({"format": 2, "structure": {"standing": true}})
	_history.elapsed = TIME_SINCE_COLLAPSE
	_history.record({"format": 2, "structure": {"standing": false}})
	for wall in WALLS:
		var collider: StaticBody2D = _host._build_wall(wall)
		_host._surfaces.erase(_host._wall_surface(wall))
		collider.collision_layer = 0
		_colliders.append(collider)


static func owns(point: Vector2) -> bool:
	return APPROACH.has_point(point) or (FLOOR["bounds"] as Rect2).has_point(point)


func restore_history() -> bool:
	if standing:
		return false
	var record := _history.preview(TIME_SINCE_COLLAPSE)
	if record.is_empty():
		return false
	for identity in _host.entities.list_ids():
		var body := _host.entities.get_entity(identity) as Body
		if body != null and not Body.clears_walls(body.position, body.motion.elevation, body.foot_radius(), WALLS):
			return false
	apply_state(record["world"]["structure"]["standing"])
	return true


func apply_state(restored: bool) -> void:
	if standing == restored:
		return
	standing = restored
	if standing:
		_host._decks.append(FLOOR)
		_host._surfaces.append(FLOOR)
		_host._walls.append_array(WALLS)
	else:
		_host._decks.erase(FLOOR)
		_host._surfaces.erase(FLOOR)
	for index in WALLS.size():
		var wall: Dictionary = WALLS[index]
		if standing:
			_host._surfaces.append(_host._wall_surface(wall))
		else:
			_host._walls.erase(wall)
			_host._surfaces.erase(_host._wall_surface(wall))
		_colliders[index].collision_layer = wall["layer"] if standing else 0
	_host.queue_redraw()


func draw_on(canvas: Node2D, notes: String) -> void:
	canvas.draw_rect(APPROACH, Color("#62596e"))
	if standing:
		canvas.draw_rect(FLOOR["bounds"], Color("#7d7587"))
		for wall in WALLS:
			var bounds: Rect2 = wall["bounds"]
			canvas.draw_rect(bounds, Color("#a49ab6"))
		canvas.draw_rect(Rect2(RECORD - Vector2(13, 14), Vector2(26, 13)), Color("#b4a4b9"))
		if not notes.is_empty():
			canvas.draw_string(ThemeDB.fallback_font, RECORD - Vector2(52, 23), notes,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color("#a8e3f2"))
	else:
		for piece in [Vector2(1978, 1418), Vector2(1983, 1438), Vector2(1970, 1447)]:
			canvas.draw_rect(Rect2(piece, Vector2(10, 5)), Color("#898096"))
