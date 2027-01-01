extends Node2D
## A physical seam controlled by the active wand fields. Staging shares the
## same geometry for live simulation and restore-time body validation.

const Body = preload("res://alpha2d/scripts/skeleton/elevation_body_2d.gd")
const EntityBody = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Pair = preload("res://alpha2d/scripts/skeleton/wand_pair_2d.gd")

var home: Node
var open := false
var _seam: StaticBody2D
var _wall: Dictionary
var _support: Dictionary
var _footprint: Rect2


func mount_passage(world: Node, wall: Dictionary, footprint: Rect2, support: Dictionary = {}) -> void:
	home = world
	_wall = wall
	_support = support
	_footprint = footprint
	_seam = mount_wall(wall)


func mount_wall(definition: Dictionary) -> StaticBody2D:
	var collider := home._build_wall(definition, self) as StaticBody2D
	home._surfaces.pop_back()
	home._walls.append(definition)
	return collider


func retreat_from(_point: Vector2) -> bool:
	return false


func threshold_action(door: Dictionary, handle: Vector2, near_side: Rect2, inside: Rect2, enter: String, leave: String) -> String:
	var actor := home.actor as Body
	if not actor.motion.grounded or actor.is_attached() or actor.has_passenger() \
			or not is_zero_approx(actor.motion.elevation) or actor.position.distance_squared_to(handle) > 33.0 ** 2:
		return ""
	if inside.has_point(actor.position):
		return leave
	if near_side.has_point(actor.position) and open and home.wand_pair.clear_rectangle_on_plane(door["bounds"]):
		return enter
	return ""


func cross_threshold(address: String, destinations: Array) -> bool:
	for point: Vector2 in destinations:
		if home._ordinary_arrival_is_safe(address, point):
			home._move_home_travelers(point, address)
			sync()
			return true
	return false


func state() -> Vector2i:
	return Vector2i(int(open), int(_seam.collision_layer == 0))


func apply_state(next: Vector2i) -> void:
	if next == state():
		return
	open = next.x == 1
	if open:
		if not _support.is_empty() and not home._surfaces.has(_support):
			home._surfaces.append(_support)
	else:
		home._surfaces.erase(_support)
	if next.y == 1:
		home._walls.erase(_wall)
		_seam.collision_layer = 0
	else:
		if not home._walls.has(_wall):
			home._walls.append(_wall)
		_seam.collision_layer = _wall["layer"]
	queue_redraw()


func sync() -> void:
	var actor := home.actor as Body
	var available := _outside(home.wand_pair, actor.position)
	var hold_seam := retreat_from(actor.position)
	if not available and not hold_seam and _seam.collision_layer == 0:
		for identity in home.entities.list_ids():
			var body := home.entities.get_entity(identity) as EntityBody
			if body != null and not (body.stowed or body.vortex_captured) \
					and _overlaps_seam(body.position, body.motion.elevation, body.foot_radius()):
				hold_seam = true
				break
	apply_state(Vector2i(int(available), int(available or hold_seam)))


func stage_save(pair: Pair, point: Vector2, states: Array) -> void:
	var available := _outside(pair, point)
	var hold_seam := retreat_from(point)
	if not available and not hold_seam:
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


func _outside(pair: Pair, point: Vector2) -> bool:
	return pair.outside_all_on_plane(point) and pair.clear_rectangle_on_plane(_footprint)


func _overlaps_seam(point: Vector2, height: float, radius: float) -> bool:
	var bounds: Rect2 = _wall["bounds"]
	return height < float(_wall["height"]) and bounds.grow(radius).has_point(point)


static func _number(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value))


