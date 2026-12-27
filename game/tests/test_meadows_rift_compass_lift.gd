extends "res://tests/test_meadows_rift_ground.gd"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_lift_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	var fox:Node=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(fox,Vector2(5540,493))
	var donut:Node=w.create_meadow_consumable("QA_LIFT_DONUT","DONUT",Vector2(5465,520),0.)
	assert(is_instance_valid(donut))
	place(w.actor,Vector2(5455,505))
	await frames(.15)
	assert(w._place_showcase_tool("camera",Vector2(5500,545),0.))
	await frames(.8)
	await setup_tool("compass")
	assert(not w.tool_is_carried("compass"))
	var at:Vector2=w._showcase_ground.compass.point
	arm("compass",1)
	await frames(.24)
	assert(w.rift.compass_lifting() and w.rift.compass_field(fox.position,fox.motion.elevation))
	print("LIFT ",w.actor.motion.elevation," ",fox.motion.elevation," ",donut.motion.elevation," ",w.utility_artifacts.gravity_index)
	assert(fox.motion.elevation>1. and donut.motion.elevation>1. and w.actor.motion.elevation>1.)
	assert(fox.world_gravity_multiplier<0. and donut.world_gravity_multiplier<0.)
	assert(w._showcase_ground.compass.point==at and w._showcase_ground.compass.drop.grounded)
	assert(not w.rift.compass_field(Vector2(600,444),0.))
	var snapshot:Dictionary=Profile.make(w)
	assert(snapshot.rift_states["T:compass"].gravity_active and snapshot.rift_states["T:compass"].lift_remaining>0.)
	assert(snapshot.ground.camera.has("motion") and snapshot.ground.camera.motion.elevation>1.)
	w.rift.states["T:compass"].delay=5.
	assert(w.save_meadow_profile())
	var camera_height:float=w._showcase_ground.camera.drop.elevation
	assert(Profile.load_scene(host,host.profile_path))
	await process_frame
	host=current_scene
	w=host.world
	fox=w._fox
	donut=w.entities.get_entity("QA_LIFT_DONUT")
	assert(w.rift.compass_lifting() and w._showcase_ground.camera.drop.elevation>=camera_height-.1 and not w._showcase_ground.camera.drop.grounded)
	for i in hz*4:
		if not w.rift.compass_lifting() and fox.motion.grounded and donut.motion.grounded and w.actor.motion.grounded:break
		await physics_frame
	print("LANDED ",w.actor.motion.elevation," ",fox.motion.elevation," ",donut.motion.elevation)
	assert(not w.rift.compass_lifting() and fox.motion.grounded and donut.motion.grounded and w.actor.motion.grounded)
	assert(fox.world_gravity_multiplier>0.)
	print("PASS F6 RIFT COMPASS: floor inversion physically lifts distant living and loose bodies, stable source, safe return, profile timer")
	host.queue_free()
	await process_frame
	quit()
