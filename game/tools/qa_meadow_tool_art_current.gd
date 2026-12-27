extends "res://tests/test_meadows_rift_ground.gd"
func _test():
	hz=30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5290,475))
	place(w._fox,Vector2(5530,515))
	await frames(.3)
	w.cam.force_update_scroll()
	var points:Dictionary={"mia-lab":Vector2(5375,540),"gravity-gun":Vector2(5370,465),"scanner":Vector2(5100,505)}
	for id:String in points:
		place(w.actor,Vector2(points[id])+Vector2(-55.,18.))
		await frames(.15)
		assert(w._place_showcase_tool(id,points[id],0.),id)
	place(w.actor,Vector2(5180,470))
	await frames(1.4)
	print("ART_GROUND_FRAME ",Engine.get_process_frames())
	await frames(.7)
	for id:String in points:
		assert(w._showcase_ground.has(id))
		assert(w._showcase_ground[id].icon.texture==Tools.visual(id))
	print("PASS real artwork in actual ground art")
	current_scene.queue_free()
	await process_frame
	quit()
