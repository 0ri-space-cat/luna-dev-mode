extends RefCounted
## A breakaway floor whose support follows its actual vertical motion.

const Edge = preload("res://alpha2d/scripts/skeleton/forgotten_edge_layout.gd")
const Body = preload("res://alpha2d/scripts/skeleton/elevation_body_2d.gd")
const Motion = preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const REST_HEIGHT := Body.RECOVERY_HEIGHT
const MAX_FALL_SPEED := 400.0
const FALL_SURFACES: Array[Dictionary] = [
	{"bounds": Edge.CYCLE_SPAN["bounds"], "height": REST_HEIGHT, "safe": false},
]

var motion := Motion.new()
var stasis_remaining := 0.0
var _surface: Dictionary = {}


func tick(intact: bool, delta: float, stasis_delta: float) -> void:
	var held_fraction := minf(1.0, stasis_remaining / stasis_delta) if stasis_delta > 0.0 else 0.0
	var move_delta := delta * (1.0 - held_fraction)
	stasis_remaining = maxf(0.0, stasis_remaining - stasis_delta)
	if intact:
		motion.elevation = 0.0
		motion.vertical_speed = 0.0
		motion.grounded = false
	elif move_delta > 0.0 and is_exposed():
		motion.step(Edge.CYCLE_SPAN["bounds"].get_center(), Edge.CYCLE_SPAN["bounds"].get_center(),
			move_delta, -Body.GRAVITY, FALL_SURFACES)


func is_exposed() -> bool:
	return motion.elevation > REST_HEIGHT


func update_support(surfaces: Array[Dictionary]) -> void:
	if not _surface.is_empty() and _surface["height"] == motion.elevation:
		return
	clear_support(surfaces)
	if is_exposed():
		_surface = Edge.CYCLE_SPAN.duplicate()
		_surface["height"] = motion.elevation
		surfaces.append(_surface)


func clear_support(surfaces: Array[Dictionary]) -> void:
	if not _surface.is_empty():
		surfaces.erase(_surface)
		_surface = {}


func snapshot() -> Dictionary:
	return {"height": motion.elevation, "speed": motion.vertical_speed, "stasis": stasis_remaining}


func restore(raw: Variant, intact: bool) -> bool:
	if raw == null:
		motion.elevation = 0.0 if intact else REST_HEIGHT
		return true
	if not raw is Dictionary or raw.size() != 3:
		return false
	for field in ["height", "speed", "stasis"]:
		var number: Variant = raw.get(field)
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
			return false
	var height := float(raw["height"])
	var speed := float(raw["speed"])
	var stasis := float(raw["stasis"])
	if height < REST_HEIGHT or height > 0.0 or speed < -MAX_FALL_SPEED or speed > 0.0 or stasis < 0.0 or stasis > 5.0:
		return false
	if (intact and height != 0.0) or (height == 0.0 and speed != 0.0) \
			or (height == REST_HEIGHT and (speed != 0.0 or stasis > 0.0)) \
			or (height < 0.0 and height > REST_HEIGHT and speed >= 0.0):
		return false
	motion.elevation = height
	motion.vertical_speed = speed
	stasis_remaining = stasis
	return true
