extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _key(world: Node, code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.shift_pressed = shift
	world._input(event)


func _click(world: Node, point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = point
	ev.pressed = true
	world._input(ev)


func _capture(name: String) -> void:
	var directory := OS.get_environment("LUNA_TOOL_PROOF")
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png")) == OK)


func _test() -> void:
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var actor = world.actor
	var tools = world.utility_artifacts
	var portals = tools.portals
	actor.position = Vector2(585,466)
	actor.motion.reset_on_surface(actor.position,0.0)
	world.cam.position_smoothing_enabled = false
	await physics_frame
	await physics_frame
	assert(world.hud.activate_tool("portal-gun"))
	var pair: Array[Vector2] = []
	for i: int in 24:
		var candidate: Vector2 = actor.position + Vector2.from_angle(i*TAU/24.0)*80.0
		var point: Vector2 = world.get_viewport().get_canvas_transform() * candidate
		if world._can_drop_at(actor,candidate,0.0) and world.hud.hit(point).is_empty() \
				and (pair.is_empty() or pair[0].distance_to(candidate) >= 75):
			_click(world,point,MOUSE_BUTTON_LEFT if pair.is_empty() else MOUSE_BUTTON_RIGHT)
			if portals.pair_mask() == (1 if pair.is_empty() else 3):
				pair.append(candidate)
				if pair.size() == 2: break
	assert(portals.pair_mask() == 3 and pair.size() == 2)
	await _capture("09 — Пара порталов")
	var crossed := [0]
	portals.traversed.connect(func(_slot): crossed[0] += 1)
	for i: int in 75:
		var heading: Vector2 = actor.position.direction_to(pair[0])
		heading.y /= .72 # Regular Meadows motion deliberately has shorter y steps.
		world.set_test_input(heading.normalized())
		await physics_frame
		if crossed[0] > 0: break
	assert(crossed[0] == 1 and actor.position.distance_to(pair[1]) < 9.0)
	world.set_test_input(Vector2.ZERO)
	_key(world,KEY_X)
	assert(portals.pair_mask() == 0)
	for i in 65:
		if not portals.takes_input():
			break
		await physics_frame
	assert(not portals.takes_input() and actor.motion.grounded)
	await process_frame
	await process_frame
	assert(world.hud.activate_tool("bestiary"))
	_key(world,KEY_ENTER)
	assert(tools.field_guide.visible and not tools.field_guide._emots_seen)
	assert(not tools.field_guide._records.any(func(r: Dictionary):return r.get("emot",false)))
	assert(not tools.field_guide._records.is_empty() and tools.field_guide._records[0]["id"] == "fox")
	await _capture("10 — Бестиарий")
	_key(world,KEY_ESCAPE)
	assert(not tools.field_guide.visible)
	print("MEADOWS PORTALS AND BESTIARY OK — real walk between two mouths, clear, observed fauna only")
	world.queue_free()
	await process_frame
	quit(0)
