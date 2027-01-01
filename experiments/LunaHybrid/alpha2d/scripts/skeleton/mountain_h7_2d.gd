extends "res://alpha2d/scripts/skeleton/projection_passage_2d.gd"
## Two separate branches of H7 above an ordinary H3 approach.

const Mountain = preload("res://alpha2d/scripts/skeleton/mountain_layout.gd")
const Gaze = preload("res://alpha2d/scripts/runtime2d/observation_body_2d.gd")
const Runes = preload("res://alpha2d/scripts/runtime2d/latin_runes_2d.gd")
const STONE_ARCH_ID := "FG_MOUNTAIN_STONE_ARCH"
const OVERLOOK_PATH := Rect2(1701, 1488, 60, 54)
const OVERLOOK := Rect2(1685, 1434, 92, 70)
const APPROACH := Rect2(1812, 1825, 90, 55)
const CLIFF := {"bounds": Rect2(1811, 1854, 92, 16), "height": 110.0, "layer": 16384,
	"feature_id": "UNDERSIDE_MOUNTAIN_CLIFF_SEAM"}
const NICHE := Rect2(1812, 1868, 90, 81)
const DOOR := {"bounds": Rect2(1811, 1945, 93, 13), "height": 110.0, "layer": 32768,
	"feature_id": "DOOR_UNDERSIDE_MOUNTAIN"}
const BALCONY := Rect2(1812, 1956, 103, 62)
const SKY_BRIDGE := {"bounds": Rect2(1828, 2016, 56, 49), "height": 0.0, "safe": false,
	"feature_id": "BRIDGE_UNDERSIDE_SKY"}
const SHELF := Rect2(1812, 2060, 103, 62)
const LOWER := Rect2(1818, 1984, 117, 131)
const RISE := [
	{"bounds": Rect2(1890, 2011, 43, 38), "height": -18.0, "walk_up": true},
	{"bounds": Rect2(1890, 1999, 43, 38), "height": -12.0, "walk_up": true},
	{"bounds": Rect2(1890, 1987, 43, 38), "height": -6.0, "walk_up": true},
	{"bounds": Rect2(1890, 1975, 43, 38), "height": 0.0, "walk_up": true},
]
const OUTSIDE := [Vector2(1855, 1926), Vector2(1881, 1921)]
const INSIDE := [Vector2(1855, 1978), Vector2(1881, 1976)]

const WIND_APPROACH := Rect2(1753, 1714, 68, 60)
const WIND_LANDING := Rect2(1648, 1717, 73, 64)
const WIND_BRIDGE := {"bounds": Rect2(1717, 1728, 44, 34), "height": 0.0, "safe": false,
	"feature_id": "BRIDGE_II_SKY_WIND"}
const EYE_DOOR := {"bounds": Rect2(1726, 1725, 10, 40), "height": 94.0, "layer": 65536,
	"feature_id": "DOOR_EYES_CLOSED_MOUNTAIN"}
const WIND_LOWER := Rect2(1651, 1730, 156, 88)
const WIND_RISE := [
	{"bounds": Rect2(1750, 1773, 42, 45), "height": -18.0, "walk_up": true},
	{"bounds": Rect2(1762, 1773, 42, 45), "height": -12.0, "walk_up": true},
	{"bounds": Rect2(1774, 1773, 42, 45), "height": -6.0, "walk_up": true},
	{"bounds": Rect2(1786, 1773, 42, 45), "height": 0.0, "walk_up": true},
]
const DECKS := [APPROACH, NICHE, BALCONY, SHELF, WIND_APPROACH, WIND_LANDING]

var _eye_door: StaticBody2D
var _arch_cover: Polygon2D
var _retreat_visible := false


static func owns(point: Vector2) -> bool:
	return WIND_LOWER.has_point(point) or LOWER.has_point(point) \
		or DECKS.any(func(bounds: Rect2): return bounds.has_point(point))


static func beyond_threshold(point: Vector2) -> bool:
	return BALCONY.has_point(point) or LOWER.has_point(point) or SHELF.has_point(point)


static func on_overlook(point: Vector2) -> bool:
	return OVERLOOK_PATH.has_point(point) or OVERLOOK.has_point(point)


func mount(world: Node) -> void:
	var span: Rect2 = SKY_BRIDGE["bounds"]
	var wall: Rect2 = CLIFF["bounds"]
	mount_passage(world, CLIFF, wall.merge(span), SKY_BRIDGE)
	mount_wall(DOOR)
	_eye_door = mount_wall(EYE_DOOR)
	_arch_cover = Polygon2D.new()
	_arch_cover.name = STONE_ARCH_ID
	_arch_cover.z_index = 4
	_arch_cover.color = Color("777788")
	_arch_cover.polygon = PackedVector2Array([Vector2(1680, 1488), Vector2(1685, 1439),
		Vector2(1704, 1419), Vector2(1740, 1414), Vector2(1779, 1434), Vector2(1783, 1485),
		Vector2(1757, 1504), Vector2(1702, 1504)])
	add_child(_arch_cover)


func retreat_from(point: Vector2) -> bool:
	return NICHE.has_point(point) or beyond_threshold(point)


func sync() -> void:
	super.sync()
	var actor := home.actor as Body
	var cover := not OVERLOOK.has_point(actor.position) or actor.motion.elevation > 20.0
	if _arch_cover.visible != cover:
		_arch_cover.visible = cover
		queue_redraw()
	var returning := retreat_from(home.actor.position)
	if returning != _retreat_visible:
		_retreat_visible = returning
		queue_redraw()


func gaze_state() -> Vector2i:
	return Vector2i(int(home._surfaces.has(WIND_BRIDGE)), int(_eye_door.collision_layer != 0))


func apply_gaze_state(next: Vector2i) -> void:
	if gaze_state() == next:
		return
	if next.x == 1:
		if not home._surfaces.has(WIND_BRIDGE):
			home._surfaces.append(WIND_BRIDGE)
	else:
		home._surfaces.erase(WIND_BRIDGE)
	if next.y == 1:
		if not home._walls.has(EYE_DOOR):
			home._walls.append(EYE_DOOR)
		_eye_door.collision_layer = EYE_DOOR["layer"]
	else:
		home._walls.erase(EYE_DOOR)
		_eye_door.collision_layer = 0
	queue_redraw()


func sync_gaze() -> void:
	var span: Rect2 = WIND_BRIDGE["bounds"]
	var observation: Dictionary = home.crystal_observer.evaluate(home.actor, null, span.get_center())
	var supported := Gaze.solid_for(Gaze.WHEN_UNOBSERVED, Gaze.LUNA, observation)
	var close: bool = home.crystal_observer.luna_eyes_open
	if close and _eye_door.collision_layer == 0:
		var bounds: Rect2 = EYE_DOOR["bounds"]
		for identity in home.entities.list_ids():
			var body := home.entities.get_entity(identity) as EntityBody
			if body != null and not body.stowed and body.motion.elevation < float(EYE_DOOR["height"]) \
					and bounds.grow(body.foot_radius()).has_point(body.position):
				close = false
				break
	apply_gaze_state(Vector2i(int(supported), int(close)))


func action() -> String:
	return threshold_action(DOOR, Vector2(1855, 1952), NICHE, BALCONY,
		"Пройти к обратной стороне острова", "Вернуться в скальный проход")


func interact() -> bool:
	if action().is_empty():
		return false
	return cross_threshold(Mountain.SKY, OUTSIDE if BALCONY.has_point(home.actor.position) else INSIDE)


func _draw() -> void:
	draw_rect(OVERLOOK_PATH, Color("8f8a99"))
	if not _arch_cover.visible:
		draw_rect(OVERLOOK, Color("9298ad"))
		draw_arc(Vector2(1710, 1454), 13.0, PI, TAU, 16, Color("c4c3d1"), 1.2, true)
		draw_line(Vector2(1695, 1454), Vector2(1728, 1454), Color("c4c3d1"), 1.3)
		draw_rect(Rect2(1706, 1466, 65, 23), Color("a4a090"))
		Runes.draw_encoded(self, Runes.encode("THE FRAME"), Vector2(1710, 1468), Color("605b66"), 0.32)
		Runes.draw_encoded(self, Runes.encode("MISSES THINGS"), Vector2(1710, 1478), Color("605b66"), 0.32)
	draw_rect(APPROACH, Color("8f8a99"))
	draw_rect(WIND_APPROACH, Color("97919b"))
	draw_rect(WIND_LOWER, Color("565c78"))
	draw_rect(WIND_LANDING, Color("9293ab"))
	for step: Dictionary in WIND_RISE:
		var bounds: Rect2 = step["bounds"]
		draw_rect(bounds, Color("797e96"))
	if _eye_door.collision_layer != 0:
		draw_rect(EYE_DOOR["bounds"], Color("797a90"))
	if open or _retreat_visible:
		draw_rect(NICHE, Color("8e97a5"))
		draw_rect(LOWER, Color("566881"))
		draw_rect(BALCONY, Color("8595ae"))
		draw_rect(SHELF, Color("a0acc3"))
		for step: Dictionary in RISE:
			draw_rect(step["bounds"], Color("788da6"))
		draw_rect(Rect2(1844, 1943, 23, 16), Color("84b3c8"))
	if open:
		draw_rect(SKY_BRIDGE["bounds"], Color("6d99b2"))
		draw_line(Vector2(1856, 2016), Vector2(1856, 2063), Color("add1e1"), 1.4, true)
	var rock := Color("777788")
	draw_colored_polygon(PackedVector2Array([Vector2(1796, 1848), Vector2(1808, 1829),
		Vector2(1830, 1823), Vector2(1835, 1873), Vector2(1803, 1884)]), rock)
	draw_colored_polygon(PackedVector2Array([Vector2(1876, 1825), Vector2(1908, 1834),
		Vector2(1920, 1867), Vector2(1876, 1877)]), rock)
	if not open and not _retreat_visible:
		draw_colored_polygon(PackedVector2Array([Vector2(1818, 1837), Vector2(1877, 1820),
			Vector2(1900, 1843), Vector2(1876, 1874), Vector2(1821, 1878)]), rock)
