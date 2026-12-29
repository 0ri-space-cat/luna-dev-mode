extends "res://tests/test_meadows_player_controls.gd"
# A live F6 world can also be restored in place. Transient controls belong
# to the outgoing bodies, never to the incoming copy of the same entity ID.

func _test():
	hz = 30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second = hz
	root.size = Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host = Session.instantiate()
	host.profile_path = "user://controls_%d.json" % OS.get_process_id()
	host.display_path = "user://controls_%d.cfg" % OS.get_process_id()
	root.add_child(host)
	current_scene = host
	await frames(12)
	world = host.world
	place(world.actor,Vector2(588,524))
	place(world._fox,Vector2(650,524))
	assert(world._fox.set_parameter("behavior_mode","IDLE"))
	await frames(5)
	var state := Profile.make(world)
	var start: Vector2 = world.actor.position
	key(KEY_R)
	assert(world.click_walk.active and world.click_walk.boarding_target==world._fox)
	assert(world.restore_meadow_profile(state))
	assert(not world.click_walk.active and world.click_walk.boarding_target==null)
	await frames(hz)
	assert(not world.actor.is_riding() and world.actor.position.distance_to(start)<.5)
	for interrupt in [true,false]:
		key(KEY_SPACE)
		for i in hz*2:
			await frames(1)
			if world.actor.motion.vertical_speed<0. and world.actor.motion.elevation<9.:break
		assert(not world.actor.motion.grounded)
		key(KEY_SPACE)
		assert(world._landing_jump_until>=Engine.get_physics_frames())
		if interrupt:
			world.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			assert(world._landing_jump_until<0,"Jump survived focus loss")
		await frames(roundi(.20*hz))
		assert(world.actor.motion.grounded==interrupt)
	await frames(hz)
	print("PASS F6 resume controls ",root.size," @",hz)
	quit()
