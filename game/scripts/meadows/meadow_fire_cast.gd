extends Node2D
## One release pipeline for the Meadows wand. Adventure owns spell tuning and reactions.
const Portion = preload("res://scripts/skeleton/flask_portion_2d.gd")
const Magic = preload("res://scripts/skeleton/wand_magic_2d.gd")
const Thermal = preload("res://scripts/skeleton/thermal_reactions_2d.gd")
const Effect = preload("res://scripts/meadows/element_vfx.gd")
const WOOD := &"MEADOW_FIREWOOD_TEST"
const STONE := &"MEADOW_STONE_TEST"
const RELEASE := 0.225
const FOLLOW := 0.335
const RECOVER := 0.47
const AIR_SPEED := 770.0
const MAX_FLIGHT := 0.47
const MIN_AIM := 104.0
const Gust = preload("res://scripts/skeleton/alchemy_gust_2d.gd")
const IMPLEMENTED := [Effect.Element.FIRE, Effect.Element.ICE, Effect.Element.BOLT, Effect.Element.WIND]

class BurnCue extends Node2D:
	# Presentation reads the actual reaction, including duration and pause.
	var phase := 0.0
	var strength := 0.0

	func _draw() -> void:
		if strength < 0.025:
			return
		for i in 3:
			var foot := Vector2(-19.0 + i * 18.0, -4.0 + absf(i - 1) * 5.0)
			var wave := sin(phase * 11.0 + i * 2.2)
			var h := 28.0 - absf(i - 1) * 8.0 + wave * 4.0
			var tip := foot + Vector2(wave * 6.0 - 4.0, -h)
			# Monotone edges in height keep the cel shape simple even as it dies down.
			var f := PackedVector2Array([foot + Vector2(-7, 2),
				foot + Vector2(-9, -h * 0.30), foot + Vector2(tip.x - foot.x - 4, -h * 0.67),
				tip, foot + Vector2(tip.x - foot.x + 6, -h * 0.67),
				foot + Vector2(9, -h * 0.30), foot + Vector2(6, 2)])
			for j in f.size():
				f[j] = foot.lerp(f[j], strength)
			draw_colored_polygon(f, Color("#db5578"))
			for j in f.size():
				f[j] = foot.lerp(f[j], 0.77) + Vector2(1, -0.5)
			draw_colored_polygon(f, Color("#ff914d"))
			for j in f.size():
				f[j] = foot.lerp(f[j], 0.62)
			draw_colored_polygon(f, Color("#ffe585"))
			var drift := fposmod(phase * 1.65 + float(i) * 0.31, 1.0)
			var ember := tip + Vector2(-8.0 * drift + wave, -18.0 * drift)
			draw_circle(ember, 2.0 * (1.0-drift) * strength, Color(1.0, 0.83, 0.40, 1.0-drift), true, -1.0, true)


var bodies: Array[Node] = []
var shot: Portion
var fx := Effect.new()
var clock := -1.0
var element := Effect.Element.FIRE
var _reacted := false
var _receiver: Node2D
var electric := preload("res://scripts/skeleton/electric_discharge_2d.gd").new()
var gust := Gust.new()
var _gust_origin := Vector2.ZERO
var _gust_end := Vector2.ZERO
var aim := Vector2.ZERO
var aim_height := 0.0
var impact_clock := -1.0
var impact_pos := Vector2.ZERO
var terminal: StringName = &""
var last_receiver: StringName = &""
var releases := 0
var _head := Vector2.ZERO
var _travel := Vector2.ZERO
var _start := Vector2.ZERO
var _air_age := 0.0
var _sprites := {}
var _outlines := {}
var _cues := {}

func _ready() -> void:
	fx.z_index = 3
	add_child(fx)
	add_child(electric)
	gust.hide()
	add_child(gust)

func add_target(body: Node2D, art: Texture2D) -> void:
	bodies.append(body)
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.position.y = -art.get_height() * 0.5 + 6.0
	body.add_child(sprite)
	body._marker.hide()
	_sprites[body] = sprite
	var pixels := art.get_image()
	if pixels != null:
		var bitmap := BitMap.new()
		bitmap.create_from_image_alpha(pixels, 0.48)
		_outlines[body] = bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, pixels.get_size()), 2.2)
	var cue := BurnCue.new()
	cue.position = Vector2(5,-art.get_height()*0.72)
	body.add_child(cue)
	_cues[body] = cue

func point_for_click(projected: Vector2) -> Vector3:
	# Depth comes from the visible body, not the minimap or HUD. This
	# only chooses an aim plane; the projectile can still be blocked or miss.
	for body in bodies:
		if not is_instance_valid(body) or not body.visible or body.stowed:
			continue
		var art: Sprite2D = _sprites[body]
		if art.get_rect().has_point(art.to_local(projected)):
			var h: float = body.motion.elevation + body.body_height() * 0.42
			return Vector3(projected.x, projected.y + h, h) if absf(projected.y + h - body.position.y) <= body.foot_radius() \
				else Vector3(projected.x, body.position.y, clampf(body.position.y - projected.y, body.motion.elevation, body.motion.elevation + body.body_height() - 3.0))
	return Vector3(projected.x, projected.y, 0.0)

func can_start(magic: RefCounted, mana: float) -> bool:
	return clock < 0.0 and not is_instance_valid(shot) and _has_budget(magic, mana, magic.selected)

func _has_budget(magic: RefCounted, mana: float, spell_index: int) -> bool:
	return spell_index in IMPLEMENTED and magic.selected == spell_index \
		and magic.cooldowns[spell_index] <= 0.0 and mana >= float(Magic.SPELLS[spell_index]["mana"])

func begin(target: Vector3, origin: Vector2, spell_index: int) -> bool:
	var ray := Vector2(target.x, target.y) - origin
	if not target.is_finite() or ray.x < MIN_AIM or absf(ray.y) > ray.x * 0.65:
		return false # Only the reviewed east swing is playable.
	element = spell_index
	aim = Vector2(target.x, target.y)
	aim_height = target.z
	clock = 0.0
	impact_clock = -1.0
	fx.clear()
	return true

func cancel_windup() -> void:
	if clock >= 0.0 and clock < RELEASE:
		clock = -1.0
		fx.clear()

func advance(active_time: float, world: Node, may_cast: bool) -> float:
	var spent := 0.0
	if clock >= 0.0:
		if clock < RELEASE and (not may_cast or not _has_budget(world.magic, world.mana, element)):
			cancel_windup()
		else:
			var before := clock
			clock += active_time
			if before < RELEASE and clock >= RELEASE:
				var tip: Vector2 = world.moon.show_east_cast(1, world.actor.motion.elevation)
				spent = _release(world, tip)
			if clock >= RECOVER:
				clock = -1.0
			elif clock < RELEASE:
				var tip: Vector2 = world.moon.show_east_cast(0, world.actor.motion.elevation)
				var p: Vector2 = world.actor.position + tip - Vector2(0, world.actor.motion.elevation)
				fx.present(element, p, p + Vector2.RIGHT, clock / RELEASE, 0.0, -1.0)
			else:
				world.moon.show_east_cast(1 if clock < FOLLOW else 2, world.actor.motion.elevation)
	for body in bodies:
		if is_instance_valid(body):
			Thermal.tick_body(body, active_time)
			electric.tick_body(body, active_time)
	electric.tick_body(world.actor, active_time)
	electric.tick(active_time)
	_update_effect(active_time)
	return spent

func _release(world: Node, tip: Vector2) -> float:
	var caster: SkeletonElevationBody2D = world.actor
	var origin := caster.position + Vector2(tip.x, 0.0)
	var height := caster.motion.elevation - tip.y
	var planar := aim - origin
	var speed := AIR_SPEED * 1.65 if element == Effect.Element.BOLT else AIR_SPEED
	var duration := clampf(planar.length() / speed, 0.095, MAX_FLIGHT)
	var drag := SkeletonElevationBody2D.AIR_DRAG
	var time_with_drag := (1.0 - exp(-drag * duration)) / drag
	var shot_velocity := (planar / time_with_drag).limit_length(speed)
	var vertical := (aim_height - height) / duration + SkeletonElevationBody2D.GRAVITY * duration * 0.5
	var spell: Dictionary = Magic.SPELLS[element]
	world.magic.cooldowns[element] = float(spell["cooldown"])
	releases += 1
	terminal = &""
	last_receiver = &""
	_reacted = false
	_receiver = null
	electric.home = world
	_air_age = 0.0
	_head = origin - Vector2(0, height)
	_start = _head
	_travel = Vector2(shot_velocity.x, shot_velocity.y - vertical)
	# Don't teleport the portion past a thin wall between shoulder and tip.
	var launch_distance := caster.position.distance_to(origin)
	var steps := maxi(1, ceili(launch_distance / 3.0))
	for step in range(1, steps + 1):
		var check := caster.position.lerp(origin, float(step) / steps)
		if not caster.fits_walls_at(check, height, 2.5):
			_finished(&"wall", Vector3(check.x, check.y, height), null)
			_gust_origin = _start
			_gust_end = impact_pos
			return float(spell["mana"])
	if element == Effect.Element.WIND:
		_release_gust(world, caster, caster.position.direction_to(aim), height)
		return float(spell["mana"])
	shot = Portion.new()
	shot.reflects = false
	shot.process_physics_priority = -1
	shot.surfaces = world._surfaces
	shot.walls = world._walls
	shot.hit_body = _find_body
	shot.landed = _apply_contact
	shot.effects = [{"id": spell["effect"], "value": world.magic.power(element)}]
	shot.flight_ended.connect(_finished)
	add_child(shot)
	shot._marker.hide()
	shot.launch_velocity(origin, height, shot_velocity, vertical, caster.motion.snapshot()["anchor"])
	return float(spell["mana"])

func _release_gust(world: Node, caster: SkeletonElevationBody2D, heading: Vector2, visual_height: float) -> void:
	var ground_origin := caster.position
	var force_height := caster.motion.elevation + 10.0
	gust.home = world
	gust.release_at(Vector3(ground_origin.x, ground_origin.y, force_height),
		heading, caster, world.magic.power(element))
	var end := ground_origin
	for distance in range(6, int(Gust.REACH) + 1, 6):
		var point := ground_origin + heading * distance
		if not caster.fits_walls_at(point, force_height, 2.5):
			break
		end = point
	_gust_origin = _start
	_gust_end = end - Vector2(0.0, visual_height)
	terminal = &"gust"
	impact_clock = 0.0


func _find_body(from: Vector3, finish: Vector3, _reflected: bool, _effects: Array) -> Node:
	var found: Node
	var best := INF
	for body in bodies:
		if not is_instance_valid(body) or not body.visible or body.stowed:
			continue
		var distance := Portion.body_contact_distance(body, from, finish)
		if distance < best:
			best = distance
			found = body
	return found

func _apply_contact(effects: Array, body: Node, _contact: Vector2, _water: Node, _height: float, _heading: Vector2) -> bool:
	if not is_instance_valid(body):
		return false
	var effect: String = effects[0]["id"]
	if effect == "ELECTRO":
		_reacted = electric.can_start(body, null)
		if _reacted:
			electric.pulse(body, body.position, null, int(effects[0]["value"]))
		return _reacted
	if effect == "ICE" and not Thermal.can_chill(body):
		return false
	if not body.get_parameter("alive") and not Thermal.accepts_inactive(body, effect):
		return false
	var previous: Dictionary = body.thermal_state.duplicate()
	Thermal.apply(body, effect, int(effects[0]["value"]))
	_reacted = previous != body.thermal_state
	return _reacted

func _finished(reason: StringName, p: Vector3, body: Node) -> void:
	terminal = reason
	_receiver = body
	last_receiver = StringName(body.entity_id) if is_instance_valid(body) else &""
	impact_pos = Vector2(p.x, p.y - p.z)
	if reason in [&"body", &"wall", &"ground"]:
		impact_clock = 0.0
	else:
		fx.clear()

func _update_effect(delta: float) -> void:
	if impact_clock >= 0.0:
		var burning := false
		for body in bodies:
			if is_instance_valid(body) and body.entity_id == last_receiver:
				burning = body.thermal_state.get("mode") == "burn"
		if element == Effect.Element.FIRE:
			fx.present_fire_contact(impact_pos, impact_clock, burning)
		elif element == Effect.Element.WIND:
			var progress := minf(1.0, 0.23 + impact_clock / 0.13)
			fx.present(element, _gust_origin, _gust_end, 0.0, progress, impact_clock)
		elif element == Effect.Element.BOLT:
			fx.target_outline = _outline(_receiver) if _reacted else PackedVector2Array()
			fx.present(element, _start, impact_pos, 0.0, 1.0, impact_clock)
		else:
			fx.present(element, impact_pos - _travel.normalized() * 40.0, impact_pos, 0.0, 1.0, impact_clock)
		impact_clock += delta
		var duration := 1.34 if element == Effect.Element.ICE else 0.48
		if impact_clock > duration:
			impact_clock = -1.0
			fx.clear()
	elif is_instance_valid(shot) and not shot.is_queued_for_deletion():
		var p := shot.projected_position()
		if p.distance_squared_to(_head) > 0.2:
			_travel = p - _head
		_head = p
		_air_age += delta
		fx.target_outline.clear()
		if element == Effect.Element.BOLT:
			fx.present(element, _start, p, 0.0, 1.0, -1.0)
		else:
			fx.present_projectile(element, p, _travel, _air_age / 0.32, p.distance_to(_start))

	for body in bodies:
		if not is_instance_valid(body):
			continue
		var sprite: Sprite2D = _sprites[body]
		var cue: BurnCue = _cues[body]
		var burning: bool = body.thermal_state.get("mode") == "burn"
		cue.strength = clampf(float(body.thermal_state.get("remaining", 0.0)) * 2.8, 0.0, 1.0) if burning else 0.0
		cue.phase = cue.phase + delta if burning else 0.0
		var tint: Color = body.get_parameter("color") if body.record.category == "fox" else Color.WHITE
		if body.thermal_state.get("mode") == "frozen":
			tint = tint.lerp(Color("#a3e6ff"), 0.62)
		sprite.modulate = tint.lerp(Color("#ffc68e"), cue.strength * 0.52)
		cue.queue_redraw()
		body.queue_redraw()

func _outline(body: Node2D) -> PackedVector2Array:
	var outline := PackedVector2Array()
	if not is_instance_valid(body) or not _outlines.has(body):
		return outline
	var sprite: Sprite2D = _sprites[body]
	var polygons: Array = _outlines[body]
	var largest := PackedVector2Array()
	for polygon in polygons:
		if polygon.size() > largest.size():
			largest = polygon
	for point in largest:
		outline.append(to_local(sprite.to_global(sprite.get_rect().position + point)))
	return outline
