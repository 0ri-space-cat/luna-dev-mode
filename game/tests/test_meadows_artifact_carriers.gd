extends "res://tests/test_meadows_rift_ground.gd"
const CarrierFixture="res://tests/fixtures/meadow_carrier_catalog.json"
const Lift="QA_EMOT_LIFT"
const Second="QA_EMOT_LIFT_TWO"
func key(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func height(id:=Lift)->float:return w.observation_surfaces.definitions[id].surface.height
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=CarrierFixture
	host.profile_path="user://artifact_carriers.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5190,560))
	await frames(.15)
	assert(w._place_showcase_tool("camera",Vector2(5250,550),0.))
	assert(w._place_showcase_tool("laptop",Vector2(5250,580),0.))
	place(w.actor,Vector2(5290,490))
	await frames(.15)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("wand"))
	await drag(w.hud.tool_center(),screen(Vector2(5290,550)))
	assert(not w.projection.carried)
	await frames(.7)
	assert(height()==44.)
	assert(w.hud.activate_tool("compass"))
	key(KEY_E)
	key(KEY_E)
	assert(w.utility_artifacts.gravity_index==2)
	for id in ["camera","laptop","wand"]:
		assert(w.loose_tools.push(w,id,Vector2.ZERO,200.))
	await frames(2.5)
	var descending:=height()
	assert(descending<44. and descending>28. and height(Second)==52.)
	for motion in [w._showcase_ground.camera.drop,w._showcase_ground.laptop.drop,w._wand_drop_motion]:
		assert(motion.grounded and is_equal_approx(motion.elevation,descending) and motion._safe_elevation==0.,"Every actual dropped tool shares the moving support.")
	var snapshot:Dictionary=Profile.make(w)
	assert(snapshot.ground.camera.height==0. and snapshot.ground.camera.motion.grounded and is_equal_approx(snapshot.ground.camera.motion.elevation,descending))
	var malformed:=snapshot.duplicate(true)
	malformed.carrier_heights[Lift]=44.
	assert(not Profile._preflight(w,malformed,host.profile_path),"A grounded tool cannot hang in air after a forged carrier height.")
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	assert(is_equal_approx(height(),descending))
	for motion in [w._showcase_ground.camera.drop,w._showcase_ground.laptop.drop,w._wand_drop_motion]:
		assert(motion.grounded and is_equal_approx(motion.elevation,descending) and motion._safe_elevation==0.)
	await frames(2.)
	assert(is_equal_approx(height(),28.) and height(Second)==52.,"Three one-unit tools weigh down a capacity-two carrier.")
	# Luna jumps from the ground to the real deck; her additional load
	# lowers it. An ordinary pointer drop on this temporary contact keeps
	# a distinct lower safe anchor instead of inventing a permanent top.
	place(w.actor,Vector2(5335,550))
	await frames(.15)
	assert(w.hud.activate_tool("compass"))
	key(KEY_E)
	key(KEY_E)
	assert(w.utility_artifacts.gravity_index==0)
	key(KEY_SPACE)
	for i in hz*4:
		await physics_frame
		if w.actor.motion.grounded and is_equal_approx(w.actor.motion.elevation,height()) and is_equal_approx(height(),12.):break
	assert(w.actor.motion.grounded and is_equal_approx(w.actor.motion.elevation,12.) and is_equal_approx(height(),12.),str([w.actor.motion.snapshot(),height()]))
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("remote"))
	var at:=Vector2(5320,590)
	assert(w._tool_floor_clear("remote",at,height()))
	await drag(w.hud.tool_center(),screen(at-Vector2(0,height())))
	assert(not w.tool_is_carried("remote"))
	await frames(.8)
	assert(w._showcase_ground.remote.drop.grounded and w._showcase_ground.remote.drop.elevation==height() and w._showcase_ground.remote.drop._safe_elevation==0.)
	assert(w.save_meadow_profile())
	await pick("remote")
	await pick("camera")
	assert(w.tool_is_carried("camera") and not w.tool_is_carried("laptop") and not w.projection.carried)
	# Remove Luna from the platform; the two remaining tools rise as the
	# physical capacity is no longer exceeded. Store an exact intermediate
	# historical checkpoint, then run the ordinary full forward hour.
	assert(w.hud.activate_tool("time-button"))
	place(w.actor,Vector2(5100,430))
	var history=w.world_history
	var boundary:float=history._next
	while history.now<boundary+.02:await physics_frame
	var mark:Dictionary=history._records.back()
	var old:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	var intermediate:float=old.carrier_heights[Lift]
	assert(intermediate>=12. and intermediate<44. and old.ground.laptop.motion.grounded and is_equal_approx(float(old.ground.laptop.motion.elevation),intermediate))
	assert(w.hud.activate_tool("time-button"))
	assert(w.world_clock.set_pace_scale(4.))
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	w.utility_artifacts.time_forward._rng.seed=731
	w.utility_artifacts.time_direction="FORWARD"
	key(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and height()==44. and height(Second)==52.,str([w.utility_artifacts.time_forward.last_result,height(),height(Second),w.actor.position,w.actor.motion.snapshot(),w._showcase_ground.laptop.drop.snapshot(),w._wand_drop_motion.snapshot(),w.world_history.now]))
	assert(is_equal_approx(w._showcase_ground.laptop.drop.elevation,height()) and is_equal_approx(w._wand_drop_motion.elevation,height()))
	var chosen:Dictionary=history.selection()
	assert(chosen.stamp==mark.stamp,str([chosen.get("stamp"),mark.stamp]))
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	for i in 12:
		await process_frame
		if current_scene!=host:break
	assert(current_scene!=host)
	w=current_scene.world
	var elapsed:float=w.world_history.now-float(mark.stamp)
	var expected:=minf(44.,intermediate+16.*elapsed)
	assert(elapsed>=0. and elapsed<.15 and absf(height()-expected)<.05 and height(Second)==52.,str([intermediate,elapsed,height()]))
	assert(is_equal_approx(w._showcase_ground.laptop.drop.elevation,height()) and is_equal_approx(w._wand_drop_motion.elevation,height()) and w.tool_is_carried("camera"))
	# As in ordinary gameplay, the placed tools stay behind when Luna
	# visits another address. The carrier still rises under its real load.
	assert(Travel.move_to_address(w,w.actor,w.LevelID))
	await frames(2.5)
	assert(height()==44. and w._showcase_ground.laptop.drop.grounded and is_equal_approx(w._showcase_ground.laptop.drop.elevation,44.) and is_equal_approx(w._wand_drop_motion.elevation,44.))
	print("PASS F6 ARTIFACT CARRIERS: actual tool weights, moving support, placement/pickup, coherent recovery, staged save and full FORWARD/REWIND at ",hz," ",root.size)
	current_scene.queue_free()
	await process_frame
	quit()
