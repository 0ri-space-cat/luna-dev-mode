extends RefCounted
## The ordinary city services and their unseen workers share the Adventure
## bodies, clock, attachments and support geometry.

const Entity = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Water = preload("res://alpha2d/scripts/skeleton/water_volume_2d.gd")
const Clock = preload("res://alpha2d/scripts/runtime2d/world_clock_2d.gd")
const City = preload("res://alpha2d/scripts/skeleton/luma_city_layout.gd")
const AM = preload("res://alpha2d/scripts/runtime2d/antimemetic_2d.gd")
const LiftEmot = preload("res://alpha2d/scripts/skeleton/lift_emot_2d.gd")

const BASIN := Rect2(5210, 481, 62, 42)
const FOUNTAIN_WORKSPACE := Rect2(5245, 481, 34, 30)
const LAMPS := [Vector2(5008, 411), Vector2(5177, 359), Vector2(5326, 389)]
const CLEANERS := [AM.CITY_CLEANER_WEST, AM.CITY_CLEANER_EAST]
const PLAZA_REACH := Rect2(5010, 387, 325, 207)
const CUPS := {
	"C1_CLEANUP_BLUE": Vector2(5110, 544),
	"C1_CLEANUP_LILAC": Vector2(5180, 553),
}
const LIFT_BAY := Rect2(5068, 328, 84, 59)
const LIFT_CYCLE := 19.0
const PLATFORM_SIZE := Vector2(60, 42)

var lit := 0
var _lift_time := 0.0
var _host: Node2D
var _lights: Array[PointLight2D] = []
var _water: Water
var _platform: Dictionary = {}
var _carrier_surfaces: Array[Dictionary] = []


func setup(host: Node2D) -> void:
	_host = host
	_water = Water.new(BASIN.grow(-5.0), -2.0, 5.0, Vector2.ZERO, 3.2)
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = falloff
	texture.width = 180
	texture.height = 180
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	for point: Vector2 in LAMPS:
		var light := PointLight2D.new()
		light.position = point - Vector2(0, 19)
		light.texture = texture
		light.color = Color("#ffce99")
		light.energy = 0.66
		light.enabled = false
		host.add_child(light)
		_lights.append(light)
	for id: String in CUPS:
		var cup := host.spawn_entity({"id": id, "category": "prop", "label": "Чашка", "material": "STONE"},
			CUPS[id], 0.0) as Entity
		if cup != null:
			cup.set_parameter("pickable", true)
			cup.set_parameter("size", 0.5)
			cup.set_parameter("mass", 0.4)
	sync()


func _body(id: String) -> Entity:
	return _host.entities.get_entity(id) as Entity


func _working(body: Entity) -> bool:
	return body != null and body._can_act() and body.get_parameter("ai_enabled") \
		and body.get_parameter("behavior_mode") == "IDLE" and body.get_parameter("control_source") == "NONE" \
		and not body.is_attached() and body.location_id == City.CITY_ID


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	var night: bool = _host.world_clock.phase() == Clock.Phase.NIGHT
	var lighter := _body(AM.CITY_LAMPLIGHTER)
	if not night:
		lit = 0
	if lighter != null:
		lighter.autonomous_destination = Vector2.INF
		if night and _working(lighter) and lit < LAMPS.size():
			var lamp: Vector2 = LAMPS[lit]
			lighter.autonomous_destination = lamp
			if lighter.motion.grounded and lighter.position.distance_to(lamp) <= 8.0:
				lit += 1
	for id: String in CLEANERS:
		_tick_cup_collector(_body(id), CLEANERS.find(id))
	_lift_time = fposmod(_lift_time + delta, LIFT_CYCLE)
	sync(true)


func _tick_cup_collector(cleaner: Entity, slot: int) -> void:
	if cleaner == null:
		return
	cleaner.autonomous_destination = Vector2.INF
	if not _working(cleaner):
		return
	var cup_id: String = CUPS.keys()[slot]
	var cup := _body(cup_id)
	var marked: Vector2 = CUPS[cup_id]
	if cup == null or cup.stowed:
		return
	if cup.is_carried_by(cleaner):
		cleaner.autonomous_destination = marked + Vector2(0, -21)
		if cleaner.position.distance_to(marked) < 27.0:
			cleaner.try_place_carried(marked, 0.0)
	elif not cup.is_attached() and cup.motion.grounded and PLAZA_REACH.has_point(cup.position) \
			and cup.position.distance_to(marked) > 22.0:
		cleaner.autonomous_destination = cup.position
		cleaner.try_pick_up(cup)


func sync(carry: bool = false) -> void:
	var fountain := _body(AM.CITY_FOUNTAIN)
	var flowing := _working(fountain) and fountain.motion.grounded and FOUNTAIN_WORKSPACE.has_point(fountain.position)
	if flowing and not _host._water_volumes.has(_water):
		_host._water_volumes.append(_water)
	elif not flowing:
		_host._water_volumes.erase(_water)
	var night: bool = _host.world_clock.phase() == Clock.Phase.NIGHT
	for index in _lights.size():
		_lights[index].enabled = night and index < lit
	_sync_lift(carry)
	if City.PLAZA.grow(180.0).has_point(_host.actor.position):
		_host.queue_redraw()


func _sync_lift(carry: bool) -> void:
	var carrier := _body(AM.CITY_LIFT) as LiftEmot
	if carrier == null:
		return
	var there := LIFT_BAY.has_point(carrier.position)
	carrier.piloting = there and _working(carrier)
	var rise := smoothstep(4.0, 8.0, _lift_time)
	var descent := smoothstep(11.0, 15.0, _lift_time)
	carrier.destination_height = 45.0 * (rise - descent)
	var prior := _platform.duplicate()
	_clear_platform()
	_carrier_surfaces.assign(_host._surfaces)
	carrier.surfaces = _carrier_surfaces
	if carrier.get_parameter("alive") and not carrier.is_attached() and not carrier.stowed:
		_set_platform(carrier.position, carrier.motion.elevation)
	if carry and not prior.is_empty() and not _platform.is_empty():
		_carry_platform_riders(carrier, prior)


func _clear_platform() -> void:
	_host._surfaces.erase(_platform)
	_platform = {}


func _set_platform(point: Vector2, height: float) -> void:
	if not point.is_finite() or not is_finite(height) or not City.PLAZA.has_point(point):
		return
	_platform = {"bounds": Rect2(point - PLATFORM_SIZE * 0.5, PLATFORM_SIZE),
		"height": maxf(0.0, height), "safe": false}
	_host._surfaces.append(_platform)


func align_saved_platform_contacts(states: Array) -> void:
	var carrier := _body(AM.CITY_LIFT)
	if carrier == null or _platform.is_empty():
		return
	var before: Rect2 = _platform["bounds"]
	var before_height: float = _platform["height"]
	var offset := carrier.position - before.get_center()
	var next_height := maxf(0.0, carrier.motion.elevation)
	if offset.is_zero_approx() and is_equal_approx(before_height, next_height):
		return
	# Body physics can advance the carrier after the support was sampled.
	# Disk state puts all supported feet on the carrier's same sampled frame.
	var moved := {}
	for state in states:
		if state["id"] == AM.CITY_LIFT or not state["motion"]["grounded"]:
			continue
		var point := Vector2(state["position"][0], state["position"][1])
		if not before.has_point(point) or not is_equal_approx(state["motion"]["elevation"], before_height):
			continue
		var body := _body(state["id"])
		if body != null and body.stowed:
			continue
		if body == null or not body.fits_walls_at(point + offset, next_height, body.foot_radius()):
			state["motion"]["grounded"] = false
			continue
		moved[state["id"]] = true
		state["position"] = [point.x + offset.x, point.y + offset.y]
		state["motion"]["elevation"] = next_height
	for state in states:
		if not moved.has(state["attachment"]["carrier_id"]):
			continue
		state["position"][0] += offset.x
		state["position"][1] += offset.y
		state["motion"]["elevation"] += next_height - before_height


func stage_lift(states: Array) -> void:
	_clear_platform()
	for state in states:
		if not state is Dictionary or state.get("id") != AM.CITY_LIFT:
			continue
		var point: Variant = state.get("position")
		var motion: Variant = state.get("motion")
		var life: Variant = state.get("life")
		var attachment: Variant = state.get("attachment")
		if point is Array and point.size() == 2 and motion is Dictionary and life is Dictionary and attachment is Dictionary \
				and life.get("alive") == true and attachment.get("carrier_id") == "" \
				and typeof(motion.get("elevation")) in [TYPE_INT, TYPE_FLOAT] \
				and typeof(point[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(point[1]) in [TYPE_INT, TYPE_FLOAT]:
			_set_platform(Vector2(float(point[0]), float(point[1])), float(motion["elevation"]))
		return


func _carry_platform_riders(carrier: Entity, prior: Dictionary) -> void:
	var old_bounds: Rect2 = prior["bounds"]
	var new_bounds: Rect2 = _platform["bounds"]
	var height: float = _platform["height"]
	var offset := new_bounds.position - old_bounds.position
	for id: String in _host.entities.list_ids():
		var body := _body(id)
		if body == null or body.stowed or body == carrier or body.is_attached() or not body.motion.grounded:
			continue
		if not is_equal_approx(body.motion.elevation, prior["height"]) or not old_bounds.has_point(body.position):
			continue
		var point := body.position + offset
		if body.fits_walls_at(point, height, body.foot_radius()) \
				and (offset.is_zero_approx() or body._clear_step(point, height)):
			body.position = point
			body.motion.elevation = height
			body._update_rider_position()
			body._sync_projection()


func draw_on(canvas: Node2D) -> void:
	canvas.draw_rect(BASIN, Color("#817f9a"))
	canvas.draw_rect(BASIN.grow(-4.0), Color("#aaa0b5"), false, 2.0)
	if _host._water_volumes.has(_water):
		canvas.draw_rect(_water.bounds, Color("#6aacc6"))
		canvas.draw_arc(BASIN.get_center() + Vector2(0, -6), 13.0, PI, TAU, 22, Color("#c4eef4"), 2.0, true)
	for index in LAMPS.size():
		var point: Vector2 = LAMPS[index]
		canvas.draw_line(point, point - Vector2(0, 21), Color("#6d627d"), 4.0, true)
		canvas.draw_circle(point - Vector2(0, 23), 6.0, Color("#f9d79c") if _lights[index].enabled else Color("#887894"))
	if not _platform.is_empty():
		var bounds: Rect2 = _platform["bounds"]
		bounds.position.y -= float(_platform["height"])
		canvas.draw_rect(bounds, Color("#6d7f9b"))
		canvas.draw_rect(bounds.grow(-3.0), Color("#c7cfe7"), false, 2.0)
