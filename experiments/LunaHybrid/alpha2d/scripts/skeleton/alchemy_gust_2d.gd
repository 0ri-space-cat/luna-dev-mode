extends Node2D
## A brief impulse in the release direction, using existing body dynamics.

const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Fauna = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const REACH := 150.0
const HEIGHT := 44.0
const WIDTH := 0.48
const MASS_LIMIT := 4.0
const MAX_PUSH_SPEED := 210.0
const FLASH_SECONDS := 0.48

var home: Node
var _origin := Vector2.ZERO
var _heading := Vector2.RIGHT
var _remaining := 0.0
var _radial := false


func release_at(origin: Vector3, heading: Vector2, emitter: Body, power: int, reach: float = REACH, push_scale: float = 1.0, floor_ray: bool = false, filter: Callable = Callable(), slope:float=0.0) -> Array[Body]:
	var struck: Array[Body] = []
	var center := Vector2(origin.x, origin.y)
	var location: String = home._entity_location(center)
	for identity in home.entities.list_ids():
		var body := home.entities.get_entity(identity) as Body
		if not is_instance_valid(body) or body == emitter or home._entity_location(body.position) != location:
			continue
		# A caller with another body registry may supply its own eligibility
		# law. Existing spell and alchemy callers keep the original filter.
		if not (bool(filter.call(body)) if filter.is_valid() else eligible(body)):
			continue
		var offset := body.position - center
		var ahead := offset.dot(heading)
		if ahead < -body.foot_radius() or ahead > reach \
				or absf(offset.cross(heading)) > 18.0 + maxf(ahead, 0.0) * WIDTH:
			continue
		var height := body.motion.elevation + body.body_height() * 0.55
		# The meadow gust stays at its launch height. Body height still gates
		# eligibility but cannot lift the impulse above the rendered wind front.
		# Ground gusts stay horizontal. An explicitly aimed airborne gust
		# follows its real vertical ray and cannot pass through a low ledge
		# simply because the target is down on the floor.
		var axis_height:=origin.z+maxf(ahead,0.0)*slope
		var wall_height:=axis_height if floor_ray else height
		if absf(height-axis_height)>HEIGHT or not Body.segment_clears_walls(origin,Vector3(body.position.x,body.position.y,wall_height),home._walls):
			continue
		var strength := 11.0 * power * push_scale * lerpf(1.0, 0.35, maxf(ahead, 0.0) / reach)
		# Horizontal wind keeps the exact prior slide. Only a genuinely
		# sloped cast supplies a vertical impulse, along the same 3D axis.
		var direction:=Vector3(heading.x,heading.y,slope).normalized()
		var impulse:=direction*minf(strength,body._total_mass()*MAX_PUSH_SPEED)
		body.apply_impulse(Vector2(impulse.x,impulse.y),impulse.z)
		struck.append(body)
	_radial = false
	_origin = center - Vector2(0, origin.z)
	_heading = heading
	_remaining = FLASH_SECONDS
	queue_redraw()
	return struck


func release_radial(origin: Vector3, emitter: Body, power: int, scope_at:Callable=Callable(), filter:Callable=Callable()) -> Array[Body]:
	var struck:Array[Body]=[]
	var center := Vector2(origin.x, origin.y)
	var scene: String = scope_at.call(center) if scope_at.is_valid() else home._phase_scene(center)
	for identity in home.entities.list_ids():
		var body := home.entities.get_entity(identity) as Body
		if not is_instance_valid(body) or body == emitter or body.stowed or not (bool(filter.call(body)) if filter.is_valid() else eligible(body)):
			continue
		if (scope_at.call(body.position) if scope_at.is_valid() else home._phase_scene(body.position))!=scene:continue
		var offset := body.position - center
		var distance := offset.length()
		var height := body.motion.elevation + body.body_height() * 0.55
		if distance <= 0.001 or distance > REACH or absf(height - origin.z) > HEIGHT \
				or not Body.segment_clears_walls(origin, Vector3(body.position.x, body.position.y, height), home._walls):
			continue
		var strength := 16.0 * power * lerpf(1.0, 0.25, distance / REACH)
		if body.apply_impulse(offset.normalized() * minf(strength, body._total_mass() * MAX_PUSH_SPEED)):struck.append(body)
	_radial = true
	_origin = center - Vector2(0, origin.z)
	_remaining = FLASH_SECONDS
	queue_redraw()
	return struck


static func eligible(body: Body) -> bool:
	if not body.visible or body.is_attached() or body.has_passenger() \
			or body._total_mass() > MASS_LIMIT:
		return false
	var category := body.record.category
	return body.get_parameter("pickable") or body is Fauna \
		or category in ["player", "cat", "mouse", "fox", "slime_fox", "trollik", "lizard", "arcane_creature"]


func tick(delta: float) -> void:
	if _remaining <= 0.0 or delta <= 0.0:
		return
	_remaining = maxf(0.0, _remaining - delta)
	queue_redraw()


func clear() -> void:
	_remaining = 0.0
	queue_redraw()


func _draw() -> void:
	if _remaining <= 0.0:
		return
	var progress := 1.0 - _remaining / FLASH_SECONDS
	if _radial:
		var radius := REACH * (0.12 + progress * 0.88)
		draw_arc(_origin, radius, 0.0, TAU, 48, Color(1.0, 0.7, 0.37, 1.0 - progress), 4.0, true)
		draw_circle(_origin, 24.0 * (1.0 - progress), Color(1.0, 0.93, 0.72, 0.5 * (1.0 - progress)))
		return
	var side := _heading.orthogonal()
	for stripe in [-1, 0, 1]:
		var end := _origin + _heading * REACH * (0.22 + progress * 0.78) + side * float(stripe) * (12.0 + progress * 36.0)
		var tail := end - _heading * 28.0 - side * float(stripe) * 6.0
		draw_line(tail, end, Color(0.72, 0.94, 1.0, 0.9 * (1.0 - progress)), 2.0, true)
