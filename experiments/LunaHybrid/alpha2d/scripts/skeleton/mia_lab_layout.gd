extends RefCounted
## W2 open laboratory and one continuous natural cave. No required quest gate.
const APPROACH := Rect2(2100, 505, 150, 45)
const TRAIL := Rect2(2100, 525, 80, 215)
const LAB := Rect2(2010, 710, 170, 145)
const STATION := Vector2(2090, 775)
const LOWER := Rect2(1920, 800, 190, 145)
const SHALLOW := Rect2(1860, 825, 60, 90)
const DEEP := Rect2(1780, 825, 80, 90)
const FAR_BANK := Rect2(1650, 800, 130, 145)
const DRY_SIDE := Rect2(2040, 825, 75, 120)
const EAST_STEP_1 := Rect2(2040, 925, 70, 70)
const EAST_STEP_2 := Rect2(2040, 980, 70, 70)
const WEST_STEP_1 := Rect2(1690, 925, 70, 70)
const WEST_STEP_2 := Rect2(1690, 980, 70, 70)
const UPPER := Rect2(1660, 1035, 450, 90)
const NICHE := Rect2(1650, 1090, 145, 110)
const UPPER_VIEW := Vector2(1875, 1080)
# Existing dry niche: a short polished rock edge, with walkable routes around both ends.
const NICHE_WALL := {"bounds": Rect2(1740, 1115, 12, 45), "height": 92.0, "layer": 2, "reflects_projectiles": true, "phantom_permeable": true}
const NICHE_CRYSTAL := Vector2(1690, 1140)
const NICHE_LIGHT_REACH := 95.0
const LOWER_ENTRY := Vector2(1980, 865)
const FERN_ID := "FG_WATERFALL_HANGING_FERN"
const FERN_NOTE := Vector2(1663, 1170)
const Runes = preload("res://alpha2d/scripts/runtime2d/latin_runes_2d.gd")


static func grass_support(point: Vector2) -> Dictionary:
	# The same finite temporary bridge spans the existing cave water only
	# where both natural banks support it. No new land or safe anchor.
	if point.x < DEEP.position.x - 24.0 or point.x > SHALLOW.end.x + 24.0:
		return {}
	var bounds := Rect2(Vector2(DEEP.position.x - 10.0, point.y - 21.0), Vector2(SHALLOW.end.x - DEEP.position.x + 20.0, 42.0))
	if bounds.position.y < SHALLOW.position.y + 4.0 or bounds.end.y > SHALLOW.end.y - 4.0:
		return {}
	if not FAR_BANK.encloses(Rect2(bounds.position, Vector2(10.0, 42.0))) or not LOWER.encloses(Rect2(Vector2(SHALLOW.end.x, bounds.position.y), Vector2(10.0, 42.0))):
		return {}
	return {"bounds": bounds, "height": 0.0, "safe": false}
const DECKS := [APPROACH, TRAIL, LAB, LOWER, FAR_BANK, DRY_SIDE]
const ELEVATED := [
	{"bounds": EAST_STEP_1, "height": 6.0, "walk_up": true},
	{"bounds": EAST_STEP_2, "height": 12.0, "walk_up": true},
	{"bounds": WEST_STEP_1, "height": 6.0, "walk_up": true},
	{"bounds": WEST_STEP_2, "height": 12.0, "walk_up": true},
	{"bounds": UPPER, "height": 18.0, "walk_up": true},
	{"bounds": NICHE, "height": 18.0},
]
const WATER_BODY := &"MIA_CAVE_POOL"
const SHALLOW_FLOOR := {"bounds": SHALLOW, "height": -4.0, "safe": false}
const WATER := [
	SHALLOW_FLOOR,
	{"bounds": DEEP, "height": -24.0, "safe": false},
]


static func contains(point: Vector2) -> bool:
	for deck in DECKS:
		if deck.has_point(point):
			return true
	for surface in ELEVATED + WATER:
		if surface["bounds"].has_point(point):
			return true
	return false


# A foreground silhouette, not a physical wall or an extra secret address.
static func fern_revealed(point: Vector2, height: float) -> bool:
	return NICHE.has_point(point) and point.x < 1734.0 and point.y >= 1100.0 and height >= 17.5


static func create_fern() -> Node2D:
	var fern := Node2D.new()
	fern.name = FERN_ID
	fern.z_index = 40
	var base := Vector2(1653, 1098)
	for index in range(7):
		var leaf := Polygon2D.new()
		var end := Vector2(1715 + float(index % 2) * 23.0, 1114 + float(index) * 11.0)
		var stem := base.lerp(Vector2(1660, 1175), float(index) / 8.0)
		leaf.polygon = PackedVector2Array([stem, stem + Vector2(9, -9), end + Vector2(0, -7),
			end, end + Vector2(-14, 8), stem + Vector2(4, 9)])
		leaf.color = Color("456c59").lerp(Color("75977a"), float(index % 3) / 3.0)
		fern.add_child(leaf)
	return fern


static func draw_on(canvas: Node2D, niche_lit: bool = false, fern_open: bool = false) -> void:
	canvas.draw_rect(LAB, Color("8b8d79"))
	canvas.draw_rect(Rect2(2055, 735, 70, 25), Color("445b60"))
	for x in range(2063, 2120, 16):
		canvas.draw_circle(Vector2(x, 746), 5.0, Color("c4e8c6"))
	canvas.draw_string(ThemeDB.fallback_font, Vector2(2025, 817), "Лаборатория Мии")
	canvas.draw_rect(SHALLOW, Color("739c9b"))
	canvas.draw_rect(DEEP, Color("456d82"))
	for y in range(835, 910, 15):
		canvas.draw_line(Vector2(1788, y), Vector2(1912, y + 3), Color("8ab5b5"), 1.0)
	for surface in ELEVATED:
		canvas.draw_rect(surface["bounds"], Color("858e83"))
		canvas.draw_rect(surface["bounds"], Color("64746b"), false, 2.0)
	canvas.draw_rect(NICHE, Color("303a43"))
	for point in [NICHE_CRYSTAL, Vector2(1718, 1168)]:
		canvas.draw_colored_polygon(PackedVector2Array([point + Vector2(-9, 5), point + Vector2(0, -18), point + Vector2(10, 5)]), Color("ace8eb") if niche_lit else Color("51616b"))
		if niche_lit:
			canvas.draw_line(point + Vector2(0, -18), point + Vector2(3, 3), Color("e4faff"), 2.0, true)
	var rock: Rect2 = NICHE_WALL["bounds"]
	canvas.draw_rect(rock, Color("657f87"))
	canvas.draw_line(rock.position + Vector2(2, 1), Vector2(rock.position.x + 2, rock.end.y - 1), Color("b8d7d9"), 2.0, true)
	if fern_open:
		# Old experiment in the existing dry niche; the flask is scenery only.
		canvas.draw_rect(Rect2(FERN_NOTE + Vector2(-4, -4), Vector2(72, 26)), Color("aaa796"))
		Runes.draw_encoded(canvas, Runes.encode("SCALE"), FERN_NOTE, Color("4c5158"), 0.62)
		canvas.draw_circle(FERN_NOTE + Vector2(51, 15), 3.0, Color("5b717a"), false, 1.0)
		canvas.draw_circle(FERN_NOTE + Vector2(61, 13), 6.0, Color("5b717a"), false, 1.0)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(1665, 1152), Vector2(1665, 1143),
			Vector2(1670, 1143), Vector2(1670, 1152), Vector2(1676, 1160), Vector2(1659, 1160)]), Color("73999a"))
	canvas.draw_string(ThemeDB.fallback_font, Vector2(1660, 875), "Пещера")
	canvas.draw_string(ThemeDB.fallback_font, Vector2(1840, 1070), "Верхний уступ")
