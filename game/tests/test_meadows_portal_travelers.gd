extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _at(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point,0.0)
	body.velocity = Vector2.ZERO
	body._impulse_velocity = Vector2.ZERO


func _click(world: Node, point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = world.get_viewport().get_canvas_transform() * point
	event.pressed = true
	world._input(event)


func _capture(name: String) -> void:
	var directory := OS.get_environment("LUNA_TOOL_PROOF")
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png")) == OK)


func _test() -> void:
	var world = Entry.instantiate()
	root.add_child(world)
	var actor: Node = world.actor
	var fox: Node = world._fox
	var portals: Node = world.utility_artifacts.portals
	var entry := Vector2(531,470)
	var exit := Vector2(641,455)
	var start := entry - Vector2(42,0)
	var parked := Vector2(610,529)
	_at(actor,parked)
	_at(fox,Vector2(686,557))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	world.cam.position_smoothing_enabled = false
	await _ticks(3)
	assert(world.hud.activate_tool("portal-gun"))
	_click(world,entry)
	_click(world,exit,MOUSE_BUTTON_RIGHT)

	assert(portals.pair_mask() == 3)
	var crossed := [0]
	portals.traversed.connect(func(_slot): crossed[0] += 1)
	var item: Node = world.create_meadow_consumable("PORTAL_QA_DONUT","DONUT",start,0.)
	assert(item != null and item.set_parameter("gravity_scale",.60))
	await _ticks(2)
	# In the real scene a stationary Luna blocks the far mouth.
	_at(actor,exit)
	portals.reset_traveler_trace()
	await _ticks(2)
	assert(item.apply_impulse(Vector2(148,0)*item._total_mass(),0.))
	await _ticks(25)
	assert(crossed[0] == 0 and item.position.x < 620. and item.position.distance_to(start)>26.)
	# Clearing the exit does not pull through a body that is already inside.
	_at(actor,Vector2(563,518))
	item._impulse_velocity = Vector2.ZERO
	await _ticks(4)
	assert(crossed[0] == 0)
	_at(item,start)
	await _ticks(2)
	assert(item.apply_impulse(Vector2(148,0)*item._total_mass(),0.))
	for i in 35:
		await physics_frame
		if crossed[0] > 0:
			break
	assert(crossed[0] == 1, "The loose donut crossed the entry but never emerged at the exit")
	assert(world.entities.get_entity("PORTAL_QA_DONUT") == item)
	assert(item.position.distance_to(exit) < 14. and absf(float(item.get_parameter("gravity_scale"))-.60)<.001)
	assert(item._impulse_velocity.x > 45. and absf(item._impulse_velocity.y)<.001)
	await _capture("01 — Пончик на выходе")
	await _ticks(10)
	assert(crossed[0] == 1)
	_at(item,Vector2(591,547))
	_at(fox,start)
	await _ticks(2)
	assert(fox.apply_impulse(Vector2(165,0)*fox._total_mass(),0.))
	for i in 35:
		await physics_frame
		if crossed[0] > 1:
			break
	assert(crossed[0] == 2 and fox.position.distance_to(exit)<15.)
	await _capture("02 — Лисичка на выходе")
	await _ticks(8)
	assert(crossed[0] == 2)
	# Pointer placement is not physical travel through the interval. This is
	# especially visible at gravity zero, when no airborne tick clears the trace.
	_at(fox,Vector2(686,557))
	_at(actor,Vector2(535,527))
	_at(item,start)
	assert(item.set_parameter("gravity_scale",0.0))
	world.hud.bag_open = true
	portals.reset_traveler_trace()
	await _ticks(4)
	await process_frame
	var art: Sprite2D = item.get_meta("loose_art")
	var grab := art.get_global_transform_with_canvas().origin
	var drop := Vector2(569,470)
	var release := root.get_canvas_transform() * drop
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = grab
	down.pressed = true
	root.push_input(down,true)
	assert(world._drag_id == item.entity_id)
	var move := InputEventMouseMotion.new()
	move.position = release
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = release
	root.push_input(up,true)
	assert(item.position.distance_to(drop) < .3)
	await _ticks(4)
	assert(crossed[0] == 2 and item.position.distance_to(drop) < .3,
		"Ground drag must not send a zero-gravity item through a portal.")
	assert(world.entities.get_entity(item.entity_id) == item and not item.stowed)
	await _capture("03 — Предмет остаётся под курсором")
	# A phased fox has no body-to-body collision; she must not become an
	# invisible blocker in the portal's independent placement validator.
	_at(fox,exit)
	fox.ghost_phased = true
	fox.ghost_remaining = 4.0
	_at(item,start)
	assert(item.set_parameter("gravity_scale",.60))
	portals.reset_traveler_trace()
	await _ticks(2)
	assert(item.apply_impulse(Vector2(148,0)*item._total_mass(),0.))
	for i in 35:
		await physics_frame
		if crossed[0] == 3:
			break
	assert(crossed[0] == 3 and item.position.distance_to(exit) < 14.0,
		"A phased body does not occupy a portal's exit.")
	assert(fox.ghost_phased and fox.position.distance_to(exit) < .3)
	portals.clear_pair()
	assert(portals.pair_mask() == 0)
	_at(fox,start)
	await _ticks(2)
	assert(fox.apply_impulse(Vector2(150,0)*fox._total_mass(),0.))
	await _ticks(24)
	assert(crossed[0] == 3 and fox.position.x < 630.)
	print("MEADOWS PORTAL TRAVELERS OK — blocked exit, same prop and gravity, momentum, fox, clear and no ping-pong")
	world.queue_free()
	await process_frame
	quit(0)
