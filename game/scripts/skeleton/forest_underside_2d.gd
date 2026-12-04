extends Node2D
## An outdoor forest branch. Both shores have a physical exit when the span retracts.

const Body = preload("res://scripts/skeleton/elevation_body_2d.gd")
const EntityBody = preload("res://scripts/skeleton/entity_body_2d.gd")
const Pair = preload("res://scripts/skeleton/wand_pair_2d.gd")
const APPROACH := Rect2(1769, -85, 86, 56)
const CLIFF_SEAM := {"bounds": Rect2(1775, -88, 20, 62), "height": 110.0, "layer": 2048,
	"feature_id": "UNDERSIDE_FOREST_CLIFF_SEAM"}
const SPAN := {"bounds": Rect2(1706, -78, 71, 43), "height": 0.0, "safe": false,
	"feature_id": "BRIDGE_UNDERSIDE_FOREST"}
const FOOTPRINT := Rect2(1706, -88, 89, 62)
const GLADE := Rect2(1617, -96, 99, 60)
const LOWER := Rect2(1630, -83, 207, 61)
const LOWER_RETURN := Rect2(1724, -33, 113, 73)
const LANDINGS := [
	{"bounds": GLADE, "height": 0.0},
	{"bounds": LOWER, "height": -30.0},
	{"bounds": LOWER_RETURN, "height": -30.0},
	{"bounds": Rect2(1788, 8, 38, 42), "height": -24.0, "walk_up": true},
	{"bounds": Rect2(1802, 8, 38, 42), "height": -18.0, "walk_up": true},
	{"bounds": Rect2(1816, 8, 38, 42), "height": -12.0, "walk_up": true},
	{"bounds": Rect2(1830, 8, 38, 42), "height": -6.0, "walk_up": true},
	{"bounds": Rect2(1844, 8, 38, 42), "height": 0.0, "walk_up": true},
]
const GLADE_EMOT := "F3_GLADE_EMOT"
const RESIDENT := {"id": GLADE_EMOT, "category": "emot", "label": "Тихий эмот",
	"material": "FABRIC", "point": Vector2(1652, -61), "size": 0.76, "speed": 0.55}

var home: Node
var open := false
var _seam: StaticBody2D
var _show_return := false


static func owns(point: Vector2) -> bool:
	return APPROACH.has_point(point) or GLADE.has_point(point) or LOWER.has_point(point) or LOWER_RETURN.has_point(point)


func mount(world: Node) -> void:
	home = world
	_seam = home._build_wall(CLIFF_SEAM, self)
	# The cliff face has no walkable top in this route.
	home._surfaces.pop_back()
	home._walls.append(CLIFF_SEAM)


func state() -> Vector2i:
	return Vector2i(int(open), int(_seam.collision_layer == 0))


func apply_state(next: Vector2i) -> void:
	if next == state():
		return
	open = next.x == 1
	if open:
		if not home._surfaces.has(SPAN):
			home._surfaces.append(SPAN)
	else:
		home._surfaces.erase(SPAN)
	if next.y == 1:
		home._walls.erase(CLIFF_SEAM)
		_seam.collision_layer = 0
	else:
		if not home._walls.has(CLIFF_SEAM):
			home._walls.append(CLIFF_SEAM)
		_seam.collision_layer = CLIFF_SEAM["layer"]
	queue_redraw()


func sync() -> void:
	var actor := home.actor as Body
	var available := _outside(home.wand_pair, actor.position)
	var on_lower_path := LOWER.has_point(actor.position) or LOWER_RETURN.has_point(actor.position)
	var returning := GLADE.has_point(actor.position) or (on_lower_path and actor.motion.elevation < -0.5)
	if returning != _show_return:
		_show_return = returning
		queue_redraw()
	var hold_seam := false
	if not available and _seam.collision_layer == 0:
		for identity in home.entities.list_ids():
			var body := home.entities.get_entity(identity) as EntityBody
			if body != null and not (body.stowed or body.vortex_captured) \
					and _overlaps_seam(body.position, body.motion.elevation, body.foot_radius()):
				hold_seam = true
				break
	apply_state(Vector2i(int(available), int(available or hold_seam)))


func stage_save(pair: Pair, point: Vector2, states: Array) -> void:
	var available := _outside(pair, point)
	var hold_seam := false
	if not available:
		for entry in states:
			if not entry is Dictionary:
				continue
			var xy: Variant = entry.get("position")
			var motion: Variant = entry.get("motion")
			var movement: Variant = entry.get("movement")
			if not xy is Array or xy.size() != 2 or not motion is Dictionary or not movement is Dictionary:
				continue
			var height: Variant = motion.get("elevation")
			var size: Variant = movement.get("size")
			if not _number(xy[0]) or not _number(xy[1]) or not _number(height) or not _number(size):
				continue
			var potion: Variant = entry.get("alchemy_size", {})
			var mode := str(potion.get("mode", "")) if potion is Dictionary else ""
			var titan: Variant = entry.get("alchemy_titan", 0.0)
			if _number(titan) and float(titan) > 0.0:
				mode = "TITAN"
			var radius := Body.FOOT_RADIUS * EntityBody._potion_body_size(mode, clampf(float(size), 0.5, 2.0))
			if _overlaps_seam(Vector2(float(xy[0]), float(xy[1])), float(height), radius):
				hold_seam = true
				break
	apply_state(Vector2i(int(available), int(available or hold_seam)))


static func _outside(pair: Pair, point: Vector2) -> bool:
	return pair.outside_all_on_plane(point) and pair.clear_rectangle_on_plane(FOOTPRINT)


static func _overlaps_seam(point: Vector2, height: float, radius: float) -> bool:
	var bounds: Rect2 = CLIFF_SEAM["bounds"]
	return height < float(CLIFF_SEAM["height"]) and bounds.grow(radius).has_point(point)


static func _number(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value))


func _draw() -> void:
	if open or _show_return:
		for ledge: Dictionary in LANDINGS:
			var shape: Rect2 = ledge["bounds"]
			shape.position.y -= float(ledge["height"])
			draw_rect(shape, Color("50655b") if ledge["height"] < 0.0 else Color("749171"))
		draw_rect(GLADE.grow(-6.0), Color("9caf80"), false, 1.0)
	if open:
		draw_rect(SPAN["bounds"], Color("537c97"))
		draw_line(Vector2(1706, -56), Vector2(1795, -56), Color("8ac3ce"), 1.5, true)
	_draw_cliff()


func _draw_cliff() -> void:
	var face := Color("777a73")
	var strata := Color("8f9383")
	draw_colored_polygon(PackedVector2Array([Vector2(1729, -126), Vector2(1756, -153),
		Vector2(1777, -149), Vector2(1794, -123), Vector2(1816, -110), Vector2(1813, -79),
		Vector2(1798, -67), Vector2(1772, -72), Vector2(1754, -64), Vector2(1735, -79)]), face)
	draw_colored_polygon(PackedVector2Array([Vector2(1734, -44), Vector2(1750, -49),
		Vector2(1774, -46), Vector2(1799, -50), Vector2(1817, -32), Vector2(1812, -15),
		Vector2(1790, -9), Vector2(1766, -14), Vector2(1740, -9)]), face)
	if open:
		draw_polyline(PackedVector2Array([Vector2(1748, -66), Vector2(1774, -72),
			Vector2(1798, -67), Vector2(1810, -78)]), Color("89b9c9"), 1.7, true)
		draw_polyline(PackedVector2Array([Vector2(1748, -48), Vector2(1774, -46),
			Vector2(1799, -50), Vector2(1813, -36)]), Color("89b9c9"), 1.7, true)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(1735, -82), Vector2(1774, -91),
			Vector2(1809, -83), Vector2(1815, -62), Vector2(1811, -35), Vector2(1774, -29),
			Vector2(1736, -34)]), face)
	draw_polyline(PackedVector2Array([Vector2(1738, -105), Vector2(1760, -112), Vector2(1787, -104),
		Vector2(1810, -94)]), strata, 1.5, true)
	draw_polyline(PackedVector2Array([Vector2(1745, -23), Vector2(1774, -21), Vector2(1796, -25),
		Vector2(1812, -20)]), strata, 1.5, true)
