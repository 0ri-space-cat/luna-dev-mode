extends Node
## Stores the same registered creature. Capture and release commit only after
## the capsule reaches its target; an invalid landing never discards a creature.
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Art = preload("res://scripts/meadows/leia_capsule_art.gd")
const REACH := 216.0
const ACTION_TIME := .24
var view: Node
var body: Body
var _arc: Sprite2D
var _flight: Tween


func occupied() -> bool:
	return is_instance_valid(body) and body.stowed


func busy() -> bool:
	return is_instance_valid(_arc)


func held() -> bool:
	return is_instance_valid(view) and view.hud.active_tool() == "tamagotchi" and view.tool_is_carried("tamagotchi")


func _can_throw() -> bool:
	return held() and not get_tree().paused and view._can_use_scene_controls() \
		and view._drag_id.is_empty() and not view.hud.catalog_open \
		and view.observer.luna_eyes_open and not view.actor.is_attached()


func aim(screen: Vector2) -> Body:
	if occupied() or busy() or not _can_throw() or not screen.is_finite() \
		or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
		return null
	var best := INF
	var chosen: Body
	for id in view.entities.list_ids():
		var candidate := view.entities.get_entity(id) as Body
		if not _can_capture(candidate): continue
		var rect: Rect2 = view._hack_pick_rect(candidate)
		if not rect.has_area() or not rect.has_point(screen): continue
		var distance := screen.distance_squared_to(rect.get_center())
		if distance < best:
			best = distance
			chosen = candidate
	return chosen


func use(screen: Vector2) -> bool:
	if not _can_throw() or busy() or not screen.is_finite() \
		or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
		return false
	if occupied():
		var anchor: Vector2 = view.get_viewport().get_canvas_transform().affine_inverse() * screen
		var height: float = view.actor.motion.elevation
		anchor.y += height
		var point := _landing(body,anchor,height)
		if not point.is_finite(): return false
		var pet := body
		_throw(func(): return point-Vector2(0,height), true,
			func(): return occupied() and body == pet and _safe(pet,point,height),
			_release.bind(pet,point,height))
		return true
	var target := aim(screen)
	if target == null: return false
	# Commit to this creature, never to whatever later moves under the cursor.
	_throw(func(): return target.position-Vector2(0,target.motion.elevation+target.body_height()*.48),
		false,_can_capture.bind(target),_capture.bind(target))
	return true


func _can_capture(candidate: Body) -> bool:
	if not is_instance_valid(candidate) or candidate == view.actor or candidate.is_queued_for_deletion() \
		or not candidate.record.has_role("CREATURE") or not candidate.get_parameter("alive") \
		or candidate.accepts_player_input() or candidate.stowed or candidate.vortex_captured \
		or candidate.is_attached() or candidate.has_passenger() or candidate.magic_stasis_remaining > 0.0:
		return false
	var gap: Vector2 = candidate.position-view.actor.position
	var h: float = candidate.motion.elevation-view.actor.motion.elevation
	return Vector3(gap.x,gap.y,h).length_squared() <= REACH*REACH and view._hack_body_reachable(candidate)


func _landing(pet: Body, aimed: Vector2, height: float) -> Vector2:
	for radius: float in [0.0,18.0,35.0,57.0]:
		for i in (1 if is_zero_approx(radius) else 8):
			var spot := aimed + Vector2.from_angle(i*TAU/8.0)*radius
			if _safe(pet,spot,height): return spot
	return Vector2.INF


func _safe(pet: Body, spot: Vector2, height: float) -> bool:
	return spot.is_finite() and view.actor.position.distance_to(spot) < REACH \
		and view._entity_location(spot) == view.actor.location_id \
		and absf(height-view.actor.motion.elevation) < 2.0 and view._can_drop_at(pet,spot,height)


func cancel_throw() -> void:
	if _flight != null:
		_flight.kill()
		_flight = null
	if is_instance_valid(_arc):
		_arc.hide()
		_arc.queue_free()
	_arc = null


func _throw(destination: Callable, full: bool, still_valid: Callable, done: Callable) -> void:
	view.fire.cancel_windup()
	view._clear_target_preview()
	var start: Vector2 = view.actor.position-Vector2(0,view.actor.motion.elevation+58)
	_arc = Sprite2D.new()
	_arc.texture = Art.texture(full)
	_arc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_arc.scale = Vector2.ONE*42.0/float(_arc.texture.get_width())
	_arc.position = start
	_arc.z_index = 12
	view.layer.add_child(_arc)
	_flight = _arc.create_tween()
	_flight.tween_method(func(t: float):
		if not _can_throw() or not still_valid.call():
			cancel_throw()
			return
		var point: Vector2 = destination.call()
		_arc.position = start.lerp(point,t)-Vector2(0,sin(t*PI)*34.0)
		_arc.rotation = sin(t*PI)*.4
	,0.0,1.0,ACTION_TIME)
	_flight.tween_callback(func():
		if not busy(): return
		_arc.queue_free()
		_arc = null
		_flight = null
		if _can_throw() and still_valid.call(): done.call()
	)


func _capture(target: Body) -> void:
	if occupied() or not _can_capture(target): return
	body = target
	view._forget_item_portal_trace(target)
	view._clear_target_preview()
	target.set_stowed(true)
	view.hud.queue_redraw()


func _release(target: Body, spot: Vector2, height: float) -> void:
	if not occupied() or target != body or not _safe(target,spot,height): return
	if not target.motion.start_on_safe_support(spot,height,target.surfaces): return
	view._forget_item_portal_trace(target)
	target.position = spot
	target.location_id = view._entity_location(spot)
	target.autonomous_destination = Vector2.INF
	target._sync_projection()
	target.set_stowed(false)
	body = null
	view.hud.queue_redraw()
