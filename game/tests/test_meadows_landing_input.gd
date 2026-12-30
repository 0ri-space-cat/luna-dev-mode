extends SceneTree

const Session = preload("res://scenes/meadows/meadow_session.tscn")

# Physical movement in the real current layout, not a legacy GUI action.
func _physical_movement(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _initialize():
	call_deferred("_test")

func press_space():
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_SPACE
		event.physical_keycode = KEY_SPACE
		event.pressed = down
		root.push_input(event, true)

func _test():
	var hz := 30 if OS.get_environment("LUNA_MODULE_FPS") == "30" else 60
	Engine.physics_ticks_per_second = hz
	root.size = Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT") == "1024" else Vector2i(1280,800)
	var host := Session.instantiate()
	host.profile_path = "user://landing_%d.json" % OS.get_process_id()
	host.display_path = "user://landing_%d.cfg" % OS.get_process_id()
	root.add_child(host)
	current_scene = host
	for i in 12: await physics_frame
	var world: Node = host.world
	var body: Node = world.actor
	_physical_movement(KEY_RIGHT,true)
	await physics_frame
	var first: float = body.velocity.x
	for i in 8: await physics_frame
	assert(first > body.velocity.x * 0.4 and first < body.velocity.x)
	_physical_movement(KEY_RIGHT,false)
	await physics_frame
	assert(body.velocity.is_zero_approx())
	for mode in ["early", "cancel", "late"]:
		press_space()
		await physics_frame
		assert(body.motion.vertical_speed > 0)
		for i in hz:
			# "Early" means outside the actual .10s buffer, not a
			# historical height tied to the previous, floaty jump.
			if body.motion.vertical_speed < 0 and (mode=="early" or body.motion.elevation<maxf(14.,absf(body.motion.vertical_speed)/hz*1.6)):
				break
			await physics_frame
		assert(not body.motion.grounded)
		press_space()
		assert(body.motion.vertical_speed < 0)
		if mode == "cancel": world.reset_player_travel_trace()
		for i in hz:
			if body.motion.grounded: break
			await physics_frame
		assert(body.motion.grounded)
		for i in 3: await physics_frame
		assert((body.motion.vertical_speed > 0) == (mode == "late"))
	for i in hz + 5: await physics_frame
	assert(body.motion.grounded)
	print("PASS F6 landing input ", root.size, " @", hz)
	quit()
