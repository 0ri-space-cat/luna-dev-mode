extends Node2D
## Independent urban examples of viewport, personal gaze and ordinary foreground.
## No knowledge flags, new address or required reward.

const EntityBody = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Runes = preload("res://alpha2d/scripts/runtime2d/latin_runes_2d.gd")
const Music = preload("res://alpha2d/scripts/runtime2d/flute_2d.gd")
const ROOF_LOWER := Rect2(5350, 644, 190, 90)
const ROOF_STEPS := [
	{"bounds": Rect2(5240, 648, 70, 65), "height": 6.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(5285, 648, 70, 65), "height": 12.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(5325, 648, 46, 65), "height": 18.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(5477, 648, 63, 65), "height": 18.0, "draw_default": false},
]
const ROOF_BRIDGE := {"bounds": Rect2(5363, 659, 122, 43), "height": 18.0, "safe": false,
	"feature_id": "BRIDGE_CAMERA_LUMA_ROOFTOP"}
const STORE_APPROACH := Rect2(4760, 195, 88, 35)
const STORE := Rect2(4760, 117, 88, 85)
## Unique elevation bit; 524288 belongs to the low RE67 well rim.
const EYE_DOOR := {"bounds": Rect2(4758, 193, 92, 12), "height": 110.0, "layer": 1048576,
	"feature_id": "DOOR_EYES_CLOSED_LUMA"}
const DECKS := [
	{"bounds": ROOF_LOWER, "height": 0.0, "draw_default": false},
	{"bounds": STORE_APPROACH, "height": 0.0, "draw_default": false},
	{"bounds": STORE, "height": 0.0, "draw_default": false},
]
const AWNING_ID := "FG_LUMA_TRANSIT_AWNING"
const AWNING := Rect2(4508, 331, 105, 50)
const POCKET := Rect2(4517, 338, 90, 38)
const AWNING_HEIGHT := 26.0

var home: Node
var _eye_wall: StaticBody2D
var _awning: Polygon2D


static func owns(point: Vector2) -> bool:
	return ROOF_LOWER.has_point(point) or STORE_APPROACH.has_point(point) or STORE.has_point(point) \
		or ROOF_STEPS.any(func(step: Dictionary): return step["bounds"].has_point(point))


func mount(world: Node) -> void:
	home = world
	_eye_wall = home._build_wall(EYE_DOOR, self) as StaticBody2D
	home._surfaces.pop_back()
	home._walls.append(EYE_DOOR)
	_awning = Polygon2D.new()
	_awning.name = AWNING_ID
	_awning.z_index = 40
	_awning.color = Color("746881")
	_awning.polygon = PackedVector2Array([AWNING.position, Vector2(AWNING.end.x, AWNING.position.y),
		AWNING.end, Vector2(AWNING.position.x, AWNING.end.y)])
	add_child(_awning)
	sync_gaze()
	sync_awning()


func door_solid() -> bool:
	return _eye_wall.collision_layer != 0


func set_door(solid: bool) -> void:
	if solid == door_solid():
		return
	if solid:
		if not home._walls.has(EYE_DOOR):
			home._walls.append(EYE_DOOR)
	else:
		home._walls.erase(EYE_DOOR)
	_eye_wall.collision_layer = EYE_DOOR["layer"] if solid else 0
	queue_redraw()


func sync_gaze() -> void:
	var close: bool = home.crystal_observer.luna_eyes_open
	if close and not door_solid():
		var bounds: Rect2 = EYE_DOOR["bounds"]
		for identity in home.entities.list_ids():
			var body := home.entities.get_entity(identity) as EntityBody
			if body != null and not (body.stowed or body.vortex_captured) \
					and body.motion.elevation < float(EYE_DOOR["height"]) \
					and bounds.grow(body.foot_radius()).has_point(body.position):
				close = false
				break
	set_door(close)


func sync_awning() -> void:
	if is_instance_valid(_awning) and is_instance_valid(home.actor):
		var under_awning: bool = POCKET.has_point(home.actor.position) and home.actor.motion.elevation < AWNING_HEIGHT
		_awning.visible = not under_awning


func awning_revealed() -> bool:
	return is_instance_valid(_awning) and not _awning.visible


func _draw() -> void:
	draw_rect(ROOF_LOWER, Color("88839b"))
	for step: Dictionary in ROOF_STEPS:
		var bounds: Rect2 = step["bounds"]
		bounds.position.y -= float(step["height"])
		draw_rect(bounds, Color("9b90ab"))
		draw_rect(bounds.grow(-3.0), Color("c2b5cb"), false, 1.0)
	# The viewport bridge never draws a visible deck; ordinary supports do.
	draw_rect(STORE_APPROACH, Color("a6a0b5"))
	draw_rect(STORE, Color("9388a2"))
	draw_rect(Rect2(4770, 124, 26, 22), Color("ab9a8b"))
	draw_rect(Rect2(4812, 124, 26, 22), Color("8c7d91"))
	if door_solid():
		draw_rect(EYE_DOOR["bounds"], Color("6c607b"))
	# Fixed ordinary objects on the repair panel. No secret address or flags.
	draw_rect(AWNING, Color("8c819c"))
	draw_rect(Rect2(4520, 342, 84, 15), Color("d2c2a8"))
	Runes.draw_encoded(self, Runes.encode("TARGET_LOCATION"), Vector2(4523, 343), Color("66596b"), 0.36)
	draw_rect(Rect2(4520, 358, 84, 17), Color("bfb4a6"))
	draw_arc(Vector2(4529, 365), 5.0, 0.2, 4.7, 12, Color("736780"), 1.2)
	draw_string(ThemeDB.fallback_font, Vector2(4537, 371), Music.arrows(Music.PHRASES["M02"]),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("605b72"))
