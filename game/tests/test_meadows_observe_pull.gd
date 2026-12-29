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


func _capture(name: String) -> void:
	var proof := OS.get_environment("MEADOWS_PULL_PROOF")
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name+".png")) == OK)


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
	_pull(world,sprite.get_global_transform_with_canvas().origin)
	assert(world.utility_artifacts._pull_cooldown > .0 and not world.utility_artifacts.has_window())
	await _capture("01-пончик-тянется-к-Луне")
	for i: int in 13: await physics_frame
	assert(actor.position.distance_to(donut.position) < from - 5.0)
	_key(world,KEY_F)
	for i: int in 25: await physics_frame
	# Same donut, same location and target distance, but now heavy enough
	# to anchor the beam. The contact must move Luna, not the prop.
	donut._impulse_velocity = Vector2.ZERO
	donut.position = dest
	donut.motion.reset_on_surface(dest,0.0)
	assert(donut.set_parameter("mass",6.0))
	await physics_frame
	await physics_frame
	var start: Vector2 = actor.position
	var anchor_point: Vector2 = donut.position
	_pull(world,sprite.get_global_transform_with_canvas().origin)
	assert(world.utility_artifacts._pull_cooldown > .0)
	await _capture("02-тяжёлый-пончик-тянет-Луну")
	for i: int in 12: await physics_frame
	assert(actor.position.distance_to(anchor_point) < start.distance_to(anchor_point)-5.0)
	assert(donut.position.distance_to(anchor_point) < 1.0 and actor.motion.grounded)
	print("MEADOWS CAMERA AND PULL OK: hold/return, light prop moves, heavy prop pulls Luna")

	world.queue_free()
	await process_frame
	quit(0)

func _pull(world:Node,point:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	world._input(move)
	_key(world,KEY_F)
