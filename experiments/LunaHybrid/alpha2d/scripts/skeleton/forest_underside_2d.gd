extends "res://alpha2d/scripts/skeleton/projection_passage_2d.gd"
## An outdoor forest branch. Both shores have a physical exit when the span retracts.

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

var _show_return := false


static func owns(point: Vector2) -> bool:
	return APPROACH.has_point(point) or GLADE.has_point(point) or LOWER.has_point(point) or LOWER_RETURN.has_point(point)


func mount(world: Node) -> void:
	mount_passage(world, CLIFF_SEAM, FOOTPRINT, SPAN)


func sync() -> void:
	super.sync()
	var actor := home.actor as Body
	var on_lower_path := LOWER.has_point(actor.position) or LOWER_RETURN.has_point(actor.position)
	var returning := GLADE.has_point(actor.position) or (on_lower_path and actor.motion.elevation < -0.5)
	if returning != _show_return:
		_show_return = returning
		queue_redraw()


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
