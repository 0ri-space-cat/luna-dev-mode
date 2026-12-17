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


func _clear_floor(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)


func _sample_pace(mode: String) -> Vector3:
	var actor = world.actor
	var fox = world._fox
	var tools = world.utility_artifacts
	_clear_floor(actor, Vector2(700, 530))
	_clear_floor(fox, Vector2(505, 530))
	_key(KEY_ENTER)
	await process_frame
	await process_frame
	assert(tools.clock_panel.visible and not tools.clock_panel.get_global_rect().intersects(
		Rect2(world.hud.tool_center() - Vector2(52, 52), Vector2(104, 104))))
	_click_center(tools.clock_panel._buttons[mode])
	assert(world.world_clock.mode == mode and tools.clock_panel._buttons[mode].button_pressed)
	if mode == "FAST":
		await _capture("01-Песочные-часы")
	_key(KEY_ESCAPE)
	assert(not tools.has_window())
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
	_key(KEY_ENTER)
	await process_frame
	_click_center(tools.clock_panel._buttons["NORMAL"])
	assert(world.world_clock.mode == "NORMAL")
	_key(KEY_ENTER)
	assert(not tools.has_window())

	# Start the lantern pass in a fresh copy of the playable scene. The
	# chase above can leave the fox in a committed pounce.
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
	var grab := InputEventKey.new()
	grab.keycode = KEY_E
	grab.pressed = true
	grab.shift_pressed = true
	world._input(grab)
	assert(actor.has_passenger() and fox.is_carried_by(actor), "Pick up the fox with Shift+E.")
	assert(world.hud.activate_tool("lantern"))
	await process_frame
	assert(not tools.lantern_sprite.visible and not tools.lantern_light.enabled)
	_key(KEY_E)
	assert(not actor.has_passenger() and not tools.lantern_on, "Selected lantern must not eat the let-go press.")
	for i: int in 50:
		await physics_frame
		if actor.motion.grounded:
			break
	assert(actor.motion.grounded)
	# Hold the same camera framing across on/off proof frames.
	world.cam.position_smoothing_enabled = false
	await physics_frame
	_key(KEY_E)
	await process_frame
	assert(tools.lantern_on and tools.lantern_sprite.visible and tools.lantern_light.enabled)
	await _capture("02-Фонарь-включен")
	assert(world.hud.activate_tool("wand"))
	await process_frame
	await process_frame
	assert(not tools.lantern_sprite.visible and not tools.lantern_light.enabled)
	assert(world.hud.activate_tool("lantern"))
	await process_frame
	await process_frame
	assert(tools.lantern_light.enabled)
	_key(KEY_E)
	await process_frame
	assert(not tools.lantern_on and not tools.lantern_light.enabled)
	await _capture("03-Фонарь-выключен")
	print("MEADOWS LANTERN AND PACE OK — real buttons, movement, safe creature release and lamp tool switch")
	world.queue_free()
	await process_frame
	quit(0)
