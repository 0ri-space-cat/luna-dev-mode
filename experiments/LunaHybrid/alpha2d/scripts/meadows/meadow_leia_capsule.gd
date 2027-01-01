extends Node
## Stores the same registered creature. Capture and release commit only after
## the capsule reaches its target; an invalid landing never discards a creature.
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const REACH := 216.0
const MotionFX = preload("res://alpha2d/scripts/meadows/meadow_capsule_motion.gd")
const FLIGHT_TIME := .38
const TRANSFER_TIME := .67
const RECALL_TIME := .30
var view: Node
var body: Body
var transfer_body:Body # while a real capture/release animation owns the target
var _arc: MotionFX
var _flight: Tween
var _ground_icon:Sprite2D
var _ground_alpha:=1.0


func occupied() -> bool:
	return is_instance_valid(body) and body.stowed


func busy() -> bool:
	return is_instance_valid(_arc)


func held() -> bool:
	return is_instance_valid(view) and view.hud.active_tool() == "tamagotchi" and view.tool_is_carried("tamagotchi")


func _can_throw() -> bool:
	return held() and not get_tree().paused and view._can_use_scene_controls() \
		and view._drag_id.is_empty() and not view.hud.catalog_open \
		and view.observer.luna_eyes_open and not view.actor.is_attached() and not view._selected_pocket()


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


func use_ground(source:Dictionary,target:Body,landing:Vector2)->bool:
	if source.get("id")!="tamagotchi" or not view.rift.source_live(source) or busy() or not view.pause_world.mode.is_empty():return false
	if occupied():
		var pet:=body
		var height:float=source.height
		if not _safe(pet,landing,height,source):return false
		_throw(pet,true,landing,height,func():return occupied() and body==pet and _safe(pet,landing,height,source),_release.bind(pet,landing,height,source),source)
		return true
	if not _can_capture(target,source):return false
	_throw(target,false,Vector2.INF,0.,_can_capture.bind(target,source),_capture.bind(target,source),source)
	return true

# The storage contract is shared with profile validation. An awakened
# object is a creature at runtime; food, drink and the controlled player
# remain outside the capsule's supported physical-body classes.
static func supports_kind(category: String) -> bool:
	return category in ["fox","turtle","cat","emot","prop"]


func _can_capture(candidate: Body,source:Dictionary={}) -> bool:
	if not is_instance_valid(candidate) or candidate == view.actor or candidate.is_queued_for_deletion() \
		or not supports_kind(candidate.record.category) or not candidate.record.has_role("CREATURE") or not candidate.get_parameter("alive") \
		or candidate.accepts_player_input() or candidate.stowed or candidate.vortex_captured \
		or candidate.is_attached() or candidate.has_passenger() or candidate.magic_stasis_remaining > 0.0:
		return false
	# During intake the animation hides only the source sprite while echo
	# renders it. Do not mistake that visual handoff for a lost target.
	var projected := is_instance_valid(_arc) and _arc._art_hidden and _arc._art_was_visible \
		and candidate.is_visible_in_tree() and not candidate.has_meta(&"antimemetic_fixed") \
		and is_instance_valid(_arc.artist) and _arc.artist.get_parent() == candidate
	if (not projected and not view._hack_body_visible(candidate)) or candidate.get_world_location_id() != view._entity_location(view.actor.position):
		return false
	if not source.is_empty():
		return view.rift.source_live(source) and view.rift.ground_line(source,candidate.position,candidate.motion.elevation,REACH+_reach_credit(candidate))
	var gap: Vector2 = candidate.position-view.actor.position
	var h: float = candidate.motion.elevation-view.actor.motion.elevation
	var offset := maxf(0.0, gap.length() - _reach_credit(candidate))
	if Vector2(offset,h).length_squared() > REACH * REACH:
		return false
	# For an oversized creature, reach its near edge rather than penalising
	# the player for the centre being farther inside its solid footprint.
	var edge: Vector2 = view.actor.position + gap.normalized() * offset
	return view.actor._clear_step(edge,minf(view.actor.motion.elevation,candidate.motion.elevation),candidate)


func _reach_credit(pet: Body) -> float:
	# Leave ordinary animals on their original reach rule.
	return maxf(0.0, pet.foot_radius() - 32.0)


func _landing(pet: Body, aimed: Vector2, height: float) -> Vector2:
	var rings: Array[float] = [0.0,18.0,35.0,57.0]
	var credit := _reach_credit(pet)
	if credit > 0.0:
		rings.append_array([57.0+credit*.43,57.0+credit*.86])
	var directions := 12 if credit > 0.0 else 8
	for radius: float in rings:
		for i in (1 if is_zero_approx(radius) else directions):
			var spot := aimed + Vector2.from_angle(i*TAU/float(directions))*radius
			if _safe(pet,spot,height): return spot
	return Vector2.INF


func _safe(pet: Body, spot: Vector2, height: float,source:Dictionary={}) -> bool:
	if not source.is_empty():
		return view.rift.source_live(source) and spot.is_finite() and view.rift.ground_line(source,spot,height,REACH+_reach_credit(pet)) and view.utility_artifacts.portals._arrival_safe(pet,spot,height,1.,0.,source.location,true)
	var credit := _reach_credit(pet)
	var reach := REACH+credit
	if not spot.is_finite() or view.actor.position.distance_to(spot) >= reach \
			or view._entity_location(spot) != view.actor.location_id \
			or absf(height-view.actor.motion.elevation) >= 2.0:
		return false
	var head:=pet.placement_headroom(spot,height,pet.body_size,true)
	return is_finite(head) and view._can_drop_at(pet,spot,height,reach if credit>0. else view.WandPolicy.REACH_PX,null,head)


func cancel_throw() -> void:
	transfer_body=null
	if is_instance_valid(_ground_icon):_ground_icon.modulate.a=_ground_alpha
	_ground_icon=null
	if _flight != null:
		_flight.kill()
		_flight = null
	if is_instance_valid(_arc):
		_arc.restore_art()
		_arc.hide()
		_arc.queue_free()
	_arc = null


func _hand(side: float) -> Vector2:
	if is_instance_valid(view.moon) and view.moon.has_hand_grip():
		return view.moon.to_global(view.moon.right_hand_grip())
	return view.actor.global_position + Vector2(side * 13.0,-view.actor.motion.elevation - 59.0)


func _throw(pet: Body, releasing: bool, landing: Vector2, height: float,
		still_valid: Callable, done: Callable,source:Dictionary={}) -> void:
	transfer_body=pet
	view.fire.cancel_windup()
	view._clear_target_preview()
	var physical_ground:bool=not source.is_empty() and not bool(source.get("held",false))
	var origin_x:float=source.point.x if physical_ground else view.actor.global_position.x
	var side := 1.0 if (landing.x if releasing else pet.global_position.x) >= origin_x else -1.0
	var hand:=func()->Vector2:
		return _ground_icon.global_position if physical_ground and is_instance_valid(_ground_icon) else _hand(side)
	var activation:=func()->bool:return _can_throw() if source.is_empty() else view.rift.source_live(source)
	var ground_width:=0.
	if physical_ground:
		_ground_icon=view._showcase_ground["tamagotchi"].icon
		_ground_alpha=_ground_icon.modulate.a
		_ground_icon.modulate.a=0.
		ground_width=_ground_icon.texture.get_width()*absf(_ground_icon.global_scale.x)
	if not physical_ground:
		view.face_tool_target(landing if releasing else pet.position)
	var start:Vector2=hand.call()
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
		return activation.call() and still_valid.call()
	_arc = MotionFX.new()
	# The effect takes world transforms; the field itself may carry a canvas
	# transform. Never move or resize the physics body as part of animation.
	view.layer.add_child(_arc)
	_arc.top_level = true
	_arc.setup(view.utility_artifacts.tool_colors.ball_texture(releasing))
	var first_endpoint: Vector2 = endpoint.call()
	_arc.fly(start, first_endpoint, 0.0, side,ground_width)
	# An idle-process tween samples the render clock, not the physics tick.
	# The gameplay commit remains at the exact end of the transfer.
	var last := {
		"age": 0.0, "endpoint": first_endpoint, "hand":start, "frame": Transform2D.IDENTITY,
		"foot":Vector2.ZERO, "started":false, "committed":false
	}
	var contact_time := FLIGHT_TIME + TRANSFER_TIME
	var total := contact_time + RECALL_TIME
	# All parts sample the same elapsed time. The position and speed of the
	# closed ball agree at joins, regardless of which frame crosses them.
	_flight = _arc.create_tween().set_process_mode(Tween.TWEEN_PROCESS_IDLE)
	_flight.tween_method(func(age: float):
		if not activation.call() or (not last.committed and not can_continue.call()):
			cancel_throw()
			return
		var dt := age - float(last.age)
		last.age = age
		if not last.started:
			var aim: Vector2 = endpoint.call()
			last.endpoint = Vector2(last.endpoint).lerp(aim, 1.0 - exp(-dt * 22.0))
		if age < FLIGHT_TIME:
			_arc.fly(start, last.endpoint, age / FLIGHT_TIME, side,ground_width)
			return
		if not last.started:
			last.started = true
			var art: Sprite2D = view._visual_for_target(pet.entity_id)
			if is_instance_valid(art):
				last.frame = art.global_transform
				last.foot = pet.global_position - Vector2(0,pet.motion.elevation)
				var shadow := pet.get_meta(&"meadow_ground_contact") as Sprite2D if pet.has_meta(&"meadow_ground_contact") else null
				_arc.project(art,not releasing,shadow,last.foot)
				if releasing:
					var new_head:=pet.placement_headroom(landing,height,pet.body_size,true)
					if is_finite(new_head) and not is_equal_approx(new_head,pet.body_height()):
						var spec:Dictionary=art.capsule_pose_spec(new_head) if art.has_method("capsule_pose_spec") else {}
						_arc.project_destination(spec,new_head,last.foot,pet.body_height())
		if age < contact_time:
			var foot: Vector2 = ground.call()
			var frame: Transform2D = last.frame
			frame.origin += foot - Vector2(last.foot)
			_arc.exchange(last.endpoint,frame,center.call(),foot,pet.foot_radius() * 2.0,releasing,(age - FLIGHT_TIME) / TRANSFER_TIME)
			return
		if not last.committed:
			if not done.call():
				cancel_throw()
				return
			last.committed = true
			_arc.restore_art()
			last.hand = hand.call()
			if physical_ground:
				_arc.ball.texture=view.utility_artifacts.tool_colors.ball_texture(occupied())
				_arc._scale=38./float(_arc.ball.texture.get_width())
		last.hand = Vector2(last.hand).lerp(hand.call(), 1.0 - exp(-dt * 27.0))
		_arc.recall(last.endpoint,last.hand,(age - contact_time) / RECALL_TIME, side,ground_width)
	,0.0,total,total)
	_flight.tween_callback(cancel_throw)


func _capture(target: Body,source:Dictionary={}) -> bool:
	if occupied() or not _can_capture(target,source): return false
	body = target
	view._forget_item_portal_trace(target)
	view._clear_target_preview()
	target.set_stowed(true)
	view.utility_artifacts.refresh_tool_appearance()
	return true


func _release(target: Body, spot: Vector2, height: float,source:Dictionary={}) -> bool:
	if not occupied() or target != body or not _safe(target,spot,height,source): return false
	var was_squeezed:=target.is_squeezed()
	var head:=target.placement_headroom(spot,height,target.body_size,true)
	if not is_finite(head) or not target.motion.start_on_safe_support(spot,height,target.surfaces): return false
	view._forget_item_portal_trace(target)
	target.position = spot
	target.location_id = view._entity_location(spot)
	target.autonomous_destination = Vector2.INF
	target.apply_placement_headroom(head)
	target._sync_projection()
	target.set_stowed(false)
	if target.has_meta(&"antimemetic_physical"):view.utility_artifacts.antimemetic.present(0.0)
	if target.begin_loaf_rebound(was_squeezed):
		var art:Sprite2D=view._visual_for_target(target.entity_id)
		if is_instance_valid(art) and art.has_method("sync_capsule_release_pose"):art.sync_capsule_release_pose()
	body = null
	view.utility_artifacts.refresh_tool_appearance()
	if not source.is_empty():view.rift.call_deferred("affected_body",target.entity_id)
	return true
