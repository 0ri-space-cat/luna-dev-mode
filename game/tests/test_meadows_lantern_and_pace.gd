extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

var world: Node


func _initialize() -> void:
	call_deferred("_test")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	world._input(event)


func _capture(name: String) -> void:
	var directory := OS.get_environment("MEADOWS_LANTERN_PACE_PROOF")
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name + ".png")) == OK)


func _click_center(button: Button) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = button.get_global_rect().get_center()
		click.global_position = click.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)


func _click_pace(rate:float) -> void:
	var point:Vector2=world.hud.hourglass_arc_point(rate)
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=point
		click.global_position=point
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)


func _clear_floor(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()


func _sample_pace(mode: String) -> Vector3:
	var actor = world.actor
	var fox = world._fox
	var tools = world.utility_artifacts
	world.set_test_input(Vector2.ZERO)
	for frame in 3: await physics_frame
	_clear_floor(actor, Vector2(700, 530))
	_clear_floor(fox, Vector2(505, 530))
	assert(world.hud.hourglass_arc_visible() and not tools.has_window())
	_click_pace(.5 if mode=="SLOW" else (2.0 if mode=="FAST" else 1.0))
	assert(world.world_clock.mode == mode and not tools.has_window())
	if mode == "FAST":
		await _capture("01-Песочные-часы")
	world.set_test_input(Vector2.RIGHT)
	for frame: int in 18:
		await physics_frame
	var origin: Vector2 = actor.position
	var fox_origin: Vector2 = fox.position
	var water: float = world._water_seconds
	for frame: int in 24:
		await physics_frame
	world.set_test_input(Vector2.ZERO)
	return Vector3(actor.position.distance_to(origin), fox.position.distance_to(fox_origin), world._water_seconds - water)


func _test() -> void:
	world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	assert(world.world_clock.affects_luna)
	world.world_clock.affects_luna=false
	var tools = world.utility_artifacts
	var actor = world.actor
	var fox = world._fox
	assert(world.hud.activate_tool("hourglass"))
	assert(fox.set_parameter("behavior_mode", "CHASE"))
	assert(fox.set_parameter("target_group", "LUNA"))
	var slow := await _sample_pace("SLOW")
	var fast := await _sample_pace("FAST")
	print("LUNA, FOX, WATER / slow ", slow, " / fast ", fast)
	assert(slow.x > 18.0 and absf(fast.x - slow.x) < 1.0, "Luna walks at the same rate.")
	assert(slow.y > 8.0 and fast.y > slow.y * 3.8, "Fox actually travels faster, not just changing a counter.")
	assert(is_equal_approx(fast.z, slow.z * 4.0))
	_click_pace(1.0)
	assert(world.world_clock.mode == "NORMAL" and not tools.has_window())

	world.queue_free()
	await process_frame
	world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	tools = world.utility_artifacts
	actor = world.actor
	fox = world._fox
	assert(fox.set_parameter("ai_enabled", false))
	assert(fox.set_parameter("pickable", true))
	_clear_floor(actor, fox.position - Vector2(26, 0))
	world.moon.direction = &"east"
	_key(KEY_F)
	assert(actor.has_passenger() and fox.is_carried_by(actor), "Pick up the fox with F.")
	assert(world.hud.activate_tool("prism"))
	assert(tools.antimemetic.awaken_sight_from_toffi())
	_key(KEY_F)
	assert(not actor.has_passenger() and actor.get_parameter("see_invisible"))
	assert(world.hud.activate_tool("wand"))
	await process_frame
	assert(actor.get_parameter("see_invisible") and not world.hud.available_tools.has("lantern"))
	print("MEADOWS PERCEPTION AND PACE OK — real buttons, movement, safe creature release and lasting sight")
	world.queue_free()
	await process_frame
	quit(0)
