extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _use(view: Node) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.pressed = true
	view._input(ev)


func _test() -> void:
	var view = Entry.instantiate()
	root.add_child(view)
	await physics_frame
	var tools = view.utility_artifacts
	var button = tools.rewind_motion
	assert(view.hud.activate_tool("time-button"))
	var origin: Vector2 = view.actor.position
	_use(view)
	assert(not is_instance_valid(button.last_fx) and view.actor.position == origin)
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
	_use(view)
	assert(view.actor.position == moved and not is_instance_valid(button.last_fx), "No rewind across an inventory change.")
	view.backpack.items[0] = slot_original
	var ids: Array[String] = view.entities.list_ids()
	_use(view)
	assert(view.actor.position.distance_to(origin) < 4.0 and view.world_clock.minute_of_day() < minute)
	assert(is_instance_valid(button.last_fx) and view.entities.list_ids() == ids)
	assert(view.backpack.items[0] == slot_original and not tools.has_window())
	_use(view)
	assert(button.history.cooldown_remaining > 0.0)
	var proof := OS.get_environment("LUNA_REWIND_PROOF")
	if not proof.is_empty():
		for i: int in 14: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof)==OK)
	print("MEADOWS TIME BUTTON OK — real local history, commit-only animation, same identities, checked inventory")
	view.queue_free()
	await process_frame
	quit(0)
