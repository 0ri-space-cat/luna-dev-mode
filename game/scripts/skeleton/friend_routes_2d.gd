extends RefCounted
## Work-in-progress ordinary NPC schedules. Same Entity moves through existing
## public transport and door thresholds. Coordinates are graybox tuning only.
const TOFFI_MEADOW := Vector2(1820, 405)
const MEADOW_GATE := Vector2(1940, 620)
const CITY_GATE := Vector2(4560, 480)
const SHOP_GATE := Vector2(5135, 660)
const SHOP_INSIDE := Vector2(5965, 685)
const SHOP_TALK := Vector2(6010, 645)
const PLAZA_TURN := Vector2(5150, 480)
const MEADOW_PATH := [TOFFI_MEADOW, Vector2(1890, 430), Vector2(1910, 590), MEADOW_GATE]
const CITY_PATH := [CITY_GATE, Vector2(4745, 480), Vector2(5000, 480), PLAZA_TURN, Vector2(5135, 620), SHOP_GATE]
const SHOP_PATH := [SHOP_INSIDE, Vector2(5965, 645), SHOP_TALK]
const SECRET_PATH := [PLAZA_TURN, Vector2(5150, 320), Vector2(5150, 240), Vector2(5150, 145), Vector2(5095, 145)]
const YUKI_INSIDE := [Vector2(5700, 620), Vector2(5700, 685), Vector2(5630, 685)]
const YUKI_OUTSIDE := [Vector2(4935, 290), Vector2(4995, 325), Vector2(5030, 340)]
const ORI_INSIDE := [Vector2(6050, 620), Vector2(6050, 680), Vector2(5970, 680)]
const ORI_OUTSIDE := [Vector2(5190, 660), Vector2(5190, 590), Vector2(5100, 560)]
# The public cafe door is also a real route for the same Ori at night.
const ORI_NIGHT_OUTSIDE := [Vector2(5190, 660), Vector2(5190, 590), Vector2(5100, 560),
	Vector2(5100, 480), Vector2(5130, 380), Vector2(5130, 315)]
const ORI_CAFE_INSIDE := [Vector2(5590, 390), Vector2(5590, 345), Vector2(5645, 330)]
# Keep ordinary walkers on the east dry edge of F3, clear of the hidden
# flute's 6/12/18 Z steps. They meet at one physical height.
const LEIA_PATH := [Vector2(2058, -28), Vector2(2058, -65), Vector2(1960, -65), Vector2(1960, -145), Vector2(1960, -245)]
# RE13: a different ordinary path to the same quiet forest, not a follower clone.
const LEIA_TURTLE_PATH := [Vector2(1910, -28), Vector2(1910, -65), Vector2(1942, -145), Vector2(1942, -205)]
# RE44: existing shrine, stepped ridge and ordinary mountain road to M3.
# No address jump or dependency on the invisible mountain bridge.
const ORACLE_PATH := [Vector2(1945, 1585), Vector2(1668, 1585), Vector2(1668, 1540),
	Vector2(1520, 1540), Vector2(1520, 680), Vector2(1845, 620)]
# Working window, deliberately short; final rarity and timing need playtests.
const ORACLE_WALK_START := 16 * 60 + 20
const ORACLE_WALK_END := 16 * 60 + 40


static func toffi_meadow_time(minute: int) -> bool:
	return minute < 12 * 60 or minute >= 18 * 60


## Recover route progress from the actual body position, including after save/load.
## Never snap a hacked or displaced body across the map to rejoin the schedule.
static func next_point(point: Vector2, path: Array, forward: bool) -> Vector2:
	return next_point_toward(point, path, path.size() - 1 if forward else 0)


# An intermediate goal allows a resident to return to the plaza at dusk
# from either side of the same route, without a separate progress flag.
static func next_point_toward(point: Vector2, path: Array, goal_index: int) -> Vector2:
	if path.size() < 2 or goal_index < 0 or goal_index >= path.size():
		return Vector2.INF
	var end: Vector2 = path[goal_index]
	if point.distance_to(end) < 6.0:
		return Vector2.INF
	var best_distance := INF
	var best_index := 0
	for index in range(path.size() - 1):
		var start: Vector2 = path[index]
		var finish: Vector2 = path[index + 1]
		var nearest := Geometry2D.get_closest_point_to_segment(point, start, finish)
		var distance := point.distance_squared_to(nearest)
		if distance < best_distance:
			best_distance = distance
			best_index = index
	if best_distance > 95.0 * 95.0:
		return Vector2.INF
	var forward := goal_index > best_index
	var target_index := best_index + 1 if forward else best_index
	var target: Vector2 = path[target_index]
	if point.distance_to(target) < 6.0:
		if target_index == goal_index:
			return Vector2.INF
		target_index += 1 if forward else -1
		if target_index < 0 or target_index >= path.size():
			return Vector2.INF
		target = path[target_index]
	return target
