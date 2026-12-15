extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _key(world: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	world._input(event)


func _click(world: Node, at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	world._input(event)


func _test() -> void:
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var actor = world.actor
	actor.position = Vector2(692,505)
	actor.motion.reset_on_surface(actor.position,0.0)
	world.cam.position_smoothing_enabled = false
	await physics_frame
	await physics_frame
	assert(world.hud.activate_tool("camera"))
	_key(world,KEY_E)
	assert(world.utility_artifacts.camera_locked and not world.utility_artifacts.has_window())
	var anchor: Vector2 = world.cam.position
	var origin: Vector2 = actor.position
	world.set_test_input(Vector2.RIGHT)
	for i: int in 34: await physics_frame
	assert(actor.position.x > origin.x+18.0 and world.cam.position.is_equal_approx(anchor))
	world.set_test_input(Vector2.ZERO)
	_key(world,KEY_HOME)
	assert(not world.utility_artifacts.camera_locked and actor.accepts_player_input())
	await physics_frame
	assert(not world.cam.position.is_equal_approx(anchor))
	assert(world.hud.activate_tool("gravity-gun"))
	var donut = world.entities.get_entity("DONUT")
	world.hud.bag_open = true
	var pocket: int = world.hud.items.find("DONUT")
	var pocket_screen: Vector2 = world.hud.screen(world.hud.slot_rect(pocket).get_center())
	var dest := Vector2.INF
	var target := Vector2.INF
	for heading: int in 32:
		var candidate: Vector2 = actor.position + Vector2.from_angle(heading*TAU/32) * 84.0
		var point: Vector2 = world.get_viewport().get_canvas_transform() * candidate
		if world._can_drop_at(donut,candidate,0.0) and world.hud.hit(point).is_empty():
			dest = candidate
			target = point
			break
	assert(dest.is_finite())
	_click(world,pocket_screen,true)
	_click(world,target,false)
	world.hud.bag_open = false
	for i: int in 100:
		await physics_frame
		if donut.motion.grounded: break
	assert(not donut.stowed and donut.motion.grounded)
	var sprite: Sprite2D = world._visual_for_target("DONUT")
	var from: float = actor.position.distance_to(donut.position)
	_click(world,sprite.get_global_transform_with_canvas().origin,true)
	assert(world.utility_artifacts._pull_cooldown > .0 and not world.utility_artifacts.has_window())
	for i: int in 13: await physics_frame
	assert(actor.position.distance_to(donut.position) < from - 5.0)
	print("MEADOWS CAMERA AND PULL OK — lock/return with live player input; aimed real loose body, no modal")
	world.queue_free()
	await process_frame
	quit(0)
