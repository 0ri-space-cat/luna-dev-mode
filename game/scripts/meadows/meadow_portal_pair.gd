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
# Entries belong to a live node, not to the mouth or the player controller.
var _travelers: Dictionary = {}
var _flash := 0.0
var _phase := 0.0


func setup(owner_view: Node) -> void:
	view = owner_view
	z_index = -1 # A floor effect, never painted over a traveler.


## Bit 0 = blue; bit 1 = amber. Both set means the link is ready.
func pair_mask() -> int:
	return int(_points[0].is_finite()) + 2 * int(_points[1].is_finite())


func clear_pair() -> void:
	_points = [Vector3.INF,Vector3.INF]
	next_slot = 0
	_travelers.clear()
	_flash = 0.0
	pair_changed.emit(0)
	queue_redraw()


func place_at_screen(screen: Vector2, slot := -1) -> bool:
	if not is_instance_valid(view) or not screen.is_finite() or not view._can_use_scene_controls() \
			or view.hud.active_tool() != "portal-gun" or not view.tool_is_carried("portal-gun") \
			or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
		return false
	var body := view.actor as Body
	if not _eligible(body) or not body.accepts_player_input():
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
	reset_traveler_trace()
	pair_changed.emit(pair_mask())
	queue_redraw()
	return true


func reset_traveler_trace() -> void:
	# A placement or rewind is a jump in state, not a physical crossing.
	_travelers.clear()


func tick(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(view):
		return
	_flash = maxf(0.0,_flash-delta)
	_phase = fposmod(_phase+delta * 1.50,TAU)
	var mask := pair_mask()
	if mask != 0:
		queue_redraw()
	if mask != 3:
		_travelers.clear()
		return
	var current: Dictionary = {}
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if not _eligible(body):
			continue
		var token := body.get_instance_id()
		var point := body.position
		var prior: Dictionary = _travelers.get(token,{})
		var latched: bool = prior.get("latched",false)
		if latched:
			latched = _points.any(func(p): return point.distance_to(_planar(p)) <= MOUTH+8.0)
		elif not prior.is_empty() and _step_through(body,prior["point"],prior["height"]):
			latched = true
		current[token] = {"point":body.position,"height":body.motion.elevation,"latched":latched}
	_travelers = current


func _step_through(body: Body, previous: Vector2, previous_height: float) -> bool:
	var point := body.position
	if previous.is_equal_approx(point):
		return false
	for slot: int in 2:
		var start := _points[slot]
		if absf(body.motion.elevation-start.z) > 2.0 or absf(previous_height-start.z) > 2.0:
			continue
		var mouth := _planar(start)
		if previous.distance_to(mouth) <= MOUTH 				or Geometry2D.get_closest_point_to_segment(mouth,previous,point).distance_to(mouth) > MOUTH:
			continue
		var end := _points[1-slot]
		var exit := _planar(end)
		if not _arrival_safe(body,exit,end.z):
			continue
		# A floor crossing resets support only; the same body, planar
		# momentum, gravity, inventory identity and behavior all survive.
		body.position = exit
		body.motion.reset_on_surface(exit,end.z)
		body.location_id = view._entity_location(exit)
		body._sync_projection()
		_flash = .22
		traversed.emit(slot)
		queue_redraw()
		return true
	return false


func _eligible(body: Body) -> bool:
	return is_instance_valid(body) and body.is_visible_in_tree() and not body.stowed 		and not body.vortex_captured and not body.ghost_phased and body.motion.grounded 		and not body.is_attached() and not body.has_passenger()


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
