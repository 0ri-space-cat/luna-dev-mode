extends "res://tests/test_meadows_rift_ground.gd"
## Native visual QA of the public F6 fixture; real drag/dip/drop, same
## registered creatures and held/ground action paths. No mock sprites.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_visual_proof.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	w.rift._rng.seed=92732
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	var fox:Node=w._fox
	place(fox,Vector2(5145,475))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	for i in 3:
		var point:Vector2=[Vector2(5040,390),Vector2(5130,544),Vector2(5320,478)][i]
		var item:Node=w.create_meadow_consumable("QA_SHOWCASE_DONUT_%d"%i,"DONUT",point,0.)
		assert(is_instance_valid(item))
	await frames(.5)
	print("VISUAL START FRAME ",Engine.get_process_frames())
	await setup_tool("prism")
	await pulse("prism")
	print("VISUAL PRISM FRAME ",Engine.get_process_frames())
	await frames(1.05)
	assert(w._prism_glass.visible)
	await pick("prism")
	await setup_tool("bestiary")
	await pick("bestiary")
	assert(w.hud.activate_tool("bestiary") and u.open_field_guide())
	print("VISUAL BOOK FRAME ",Engine.get_process_frames())
	await frames(.88)
	assert(u.field_guide.rift_visual)
	u.field_guide.hide()
	await frames(.1)
	if OS.get_environment("LUNA_RIFT_VISUAL_MODE")=="book":
		print("PASS F6 RIFT VISUAL BOOK")
		host.queue_free()
		await process_frame
		quit()
		return
	# Multiple actual physical sources remain in the world at once. The
	# selected time button is deliberately clean; it is not the emitter.
	for id in ["wand","compass","gravity-gun","catalog","mia-lab"]:
		await setup_tool(id)
		for infected in ["wand","compass","gravity-gun","catalog","mia-lab"]:
			var key:=Rift.tool_key(infected)
			if w.rift.states.has(key):w.rift.states[key].delay=5.
		u.gravity_index=0
		w.world_clock.set_pace_scale(1.)
	for id in ["wand","compass","gravity-gun","catalog","mia-lab"]:
		assert(not w.rift.ground_source(id).is_empty())
	print("VISUAL MULTI FRAME ",Engine.get_process_frames())
	for id in ["wand","compass","gravity-gun","catalog","mia-lab"]:arm(id)
	await frames(8.)
	print("VISUAL END FRAME ",Engine.get_process_frames())
	assert(w.hud.active_tool()=="time-button" and w.pause_world.mode.is_empty())
	print("PASS F6 RIFT VISUAL SHOWCASE")
	host.queue_free()
	await process_frame
	quit()
