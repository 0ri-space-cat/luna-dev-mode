extends RefCounted
## Continuous P9-03 graybox. Flat dry paths run above the ravine and creek bed.

const LOCATION_ID := "ET_MEADOWS_MAIN"
const WEST_BOUNDARY := 1200.0
const M0 := Rect2(1140, 244, 264, 305)
const M1_BANK := Rect2(1330, 218, 200, 222)
const M2 := Rect2(1616, 206, 335, 277)
const SOUTH_TURN := Rect2(1232, 491, 212, 133)
const DRY_TRAIL := Rect2(1370, 565, 638, 134)
const M3 := Rect2(1840, 416, 168, 240)
# Provisional physical geography: two ordinary, dry meadow clearings.
# No new address, collectible, secret gate, puzzle or objective.
const QUIET_NORTH := Rect2(1210, 24, 185, 270)
# Keep the south meadow west of the mountain road and out of Mia's cave.
const QUIET_SOUTH := Rect2(1220, 600, 245, 430)
const QUIET_EAST := Rect2(1600, 625, 365, 155)
const QUIET_DECKS := [QUIET_NORTH, QUIET_SOUTH, QUIET_EAST]
const DECKS := [M0, M1_BANK, M2, SOUTH_TURN, DRY_TRAIL, M3, QUIET_NORTH, QUIET_SOUTH, QUIET_EAST]
const QUIET_FAUNA := {
	"M_QUIET_FOX_N": {"category": "fox", "label": "Лисичка", "point": Vector2(1290, 115), "size": 0.7, "speed": 0.9},
	"M_QUIET_TURTLE_N": {"category": "turtle", "label": "Черепашка", "point": Vector2(1330, 190), "size": 0.8, "speed": 0.4},
	"M_QUIET_FOX_S": {"category": "fox", "label": "Лисичка", "point": Vector2(1310, 820), "size": 1.0, "speed": 1.1},
	"M_QUIET_TURTLE_S": {"category": "turtle", "label": "Черепашка", "point": Vector2(1390, 890), "size": 1.1, "speed": 0.5},
}
const CREEK := Rect2(1530, 184, 86, 325)
const CREEK_BED := -112.0
const ICE_BOUNDS := Rect2(1517, 312, 112, 78)
const ICE_SURFACE := {"bounds": ICE_BOUNDS, "height": 0.0, "safe": false}
const ICE_SECONDS := 7.0
const FREEZE_REACH := 62.0
const FOX_ID := "MEADOWS_FOX"
const TROLLIK_ID := "MEADOWS_TROLLIK"
const PLANK_ID := "MEADOWS_PLANK"
const PLANK_START := Vector2(1435, 410)
const PLANK_SIZE := Vector2(124, 42)
const PLANK_BANK_OVERLAP := 8.0
const CAMP_SPOT := Vector2(1290, 495)
const TREE_ID := "FG_MEADOWS_GREAT_TREE"
const TREE_REAR := Rect2(1680, 207, 183, 85)
const TREE_ROOT_APPROACH := Rect2(1740, 270, 60, 53)


static func plank_support(point: Vector2, scale_factor: float) -> Dictionary:
	var size := PLANK_SIZE * scale_factor
	var bounds := Rect2(point - size / 2.0, size)
	if not CREEK.has_point(point):
		return {}
	var left := CREEK.position.x - PLANK_BANK_OVERLAP
	var right := CREEK.end.x + PLANK_BANK_OVERLAP
	if bounds.position.x > left or bounds.end.x < right:
		return {}
	if not M1_BANK.has_point(Vector2(left, bounds.position.y)) \
			or not M1_BANK.has_point(Vector2(left, bounds.end.y)) \
			or not M2.has_point(Vector2(right, bounds.position.y)) \
			or not M2.has_point(Vector2(right, bounds.end.y)):
		return {}
	return {"bounds": bounds, "height": 0.0, "safe": false}


static func draw_on(canvas: Node2D, frozen: bool) -> void:
	canvas.draw_rect(CREEK, Color("487d92"))
	for y in range(216, 500, 26):
		canvas.draw_line(Vector2(1542, y), Vector2(1604, y + 11), Color("639bae"), 1.5)
	if frozen:
		canvas.draw_rect(ICE_BOUNDS, Color("a9dbdf"))
		canvas.draw_rect(ICE_BOUNDS, Color("d2eff1"), false, 2.0)
	var font := ThemeDB.fallback_font
	canvas.draw_string(font, Vector2(1224, 329), "Перепутье")
	canvas.draw_string(font, Vector2(1420, 300), "Ручей")
	canvas.draw_string(font, Vector2(1694, 270), "Большая поляна")
	canvas.draw_string(font, Vector2(1870, 597), "Высокий край")
	canvas.draw_circle(Vector2(1770, 300), 33.0, Color("779080"))
	canvas.draw_rect(Rect2(1925, 543, 38, 17), Color("9a8a87"))
	canvas.draw_circle(CAMP_SPOT, 18.0, Color("6a574a"))
	canvas.draw_circle(CAMP_SPOT, 9.0, Color("f4ad62"))
	canvas.draw_circle(CAMP_SPOT + Vector2(0, -3), 4.0, Color("ffe2a0"))
	canvas.draw_rect(Rect2(CAMP_SPOT + Vector2(20, -9), Vector2(30, 18)), Color("d0afbc"))


# Ordinary occlusion around the existing roots. Physical walls and the single
# Camera remain in Mountain.ROOT_WALLS / TREE_POCKET; no new geometry or item.
static func tree_revealed(point: Vector2, height: float) -> bool:
	return absf(height) <= 6.0 and (TREE_REAR.has_point(point) or TREE_ROOT_APPROACH.has_point(point))


static func create_great_tree() -> Node2D:
	var tree := Node2D.new()
	tree.name = TREE_ID
	tree.z_index = 40
	var trunk := Polygon2D.new()
	trunk.color = Color("7c7165")
	trunk.polygon = PackedVector2Array([Vector2(1747, 217), Vector2(1793, 217),
		Vector2(1797, 288), Vector2(1816, 307), Vector2(1795, 313),
		Vector2(1770, 294), Vector2(1745, 313), Vector2(1724, 307), Vector2(1743, 281)])
	tree.add_child(trunk)
	for crown: Rect2 in [Rect2(1688, 159, 100, 92), Rect2(1740, 144, 106, 105), Rect2(1778, 184, 82, 77)]:
		var leaf := Polygon2D.new()
		var points := PackedVector2Array()
		for index in 12:
			var angle := TAU * float(index) / 12.0
			points.append(crown.get_center() + Vector2(cos(angle), sin(angle)) * crown.size * 0.5)
		leaf.polygon = points
		leaf.color = Color("779680")
		tree.add_child(leaf)
	return tree
