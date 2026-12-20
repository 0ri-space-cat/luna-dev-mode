extends Node
## Stores the same registered creature. Capture and release commit only after
## the capsule reaches its target; an invalid landing never discards a creature.
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Care = preload("res://scripts/skeleton/leia_capsule_care.gd")
const Art = preload("res://scripts/meadows/leia_capsule_art.gd")
const REACH := 216.0
const ACTION_TIME := .24
var view: Node
var body: Body
var personal: Body
var care := Care.new()
var portrait: Texture2D
var portrait_skin: Material
var portrait_tint := Color.WHITE
var _arc: Sprite2D
var _flight: Tween


func occupied() -> bool:
	return is_instance_valid(body) and body.stowed


func busy() -> bool:
	return is_instance_valid(_arc)


func held() -> bool:
	return is_instance_valid(view) and view.hud.active_tool() == "tamagotchi" and view.tool_is_carried("tamagotchi")


func aim(screen: Vector2) -> Body:
	if occupied() or busy() or not held() or not screen.is_finite() 			or not view.observer.luna_eyes_open or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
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
	if not held() or busy() or not screen.is_finite() or not view._can_use_scene_controls() 			or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
		return false
	if occupied():
		var anchor: Vector2 = view.get_viewport().get_canvas_transform().affine_inverse() * screen
		var height: float = view.actor.motion.elevation
		anchor.y += height
		var point := _landing(body,anchor,height)
		if not point.is_finite(): return false
		_throw(point-Vector2(0,height),true,_release.bind(body,point,height))
		return true
	var target := aim(screen)
	if target == null: return false
	_throw(target.position-Vector2(0,target.motion.elevation+target.body_height()*.48),false,_capture.bind(target))
	return true


func _can_capture(candidate: Body) -> bool:
	if not is_instance_valid(candidate) or candidate == view.actor or candidate.is_queued_for_deletion() 			or not candidate.record.has_role("CREATURE") or not candidate.get_parameter("alive") 			or candidate.accepts_player_input() or candidate.stowed or candidate.vortex_captured 			or candidate.is_attached() or candidate.has_passenger() or candidate.magic_stasis_remaining > 0.0:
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
	return spot.is_finite() and view.actor.position.distance_to(spot) < REACH 		and view._entity_location(spot) == view.actor.location_id 		and absf(height-view.actor.motion.elevation) < 2.0 and view._can_drop_at(pet,spot,height)


func _throw(destination: Vector2, full: bool, done: Callable) -> void:
	view.fire.cancel_windup()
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
		_arc.position = start.lerp(destination,t)-Vector2(0,sin(t*PI)*34.0)
		_arc.rotation = sin(t*PI)*.4
	,0.0,1.0,ACTION_TIME)
	_flight.tween_callback(func():
		_arc.queue_free()
		_arc = null
		if held() and view._can_use_scene_controls(): done.call()
	)


func _capture(target: Body) -> void:
	if occupied() or not _can_capture(target): return
	var visual: Sprite2D = view._visual_for_target(target.entity_id)
	portrait = Art.portrait(target,visual)
	portrait_skin = visual.material.duplicate() if is_instance_valid(visual) and visual.material != null else null
	portrait_tint = visual.modulate * visual.self_modulate if is_instance_valid(visual) else Color.WHITE
	body = target
	if care.adopt(target.entity_id) and is_instance_valid(personal) and personal != target:
		personal.set_capsule_care(false)
	personal = target
	_sync_personal()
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
	portrait = null
	portrait_skin = null
	view.hud.queue_redraw()


func _sync_personal() -> void:
	if is_instance_valid(personal):
		personal.set_capsule_care(true,care.energy,care.mood)


func tick(dt: float) -> void:
	if is_instance_valid(personal) and personal.get_parameter("alive"):
		care.advance(dt)
		_sync_personal()


func interact(action: String) -> bool:
	if not occupied() or not body.get_parameter("alive") or not care.interact(action): return false
	if action == "treat": body.heal_body(Care.FEED_HEAL)
	_sync_personal()
	return true
