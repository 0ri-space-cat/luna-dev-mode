extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _use(view: Node, key: Key = KEY_Q, down:=true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = down
	view._input(ev)


func _click_tool(view: Node, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = view.hud.tool_center()
	ev.pressed = down
	view._input(ev)


func _test_stack_use() -> void:
	var view = Entry.instantiate()
	view.qa_legacy_rewind_motion=true
	root.add_child(view)
	await physics_frame
	assert(view.hud.activate_tool("time-button"))
	var button = view.utility_artifacts.rewind_motion
	var id: String = view.backpack.items[0]
	var stack = view.entities.get_entity(id)
	assert(is_instance_valid(stack) and stack.set_parameter("portions",3))
	button.discard_interval()
	var origin: Vector2 = view.actor.position
	for i in 320:
		await physics_frame
	view.set_test_input(Vector2.RIGHT)
	for i in 32:
		await physics_frame
	view.set_test_input(Vector2.ZERO)
	for i in 12:
		await physics_frame
	var moved: Vector2 = view.actor.position
	assert(moved.distance_to(origin) > 24.0 and not button.history.preview(button.WINDOW).is_empty())
	view.hud.slot_selected = 0
	_use(view, KEY_E)
	_use(view, KEY_E,false)
	assert(view.backpack.items[0] == id and view.pocket_portions(id) == 2)
	view.hud.slot_selected = -1
	assert(not button.rewind(view))
	assert(view.actor.position.is_equal_approx(moved) and not is_instance_valid(button.last_fx),
		"Using one portion changes inventory even though the stack stays in its slot.")
	assert(view.pocket_portions(id) == 2 and is_zero_approx(button.history.cooldown_remaining))
	for i in 390:
		await physics_frame
	view.set_test_input(Vector2.LEFT)
	for i in 17:
		await physics_frame
	view.set_test_input(Vector2.ZERO)
	for i in 12:
		await physics_frame
	assert(view.actor.position.distance_to(moved) > 10.0)
	assert(button.rewind(view))
	assert(view.actor.position.distance_to(moved) < 1.0 and is_instance_valid(button.last_fx))
	assert(view.pocket_portions(id) == 2 and button.history.cooldown_remaining > 0.0)
	print("MEADOWS REWIND STACK OK: portion consumed, rewind blocked until fresh history")
	view.queue_free()
	await process_frame


func _test() -> void:
	var view = Entry.instantiate()
	view.qa_legacy_rewind_motion=true
	root.add_child(view)
	await physics_frame
	var tools = view.utility_artifacts
	var button = tools.rewind_motion
	assert(view.hud.activate_tool("time-button"))
	var origin: Vector2 = view.actor.position
	_click_tool(view,true)
	_click_tool(view,false)
	assert(not is_instance_valid(button.last_fx) and view.actor.position == origin and not view.hud.wheel_open)
	_click_tool(view,true)
	for i in 40: await process_frame
	_click_tool(view,false)
	assert(view.hud.wheel_open, "Stationary hold opens the tool selector without rewinding")
	view.hud._select_wheel_at(Vector2(30,30))
	assert(not view.hud.wheel_open and not is_instance_valid(button.last_fx))
	for i: int in 327: await physics_frame
	view.set_test_input(Vector2.RIGHT)
	for i: int in 32: await physics_frame
	view.set_test_input(Vector2.ZERO)
	for i: int in 12: await physics_frame
	var moved: Vector2 = view.actor.position
	var minute: int = view.world_clock.minute_of_day()
	assert(moved.distance_to(origin) > 24.0 and button.history.available_samples() >= 6)
	var slot_original: String = view.backpack.items[0]
	view.backpack.items[0] = ""
	assert(not button.rewind(view))
	assert(view.actor.position == moved and not is_instance_valid(button.last_fx), "No rewind across an inventory change.")
	view.backpack.items[0] = slot_original
	var ids: Array[String] = view.entities.list_ids()
	assert(button.rewind(view))
	assert(not view.hud.wheel_open)
	assert(view.actor.position.distance_to(origin) < 4.0 and view.world_clock.minute_of_day() < minute)
	assert(is_instance_valid(button.last_fx) and view.entities.list_ids() == ids)
	assert(view.backpack.items[0] == slot_original and not tools.has_window())
	assert(not button.rewind(view))
	assert(button.history.cooldown_remaining > 0.0)
	var proof := OS.get_environment("LUNA_REWIND_PROOF")
	if not proof.is_empty():
		for i: int in 14: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof)==OK)
	print("MEADOWS LEGACY MOTION PRIMITIVE OK — local history, commit-only animation, same identities, checked inventory")
	view.queue_free()
	await process_frame
	await _test_stack_use()
	quit(0)
