extends RefCounted
## Temporary 2D+Z blockout for unstructured walks. Art and collision stay separate.
## These are extensions of existing canonical addresses, never secret entrances.

const SootHouse = preload("res://alpha2d/scripts/skeleton/soot_house_layout.gd")
const LAYOUT_VERSION := 8
const FOREST := Rect2(1760, -350, 225, 255)
const COAST := Rect2(2215, 820, 125, 230)
const CITY := Rect2(5320, 420, 185, 270)
const MOUNTAIN := Rect2(1210, 1380, 300, 140)
# Above the existing lake shore, clear of the forest service room and crystal bridge.
const LAKE := Rect2(2600, 125, 145, 175)
# A dead-end terrace inside D1, never an alternate entrance to the Edge.
const EDGE := Rect2(3510, 795, 110, 175)
const V1_REGION_COUNT := 4
const V2_FAUNA_IDS := ["W_QUIET_LIZARD", "W_QUIET_TURTLE"]
const SONGBIRD_NEIGHBOR := "F0_SONGBIRD_TURTLE"
const GROTTO_CRAB := "K5_GROTTO_CRAB"
const FROG_IDS := ["F3_SQUARE_FROG_MINT", "F3_SQUARE_FROG_PEACH"]
const REGIONS := [
	{"bounds": FOREST, "address": "ET_FAIRY_FOREST", "entry": Vector2(1890, -75), "view": Vector2(1890, -300)},
	{"bounds": COAST, "address": "ET_COAST", "entry": Vector2(2290, 795), "view": Vector2(2290, 1010)},
	{"bounds": CITY, "address": "ET_LUMA_CITY", "entry": Vector2(5280, 530), "view": Vector2(5470, 530)},
	{"bounds": MOUNTAIN, "address": "ET_MOUNTAINS", "entry": Vector2(1560, 1460), "view": Vector2(1260, 1460)},
	{"bounds": LAKE, "address": "ET_DUPLICATE_LAKE_CAVERN", "entry": Vector2(2670, 315), "view": Vector2(2670, 160)},
	{"bounds": EDGE, "address": "ET_FORGOTTEN_EDGE", "entry": Vector2(3565, 1000), "view": Vector2(3565, 825)},
]
const FAUNA := {
	"F3A_SOOT_01": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_01"], "size": 0.55, "speed": 0.9, "color": Color("684a96")},
	"F3A_SOOT_02": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_02"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_03": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_03"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_04": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_04"], "size": 0.55, "speed": 0.9, "color": Color("684a96")},
	"F3A_SOOT_05": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_05"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_06": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_06"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_07": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_07"], "size": 0.55, "speed": 0.9, "color": Color("684a96")},
	"F3A_SOOT_08": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_08"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_09": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_09"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_10": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_10"], "size": 0.55, "speed": 0.9, "color": Color("684a96")},
	"F3A_SOOT_11": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_11"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_12": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_12"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_13": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_13"], "size": 0.55, "speed": 0.9, "color": Color("684a96")},
	"F3A_SOOT_14": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_14"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_15": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_15"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_16": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_16"], "size": 0.55, "speed": 0.9, "color": Color("684a96")},
	"F3A_SOOT_17": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_17"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"F3A_SOOT_18": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["F3A_SOOT_18"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	"C1_SOOT_A": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["C1_SOOT_A"], "size": 0.55, "speed": 0.9, "color": Color("684a96")},
	"C1_SOOT_B": {"category": "soot_sprite", "label": "Чернушка", "point": SootHouse.BIRTHS["C1_SOOT_B"], "size": 0.5, "speed": 0.85, "color": Color("684a96")},
	FROG_IDS[0]: {"category": "frog", "label": "Квадратная лягушка", "point": Vector2(2082, 65), "size": 0.62, "speed": 0.65, "color": Color("8ed7bd"), "walk": Vector2(2098, 63)},
	FROG_IDS[1]: {"category": "frog", "label": "Квадратная лягушка", "point": Vector2(2062, 92), "size": 0.66, "speed": 0.57, "color": Color("efb68e"), "walk": Vector2(2077, 91)},
	SONGBIRD_NEIGHBOR: {"category": "turtle", "label": "Черепашка", "point": Vector2(1923, 144), "size": 0.62, "speed": 0.5},
	"F_QUIET_FOX": {"category": "fox", "label": "Лисичка", "point": Vector2(1815, -240), "size": 0.8, "speed": 0.8},
	"F_QUIET_TURTLE": {"category": "turtle", "label": "Черепашка", "point": Vector2(1940, -275), "size": 0.7, "speed": 0.3},
	GROTTO_CRAB: {"category": "crab", "label": "Краб", "point": Vector2(2926, 932), "size": 0.58, "speed": 0.4, "behavior": "IDLE"},
	"K_QUIET_CRAB": {"category": "crab", "label": "Краб", "point": Vector2(2250, 900), "size": 0.6, "speed": 0.5},
	"K_QUIET_TURTLE": {"category": "turtle", "label": "Черепашка", "point": Vector2(2305, 960), "size": 0.8, "speed": 0.3},
	"C_QUIET_CAT": {"category": "cat", "label": "Котик", "point": Vector2(5440, 620), "size": 0.7, "speed": 0.9},
	"W_QUIET_LIZARD": {"category": "lizard", "label": "Ящерка", "point": Vector2(1710, 872), "size": 0.6, "speed": 0.8},
	"W_QUIET_TURTLE": {"category": "turtle", "label": "Черепашка", "point": Vector2(1965, 913), "size": 0.9, "speed": 0.4},
}


static func address(point: Vector2, include_v2: bool = true) -> String:
	if include_v2 and (SootHouse.FLOOR.has_point(point) or SootHouse.PORCH.has_point(point)):
		return "ET_FAIRY_FOREST"
	for index in range(REGIONS.size() if include_v2 else V1_REGION_COUNT):
		var region: Dictionary = REGIONS[index]
		var bounds: Rect2 = region["bounds"]
		if bounds.has_point(point):
			return region["address"]
	return ""


static func decks() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for region in REGIONS:
		result.append(region["bounds"])
	result.append_array([SootHouse.FLOOR, SootHouse.PORCH])
	return result
