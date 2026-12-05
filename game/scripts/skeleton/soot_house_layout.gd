extends RefCounted
## F3a: ordinary optional forest interior. Temporary graybox, same forest ID.
const LEGACY_ROOM := Rect2(1700, -665, 340, 315)
const RELOCATION := Vector2(0, -64)
# Extend only into previously unused northern space: all old floor
# positions and safe anchors stay valid, including the former wall top.
const PREVIOUS_ROOM := Rect2(1700, -729, 340, 315)
const ROOM := Rect2(1700, -860, 340, 446)
const FLOOR := Rect2(1700, -860, 340, 481)
const NORTH_LINTEL := {"bounds": Rect2(1689, -740, 362, 34), "height": 96.0, "safe": false}
const FURNITURE := [
	{"bounds": Rect2(1825, -815, 70, 36), "height": 54.0, "layer": 2},
	{"bounds": Rect2(1930, -822, 48, 32), "height": 40.0, "layer": 2},
]
const REST_POINTS := [Vector2(1860, -835), Vector2(1954, -835)]
# Preserve the old exterior support; the former south wall is now open ground.
const PORCH := Rect2(1700, -414, 340, 99)
const ENTRY := Vector2(1870, -414)
const APPROACH := Vector2(1870, -300)
const CENTER := Vector2(1870, -554)
const GIFT_ID := "F3A_SOOT_TREAT"
const HOUSE_IDS := ["F3A_SOOT_01","F3A_SOOT_02","F3A_SOOT_03","F3A_SOOT_04","F3A_SOOT_05","F3A_SOOT_06","F3A_SOOT_07","F3A_SOOT_08","F3A_SOOT_09","F3A_SOOT_10","F3A_SOOT_11","F3A_SOOT_12","F3A_SOOT_13","F3A_SOOT_14","F3A_SOOT_15","F3A_SOOT_16","F3A_SOOT_17","F3A_SOOT_18"]
const OUTSIDE_IDS := ["C1_SOOT_A","C1_SOOT_B"]
const IDS := ["F3A_SOOT_01","F3A_SOOT_02","F3A_SOOT_03","F3A_SOOT_04","F3A_SOOT_05","F3A_SOOT_06","F3A_SOOT_07","F3A_SOOT_08","F3A_SOOT_09","F3A_SOOT_10","F3A_SOOT_11","F3A_SOOT_12","F3A_SOOT_13","F3A_SOOT_14","F3A_SOOT_15","F3A_SOOT_16","F3A_SOOT_17","F3A_SOOT_18","C1_SOOT_A","C1_SOOT_B"]
const WALLS := [
	{"bounds": Rect2(1700, -860, 340, 12), "height": 96.0, "layer": 2},
	{"bounds": Rect2(1700, -860, 12, 446), "height": 96.0, "layer": 2},
	{"bounds": Rect2(2028, -860, 12, 446), "height": 96.0, "layer": 2},
	# A broad ordinary opening under the retained old lintel.
	{"bounds": Rect2(1700, -729, 80, 12), "height": 96.0, "layer": 2},
	{"bounds": Rect2(1960, -729, 80, 12), "height": 96.0, "layer": 2},
	FURNITURE[0], FURNITURE[1],
	{"bounds": Rect2(1700, -420, 130, 12), "height": 96.0, "layer": 2},
	{"bounds": Rect2(1920, -420, 120, 12), "height": 96.0, "layer": 2},
]
const BIRTHS := {
	"F3A_SOOT_01": Vector2(1740, -689),
	"F3A_SOOT_02": Vector2(1780, -689),
	"F3A_SOOT_03": Vector2(1820, -689),
	"F3A_SOOT_04": Vector2(1860, -689),
	"F3A_SOOT_05": Vector2(1900, -689),
	"F3A_SOOT_06": Vector2(1940, -689),
	"F3A_SOOT_07": Vector2(1980, -689),
	"F3A_SOOT_08": Vector2(1740, -644),
	"F3A_SOOT_09": Vector2(1740, -599),
	"F3A_SOOT_10": Vector2(1740, -554),
	"F3A_SOOT_11": Vector2(1740, -509),
	"F3A_SOOT_12": Vector2(1740, -464),
	"F3A_SOOT_13": Vector2(2000, -644),
	"F3A_SOOT_14": Vector2(2000, -599),
	"F3A_SOOT_15": Vector2(2000, -554),
	"F3A_SOOT_16": Vector2(2000, -509),
	"F3A_SOOT_17": Vector2(2000, -464),
	"F3A_SOOT_18": Vector2(1970, -454),
	"C1_SOOT_A": Vector2(5375, 565),
	"C1_SOOT_B": Vector2(5412, 565),
}


# Bounded local visibility graph for a body walking around the actual
# furnishing rectangles. No special passage, teleport or saved AI flag.
# Ordinary old-house and exterior movement keep their previous steering.
static func route_step(origin: Vector2, target: Vector2, radius: float, height: float) -> Vector2:
	if not ROOM.has_point(origin) or not ROOM.has_point(target) or minf(origin.y, target.y) >= -717.0:
		return target
	if _clear_route_segment(origin, target, radius, height):
		return target
	var points: Array[Vector2] = [origin, target, Vector2(1870, -695), Vector2(1870, -751)]
	for solid: Dictionary in FURNITURE:
		var around: Rect2 = (solid["bounds"] as Rect2).grow(radius + 9.0)
		points.append_array([around.position, Vector2(around.end.x, around.position.y),
			around.end, Vector2(around.position.x, around.end.y)])
	var graph := AStar2D.new()
	for i in points.size():
		var point := points[i]
		if i >= 2 and (point.distance_to(origin) <= 3.2 or not _clear_route_segment(point, point, radius, height)):
			continue
		graph.add_point(i, point)
		for j in i:
			if graph.has_point(j) and _clear_route_segment(points[j], point, radius, height):
				graph.connect_points(j, i)
	var path := graph.get_point_path(0, 1)
	return path[1] if path.size() >= 2 else Vector2.INF


static func _clear_route_segment(origin: Vector2, target: Vector2, radius: float, height: float) -> bool:
	if not ROOM.has_point(origin) or not ROOM.has_point(target):
		return false
	for solid: Dictionary in WALLS:
		if height >= float(solid["height"]):
			continue
		var bounds: Rect2 = (solid["bounds"] as Rect2).grow(radius + 0.5)
		if bounds.has_point(origin) or bounds.has_point(target):
			return false
		if origin.is_equal_approx(target):
			continue
		var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y),
			bounds.end, Vector2(bounds.position.x, bounds.end.y)]
		for i in 4:
			if Geometry2D.segment_intersects_segment(origin, target, corners[i], corners[(i + 1) % 4]) != null:
				return false
	return true


static func draw_on(canvas: Node2D) -> void:
	canvas.draw_rect(ROOM, Color("75665f"))
	canvas.draw_rect(ROOM.grow(-14.0), Color("9a8370"))
	for y in range(-833, -419, 26):
		canvas.draw_line(Vector2(1715, y), Vector2(2025, y), Color("887364"), 1.0)
	for wall in WALLS:
		canvas.draw_rect(wall["bounds"], Color("544954"))
	canvas.draw_rect(Rect2(1830, -420, 90, 12), Color("aa9077"))
	# Temporary solid silhouettes; production art remains separate.
	for solid: Dictionary in FURNITURE:
		var bounds: Rect2 = solid["bounds"]
		canvas.draw_rect(bounds, Color("57413c"))
		canvas.draw_rect(bounds.grow(-3.0), Color("806252"))
		canvas.draw_line(bounds.position + Vector2(3, 5), Vector2(bounds.end.x - 3, bounds.position.y + 5),
			Color("b09170"), 2.0)
	for identity in IDS:
		canvas.draw_circle(BIRTHS[identity], 19.0, Color(0.13, 0.10, 0.18, 0.22))
	# Ordinary exterior cue; no map marker or secret prompt.
	canvas.draw_rect(Rect2(1820, -392, 100, 8), Color("7e6555"))
