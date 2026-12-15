extends Node2D
## Meadows-only floor pair. Acquisition, platform settings and address travel belong to the caller.
signal pair_changed(mask: int)
signal traversed(from_slot: int)

const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const COLORS := [Color("#77cfff"), Color("#ffc36f")]
const MOUTH := 24.0
const SPACING := 64.0

var view: Node
var next_slot := 0
var _points: Array[Vector3] = [Vector3.INF,Vector3.INF]
var _previous := Vector2.INF
var _previous_height := INF
var _latched := false
var _flash := 0.0
var _phase := 0.0


func setup(owner_view: Node) -> void:
	view = owner_view
	z_index = 1


## Bit 0 = blue; bit 1 = amber. Both set means the link is ready.
func pair_mask() -> int:
	return int(_points[0].is_finite()) + 2 * int(_points[1].is_finite())


func clear_pair() -> void:
	_points = [Vector3.INF,Vector3.INF]
	next_slot = 0
	_latched = false
	_previous = Vector2.INF
	_flash = 0.0
	pair_changed.emit(0)
	queue_redraw()


func place_at_screen(screen: Vector2, slot := -1) -> bool:
	if not is_instance_valid(view) or not screen.is_finite() or not view._can_use_scene_controls() \
			or view.hud.active_tool() != "portal-gun" or not view.tool_is_carried("portal-gun") \
			or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
		return false
	var body := view.actor as Body
	if not _eligible(body):
		return false
	var height := body.motion.elevation
	var point := view.get_viewport().get_canvas_transform().affine_inverse() * screen + Vector2(0,height)
	var which := next_slot if slot == -1 else slot
	if which not in [0,1] or point.distance_to(body.position) < MOUTH + body.foot_radius() \
			or not view._can_drop_at(body,point,height) or not _arrival_safe(body,point,height):
		return false
	if _points[1-which].is_finite() and point.distance_to(_planar(_points[1-which])) < SPACING:
		return false
	_points[which] = Vector3(point.x,point.y,height)
	next_slot = 1-which
	_previous = body.position
	_previous_height = height
	pair_changed.emit(pair_mask())
	queue_redraw()
	return true


func reset_traveler_trace() -> void:
	_previous = Vector2.INF
	_latched = true


func tick(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(view):
		return
	_flash = maxf(0.0,_flash-delta)
	_phase = fposmod(_phase+delta * 1.50,TAU)
	if pair_mask() != 0: queue_redraw()
	var body := view.actor as Body
	if not _eligible(body) or pair_mask() != 3:
		_previous = Vector2.INF
		return
	var position_now := body.position
	var height := body.motion.elevation
	if _latched:
		if _points.all(func(p): return position_now.distance_to(_planar(p)) > MOUTH+8.0):
			_latched = false
	elif _previous.is_finite() and not _previous.is_equal_approx(position_now):
		for slot: int in 2:
			var start := _points[slot]
			if absf(height-start.z) > 2.0 or absf(_previous_height-start.z) > 2.0:
				continue
			var foot := Geometry2D.get_closest_point_to_segment(_planar(start),_previous,position_now)
			if _previous.distance_to(_planar(start)) > MOUTH and foot.distance_to(_planar(start)) <= MOUTH:
				var end := _points[1-slot]
				var exit := _planar(end)
				if not _arrival_safe(body,exit,end.z):
					continue
				# reset_on_surface changes only the vertical/support state; retain planar momentum and drive.
				body.position = exit
				body.motion.reset_on_surface(exit,end.z)
				body.location_id = view._entity_location(exit)
				body._sync_projection()
				_latched = true
				_flash = .22
				traversed.emit(slot)
				queue_redraw()
				break
	_previous = body.position
	_previous_height = body.motion.elevation


func _eligible(body: Body) -> bool:
	return is_instance_valid(body) and body.accepts_player_input() and not body.stowed \
		and body.motion.grounded and not body.is_attached() and not body.has_passenger()


func _arrival_safe(body: Body, point: Vector2, height: float) -> bool:
	if body.get_world_location_id() != view._entity_location(point) \
			or not body.motion._has_support(point,height,view._decks,true) or not body._is_dry(point,height) \
			or not body.fits_walls_at(point,height,body.foot_radius()):
		return false
	for id: String in view.entities.list_ids():
		var other := view.entities.get_entity(id) as Body
		if other != null and other != body and not other.stowed \
				and height < other.motion.elevation + other.body_height() \
				and other.motion.elevation < height + body.body_height() \
				and other.position.distance_to(point) < other.foot_radius() + body.foot_radius():
			return false
	return true


func _planar(p: Vector3) -> Vector2:
	return Vector2(p.x,p.y)


func _draw() -> void:
	for slot: int in 2:
		var p := _points[slot]
		if not p.is_finite():
			continue
		var c: Color = COLORS[slot]
		var linked := pair_mask() == 3
		var center := Vector2(p.x,p.y-p.z)
		draw_set_transform(center,0,Vector2(1.0,.48))
		var breath := sin(_phase * 2.0 + slot * PI) * .9
		draw_circle(Vector2.ZERO,MOUTH+8.0+breath,Color(c,.13 if linked else .065),true,-1.0,true)
		draw_circle(Vector2.ZERO,MOUTH+3.0,Color(c,.34 if linked else .18),true,-1.0,true)
		var core := Color("#304574").lerp(c,.33) if slot == 0 else Color("#774060").lerp(c,.24)
		draw_circle(Vector2.ZERO,MOUTH-2.0,Color(core,.91 if linked else .45),true,-1.0,true)
		for ring in 3:
			var radius := MOUTH - 4.0 - 4.7 * ring
			var turn := _phase * (1.0 if ring % 2 == 0 else -1.0) + ring * .9 + slot * PI
			draw_arc(Vector2.ZERO,radius,turn,turn+2.25,28,Color(c,.41 if linked else .22),1.5,true)
		draw_arc(Vector2.ZERO,MOUTH,0,TAU,48,c,3.8,true)
		draw_arc(Vector2.ZERO,MOUTH+1.0,-2.62,-.52,25,Color(c.lerp(Color.WHITE,.74),.88),1.5,true)
		if _flash > 0.0:
			draw_circle(Vector2.ZERO,MOUTH,Color(c,_flash*2.0),true,-1.0,true)
	draw_set_transform(Vector2.ZERO)
