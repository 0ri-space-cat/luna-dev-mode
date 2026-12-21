extends Node
## Stores the same registered creature. Capture and release commit only after
## the capsule reaches its target; an invalid landing never discards a creature.
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Art = preload("res://scripts/meadows/leia_capsule_art.gd")
const REACH := 216.0
const MotionFX = preload("res://scripts/meadows/meadow_capsule_motion.gd")
const FLIGHT_TIME := .27
const TRANSFER_TIME := .37
const RECALL_TIME := .14
var view: Node
var body: Body
var _arc: MotionFX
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
		_throw(pet, true, point, height,
			func(): return occupied() and body == pet and _safe(pet,point,height),
			_release.bind(pet,point,height))
		return true
	var target := aim(screen)
	if target == null: return false
	# Commit to this creature, never to whatever later moves under the cursor.
	_throw(target, false, Vector2.INF, 0.0, _can_capture.bind(target),_capture.bind(target))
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
		_arc.restore_art()
		_arc.hide()
		_arc.queue_free()
	_arc = null


func _hand(side: float) -> Vector2:
	return view.actor.global_position + Vector2(side * 13.0,-view.actor.motion.elevation - 59.0)


func _throw(pet: Body, releasing: bool, landing: Vector2, height: float,
		still_valid: Callable, done: Callable) -> void:
	view.fire.cancel_windup()
	view._clear_target_preview()
	var side := 1.0 if (landing.x if releasing else pet.global_position.x) >= view.actor.global_position.x else -1.0
	var start := _hand(side)
	var ground := func() -> Vector2:
		return view.layer.to_global(landing - Vector2(0,height)) if releasing \
			else pet.global_position - Vector2(0,pet.motion.elevation)
	var center := func() -> Vector2:
		return ground.call() - Vector2(0,pet.body_height() * .52)
	var endpoint := func() -> Vector2:
		# A gap from the pet makes the intake direction visible even on a
		# short throw. On release the same gap keeps the ball off the paws.
		if releasing:
			return ground.call() + Vector2(-side * 32.0,-20.0)
		return center.call() + Vector2(-side * (27.0 + minf(pet.foot_radius() * .55, 22.0)),-21.0)
	var can_continue := func() -> bool:
		return _can_throw() and still_valid.call()
	_arc = MotionFX.new()
	# The effect takes world transforms; the field itself may carry a canvas
	# transform. Never move or resize the physics body as part of animation.
	view.layer.add_child(_arc)
	_arc.top_level = true
	_arc.setup(Art.texture(releasing))
	_arc.fly(start, endpoint.call(), 0.0)
	var catch_state := {"frame":Transform2D.IDENTITY,"foot":Vector2.ZERO,"recall":Vector2.ZERO}
	_flight = _arc.create_tween()
	_flight.tween_method(func(t: float):
		if not can_continue.call():
			cancel_throw()
			return
		_arc.fly(start, endpoint.call(), t)
	,0.0,1.0,FLIGHT_TIME)
	_flight.tween_callback(func():
		if not can_continue.call():
			cancel_throw()
			return
		var art: Sprite2D = view._visual_for_target(pet.entity_id)
		if is_instance_valid(art):
			catch_state.frame = art.global_transform
			catch_state.foot = pet.global_position - Vector2(0,pet.motion.elevation)
			_arc.project(art,not releasing)
		catch_state.recall = endpoint.call()
	)
	_flight.tween_method(func(t: float):
		if not can_continue.call():
			cancel_throw()
			return
		var foot: Vector2 = ground.call()
		var frame: Transform2D = catch_state.frame
		frame.origin += foot - Vector2(catch_state.foot)
		_arc.exchange(endpoint.call(),frame,center.call(),foot,pet.foot_radius() * 2.0,releasing,t)
	,0.0,1.0,TRANSFER_TIME)
	_flight.tween_callback(func():
		if not can_continue.call():
			cancel_throw()
			return
		catch_state.recall = endpoint.call()
		if not done.call():
			cancel_throw()
			return
		_arc.restore_art()
	)
	_flight.tween_method(func(t: float):
		if not _can_throw():
			cancel_throw()
			return
		_arc.recall(catch_state.recall,_hand(side),t)
	,0.0,1.0,RECALL_TIME)
	_flight.tween_callback(cancel_throw)


func _capture(target: Body) -> bool:
	if occupied() or not _can_capture(target): return false
	body = target
	view._forget_item_portal_trace(target)
	view._clear_target_preview()
	target.set_stowed(true)
	view.hud.queue_redraw()
	return true


func _release(target: Body, spot: Vector2, height: float) -> bool:
	if not occupied() or target != body or not _safe(target,spot,height): return false
	if not target.motion.start_on_safe_support(spot,height,target.surfaces): return false
	view._forget_item_portal_trace(target)
	target.position = spot
	target.location_id = view._entity_location(spot)
	target.autonomous_destination = Vector2.INF
	target._sync_projection()
	target.set_stowed(false)
	body = null
	view.hud.queue_redraw()
	return true
