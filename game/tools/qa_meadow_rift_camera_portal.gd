extends "res://tests/test_meadows_rift_ground.gd"
## Focused retake: leave actual effects visible instead of immediately
## resetting the test camera and portal pair.
func _test():
	hz=30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_camera_portal_proof.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	w.rift._rng.seed=92732
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	await frames(.25)
	u.return_camera()
	print("CLIP_BEGIN camera ",Engine.get_process_frames())
	await setup_tool("camera")
	await pulse("camera")
	assert(u.camera_locked)
	var fixed:Vector2=w.cam.position
	var before:Vector2=w.actor.position
	# Walk away from the aperture rather than accidentally infect Luna.
	w.set_test_input(Vector2(.82,.57))
	await frames(2.2)
	w.set_test_input(Vector2.ZERO)
	assert(u.camera_locked and fixed.distance_to(w.cam.position)<.2 and w.actor.position.distance_to(before)>55.)
	# Keep the locked view on screen then show the next real pulse returning
	# to the follow camera, while movement remains ordinary.
	w.rift.states[Rift.tool_key("camera")].delay=5.
	await pulse("camera")
	assert(not u.camera_locked)
	await frames(.65)
	print("CLIP_END camera ",Engine.get_process_frames())
	u.return_camera()
	place(w.actor,Vector2(5180,420))
	await frames(.25)
	await pick("camera")
	w.rift.states.erase(Rift.tool_key("camera"))
	print("CLIP_BEGIN portal-gun ",Engine.get_process_frames())
	await setup_tool("portal-gun")
	for slot in [0,1]:
		var row:Dictionary=w.rift.states[Rift.tool_key("portal-gun")]
		for n in range(1,100):
			var seed:int=n
			for i in 2:seed=(seed*48271)%2147483647
			if (float(seed)/2147483647.<.5)==(slot==0):
				row.seed=n
				break
		await pulse("portal-gun")
		assert(u.portals.pair_mask()&(1<<slot)!=0)
		await frames(1.0)
	assert(u.portals.pair_mask()==3)
	print("CLIP_END portal-gun ",Engine.get_process_frames())
	print("PASS F6 RIFT CAMERA PORTAL: real lock/follow and two separate aperture pulses")
	host.queue_free()
	await process_frame
	quit()
