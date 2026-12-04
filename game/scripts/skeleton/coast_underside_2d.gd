extends "res://scripts/skeleton/projection_passage_2d.gd"
## A dry side route off the cape, with a second physical threshold inside.

const Coast = preload("res://scripts/skeleton/coast_layout.gd")
const Cove = preload("res://scripts/skeleton/shell_collection_2d.gd")
const APPROACH := Rect2(2838, 1112, 88, 46)
const CLIFF_SEAM := {"bounds": Rect2(2837, 1143, 90, 15), "height": 110.0, "layer": 4096,
	"feature_id": "UNDERSIDE_COAST_CLIFF_SEAM"}
const NICHE := Rect2(2838, 1154, 88, 89)
const INSIDE := Rect2(2838, 1248, 88, 84)
const DOOR := {"bounds": Rect2(2837, 1241, 90, 9), "height": 110.0, "layer": 8192,
	"feature_id": "DOOR_UNDERSIDE_COAST"}
const DOOR_REACH := 33.0
const OUTSIDE_POINTS := [Vector2(2874, 1221), Vector2(2897, 1218), Vector2(2860, 1207)]
const INSIDE_POINTS := [Vector2(2874, 1268), Vector2(2860, 1277), Vector2(2889, 1277)]
const WASH := Rect2(2898, 1253, 28, 57)
const SHELL_ID := "K6_WASHED_SHELL"
const SHELL_START := Vector2(2909, 1285)
const FOAM_PERIOD := 5.2
const FOAM_DURATION := 1.65
var _retreat_visible := false
var _foam_time := 0.0
var _overhang: Polygon2D


static func owns(point: Vector2) -> bool:
	return APPROACH.has_point(point) or NICHE.has_point(point) or INSIDE.has_point(point)


func mount(world: Node) -> void:
	mount_passage(world, CLIFF_SEAM, CLIFF_SEAM["bounds"])
	home._build_wall(DOOR, self)
	home._surfaces.pop_back()
	home._walls.append(DOOR)
	var shell := home.entities.get_entity(SHELL_ID) as EntityBody
	if shell != null:
		shell.hide()
	_overhang = Polygon2D.new()
	_overhang.z_index = 4
	_overhang.color = Color("78847f")
	_overhang.polygon = PackedVector2Array([Vector2(2323, 1082), Vector2(2359, 1051),
		Vector2(2467, 1069), Vector2(2567, 1074), Vector2(2689, 1069), Vector2(2744, 1101),
		Vector2(2744, 1336), Vector2(2324, 1336)])
	add_child(_overhang)


func retreat_from(point: Vector2) -> bool:
	return NICHE.has_point(point) or INSIDE.has_point(point)


func tick(delta: float) -> void:
	sync()
	var actor := home.actor as Body
	_overhang.visible = not Cove.behind_overhang(actor.position, actor.motion.elevation)
	var retreat := retreat_from(actor.position)
	if retreat != _retreat_visible:
		_retreat_visible = retreat
		queue_redraw()
	var shell := home.entities.get_entity(SHELL_ID) as EntityBody
	if shell != null:
		shell.visible = not shell.stowed and (not INSIDE.has_point(shell.position) or INSIDE.has_point(actor.position))
	if delta > 0.0:
		_foam_time = fposmod(_foam_time + delta, FOAM_PERIOD)
		if actor.position.distance_squared_to(Coast.FOAM_BRIDGE.get_center()) < 260.0 ** 2 \
				or INSIDE.has_point(actor.position):
			queue_redraw()


func action() -> String:
	var actor := home.actor as Body
	if not actor.motion.grounded or actor.is_attached() or actor.has_passenger() \
			or not is_zero_approx(actor.motion.elevation):
		return ""
	var threshold: Rect2 = DOOR["bounds"]
	var handle := Vector2(2874, threshold.get_center().y)
	if actor.position.distance_squared_to(handle) > DOOR_REACH * DOOR_REACH:
		return ""
	if INSIDE.has_point(actor.position):
		return "Вернуться к берегу"
	if NICHE.has_point(actor.position) and open and home.wand_pair.clear_rectangle_on_plane(threshold):
		return "Пройти через дверь в скале"
	return ""


func interact() -> bool:
	if action().is_empty():
		return false
	var returning := INSIDE.has_point(home.actor.position)
	for point: Vector2 in OUTSIDE_POINTS if returning else INSIDE_POINTS:
		if home._ordinary_arrival_is_safe(Coast.LOCATION_ID, point):
			home._move_home_travelers(point, Coast.LOCATION_ID)
			tick(0.0)
			return true
	return false


func foam_alpha() -> float:
	return sin(PI * _foam_time / FOAM_DURATION) if _foam_time < FOAM_DURATION else 0.0


func _draw() -> void:
	var foam := foam_alpha()
	if foam > 0.0:
		for row in 4:
			var y := 957.0 + row * 10.0 + _foam_time * 4.0
			draw_line(Vector2(2501 + row * 2, y), Vector2(2544 - row, y + 2.0),
				Color(0.73, 0.85, 0.84, foam * 0.77), 1.3, true)
	draw_rect(APPROACH, Color("8c9283"))
	if open or _retreat_visible:
		draw_rect(NICHE, Color("87928a"))
		draw_rect(Rect2(2864, 1236, 21, 14), Color("739eac"))
	if home != null and INSIDE.has_point(home.actor.position):
		draw_rect(INSIDE, Color("8f998b"))
		var tide := Coast.tide_height(home.world_clock.minute_of_day()) / 30.0
		draw_rect(WASH, Color("98a396").lerp(Color("618c9a"), tide))
		draw_line(WASH.position + Vector2(3, 14), WASH.position + Vector2(25, 16), Color("9ebbb2"), 1.3)
	var stone := Color("77878a")
	draw_colored_polygon(PackedVector2Array([Vector2(2825, 1137), Vector2(2840, 1117),
		Vector2(2863, 1128), Vector2(2862, 1157), Vector2(2826, 1167)]), stone)
	draw_colored_polygon(PackedVector2Array([Vector2(2899, 1125), Vector2(2923, 1117),
		Vector2(2940, 1134), Vector2(2930, 1166), Vector2(2900, 1158)]), stone)
	if not open and not _retreat_visible:
		draw_colored_polygon(PackedVector2Array([Vector2(2845, 1127), Vector2(2886, 1115),
			Vector2(2920, 1128), Vector2(2906, 1157), Vector2(2854, 1164)]), stone)
