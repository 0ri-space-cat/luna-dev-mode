extends "res://alpha2d/scripts/skeleton/projection_passage_2d.gd"
## C7 service foundation. Independent of ordinary city foreground and camera routes.

const City = preload("res://alpha2d/scripts/skeleton/luma_city_layout.gd")
const APPROACH := Rect2(4955, 720, 90, 62)
const FOUNDATION := {"bounds": Rect2(4954, 763, 92, 16), "height": 110.0, "layer": 131072,
	"feature_id": "UNDERSIDE_LUMA_FOUNDATION"}
const NICHE := Rect2(4955, 777, 90, 87)
const DOOR := {"bounds": Rect2(4954, 860, 92, 12), "height": 110.0, "layer": 262144,
	"feature_id": "DOOR_UNDERSIDE_LUMA"}
const BALCONY := Rect2(4955, 870, 103, 63)
const BRIDGE := {"bounds": Rect2(4972, 931, 56, 48), "height": 0.0, "safe": false,
	"feature_id": "BRIDGE_UNDERSIDE_LUMA"}
const SHELF := Rect2(4955, 975, 103, 62)
const LOWER := Rect2(4958, 901, 131, 133)
const RISE := [
	{"bounds": Rect2(5043, 954, 44, 38), "height": -18.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(5043, 942, 44, 38), "height": -12.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(5043, 930, 44, 38), "height": -6.0, "walk_up": true, "draw_default": false},
	{"bounds": Rect2(5043, 918, 44, 38), "height": 0.0, "walk_up": true, "draw_default": false},
]
const DECKS := [APPROACH, NICHE, BALCONY, SHELF]
const OUTSIDE := [Vector2(5000, 839), Vector2(5021, 836)]
const INSIDE := [Vector2(5000, 892), Vector2(5021, 895)]

var _retreat_visible := false


static func owns(point: Vector2) -> bool:
	return LOWER.has_point(point) or DECKS.any(func(bounds: Rect2): return bounds.has_point(point))


static func beyond_threshold(point: Vector2) -> bool:
	return BALCONY.has_point(point) or LOWER.has_point(point) or SHELF.has_point(point)


func mount(world: Node) -> void:
	var wall: Rect2 = FOUNDATION["bounds"]
	var span: Rect2 = BRIDGE["bounds"]
	mount_passage(world, FOUNDATION, wall.merge(span), BRIDGE)
	mount_wall(DOOR)


func retreat_from(point: Vector2) -> bool:
	return NICHE.has_point(point) or beyond_threshold(point)


func sync() -> void:
	super.sync()
	var returning := retreat_from(home.actor.position)
	if returning != _retreat_visible:
		_retreat_visible = returning
		queue_redraw()


func action() -> String:
	return threshold_action(DOOR, Vector2(5000, 866), NICHE, BALCONY,
		"Пройти через служебную дверь", "Вернуться к фундаменту")


func interact() -> bool:
	if action().is_empty():
		return false
	return cross_threshold(City.CITY_ID, OUTSIDE if BALCONY.has_point(home.actor.position) else INSIDE)


func _draw() -> void:
	var stone := Color("80768f")
	draw_rect(APPROACH, Color("a6a0b5"))
	draw_rect(Rect2(4947, 753, 18, 30), stone)
	draw_rect(Rect2(5035, 753, 18, 30), stone)
	if open or _retreat_visible:
		draw_rect(NICHE, Color("8395aa"))
		draw_rect(LOWER, Color("526580"))
		draw_rect(BALCONY, Color("8799b1"))
		draw_rect(SHELF, Color("91a3ba"))
		for step: Dictionary in RISE:
			draw_rect(step["bounds"], Color("788da6"))
		draw_rect(Rect2(4988, 858, 24, 15), Color("8bb7cf"))
	if open:
		draw_rect(BRIDGE["bounds"], Color("6d99b2"))
		draw_line(Vector2(5000, 931), Vector2(5000, 979), Color("add1e1"), 1.4, true)
	if not open and not _retreat_visible:
		draw_rect(FOUNDATION["bounds"], stone)
