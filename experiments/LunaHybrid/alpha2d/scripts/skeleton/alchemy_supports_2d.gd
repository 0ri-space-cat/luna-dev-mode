extends Node2D
## Temporary surfaces share the same 2D+Z resolver as the authored terrain.

const Meadows = preload("res://alpha2d/scripts/skeleton/meadows_layout.gd")
const MiaLab = preload("res://alpha2d/scripts/skeleton/mia_lab_layout.gd")
const Profile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Thermal = preload("res://alpha2d/scripts/skeleton/thermal_reactions_2d.gd")
const MAX_ACTIVE := 6
const COOL_SECONDS := 3.0
const KINDS := ["MAGMA", "TREE_SUPPORT", "GRASS_BRIDGE"]

var home: Node
var _entries: Array[Dictionary] = []


func plan(kind: String, point: Vector2, height: float, seconds: float) -> Dictionary:
	if kind not in KINDS or not point.is_finite() or not is_finite(height):
		return {}
	if kind == "GRASS_BRIDGE":
		if not is_zero_approx(height):
			return {}
		if home._entity_location(point) == Meadows.LOCATION_ID and point.x >= Meadows.CREEK.position.x - 24.0 and point.x <= Meadows.CREEK.end.x + 24.0:
			point.x = Meadows.CREEK.get_center().x
			if Meadows.plank_support(point, 1.0).is_empty():
				return {}
		elif not MiaLab.grass_support(point).is_empty() and MiaLab.contains(point):
			point.x = (MiaLab.DEEP.position.x + MiaLab.SHALLOW.end.x) * 0.5
		else:
			return {}
	else:
		var base := Rect2(point - Vector2(21, 19), Vector2(42, 38))
		var room: String = home._phase_scene(point)
		# The existing W2 shallows have a solid bed just below the shore.
		# A cooled foothold can rise above this water, but cannot span deep water.
		var shallow_magma: bool = kind == "MAGMA" and MiaLab.SHALLOW.has_point(point) \
			and home._surfaces.has(MiaLab.SHALLOW_FLOOR) \
			and is_equal_approx(height, float(MiaLab.SHALLOW_FLOOR["height"]))
		var base_height := 0.0 if shallow_magma else height
		for corner in [base.position, Vector2(base.end.x, base.position.y), Vector2(base.position.x, base.end.y), base.end]:
			if home._phase_scene(corner) != room:
				return {}
			if shallow_magma and MiaLab.SHALLOW.has_point(corner):
				continue
			if not home._decks.any(func(deck):
					return deck.get("safe", true) and is_equal_approx(float(deck["height"]), base_height) and deck["bounds"].has_point(corner)):
				return {}
		if not Body.clears_walls(point, height, 27.0, home._walls):
			return {}
	return {"kind": kind, "x": point.x, "y": point.y, "height": height, "remaining": seconds,
		"cool": minf(COOL_SECONDS, seconds * 0.5) if kind == "MAGMA" else 0.0}


func can_place(entry: Dictionary) -> bool:
	return not entry.is_empty() and _entries.size() < MAX_ACTIVE


func place(entry: Dictionary) -> void:
	_entries.append(entry)
	_install(entry)
	queue_redraw()


func tick(delta: float, bodies: Array[String]) -> void:
	if delta <= 0.0 or _entries.is_empty():
		return
	for index in range(_entries.size() - 1, -1, -1):
		var entry := _entries[index]
		entry["remaining"] = maxf(0.0, float(entry["remaining"]) - delta)
		if entry["remaining"] <= 0.0:
			_remove(entry)
			_entries.remove_at(index)
			continue
		if entry["cool"] > 0.0:
			_heat_bodies(entry, bodies)
			entry["cool"] = maxf(0.0, float(entry["cool"]) - delta)
			if entry["cool"] <= 0.0:
				_install(entry)
	queue_redraw()


func snapshot() -> Array[Dictionary]:
	return _entries.duplicate(true)


func valid_snapshot(raw: Variant) -> bool:
	if not raw is Array or raw.size() > MAX_ACTIVE:
		return false
	for entry in raw:
		if not entry is Dictionary or entry.size() != 6 or entry.get("kind") not in KINDS:
			return false
		for field in ["x", "y", "height", "remaining", "cool"]:
			var number: Variant = entry.get(field)
			if typeof(number) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(number)) or absf(float(number)) > 100000.0:
				return false
		if float(entry["remaining"]) <= 0.0 or float(entry["remaining"]) > Profile.SUPPORT_LIMIT \
				or float(entry["cool"]) < 0.0 or float(entry["cool"]) > (COOL_SECONDS if entry["kind"] == "MAGMA" else 0.0):
			return false
		var planned := plan(entry["kind"], _point(entry), float(entry["height"]), float(entry["remaining"]))
		if planned.is_empty() or not _point(planned).is_equal_approx(_point(entry)):
			return false
	return true


func restore(raw: Array) -> void:
	for previous in _entries:
		_remove(previous)
	_entries.clear()
	for entry in raw:
		place(entry.duplicate(true))
	queue_redraw()


func _point(entry: Dictionary) -> Vector2:
	return Vector2(float(entry["x"]), float(entry["y"]))


func _surface(entry: Dictionary) -> Dictionary:
	if entry["kind"] == "GRASS_BRIDGE":
		var bridge := MiaLab.grass_support(_point(entry)) if MiaLab.contains(_point(entry)) else Meadows.plank_support(_point(entry), 1.0)
		bridge["alchemy_support"] = "GRASS_BRIDGE"
		return bridge
	var size := Vector2(42, 38)
	var offset := 22.0 if entry["kind"] == "TREE_SUPPORT" else 5.0
	return {"bounds": Rect2(_point(entry) - size * 0.5, size),
		"height": float(entry["height"]) + offset, "safe": false, "walk_up": entry["kind"] == "MAGMA", "alchemy_support": entry["kind"]}


func _install(entry: Dictionary) -> void:
	if entry["cool"] > 0.0:
		return
	# The alchemy tag keeps our surface distinct from authored and held objects.
	home._surfaces.append(_surface(entry))


func _remove(entry: Dictionary) -> void:
	if entry["cool"] <= 0.0:
		home._surfaces.erase(_surface(entry))


func _heat_bodies(entry: Dictionary, bodies: Array[String]) -> void:
	var center := _point(entry)
	var feet := float(entry["height"])
	for identity in bodies:
		var body := home.entities.get_entity(identity) as Body
		if body == null or not body.visible or body.is_attached() or not is_equal_approx(body.motion.elevation, feet):
			continue
		if center.distance_squared_to(body.position) <= 22.0 * 22.0 \
				and (body.get_parameter("alive") or Thermal.accepts_inactive(body, "PYRO")) \
				and float(body.thermal_state.get("remaining", 0.0)) <= 0.0:
			Thermal.apply(body, "PYRO", 2)


func _draw() -> void:
	for entry in _entries:
		var surface := _surface(entry)
		var bounds: Rect2 = surface["bounds"]
		if entry["cool"] > 0.0:
			draw_circle(_point(entry) - Vector2(0, float(entry["height"])), 22.0, Color("ea7646"))
			continue
		var top := Rect2(bounds.position - Vector2(0, float(surface["height"])), bounds.size)
		var color := Color("798893")
		match entry["kind"]:
			"TREE_SUPPORT":
				draw_line(top.get_center(), bounds.get_center() - Vector2(0, float(entry["height"])), Color("795538"), 9.0)
				color = Color("75a764")
			"GRASS_BRIDGE":
				color = Color("83b86a")
		draw_rect(top, color)
		draw_rect(top, color.lightened(0.25), false, 1.5)
