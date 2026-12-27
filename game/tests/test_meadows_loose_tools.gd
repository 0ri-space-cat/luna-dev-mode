extends "res://tests/test_meadows_rift_ground.gd"
## Same public F6 session and real rift pulses, with loose artifacts placed
## using ordinary supported floor placement. No forged Entity copies.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://loose_tools_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	w._fox.set_parameter("behavior_mode","IDLE")
	w._fox.set_parameter("ai_enabled",false)
	place(w.actor,Vector2(5490,520))
	await frames(.1)
	assert(w._place_showcase_tool("camera",Vector2(5540,493),0.))
	assert(w._place_showcase_tool("laptop",Vector2(5470,569),0.))
	assert(Travel.move_to_address(w,w.actor,"ET_MEADOWS_ART_TEST"))
	await frames(.1)
	var remote_point:Vector2=w.actor.position+Vector2(48,42)
	assert(w._place_showcase_tool("remote",remote_point,0.))
	assert(Travel.move_to_address(w,w.actor,Region))
	place(w.actor,Vector2(5180,420))
	await frames(1.)
	await setup_tool("wand")
	await dip("gravity-gun")
	w.cam.force_update_scroll()
	var initial:Dictionary=w.loose_tools.physical(w)
	assert(initial.has("wand") and initial.has("camera") and not initial.has("scanner"))
	assert(not w.loose_tools.push(w,"scanner",Vector2(120,0)))
	assert(not w.loose_tools.push(w,"luna-door",Vector2(120,0)))
	assert(initial.camera.point.distance_to(w.actor.position)>w.MEADOW_HACK_REACH)
	assert(w.rift.ground_line(w.rift.held_source("gravity-gun"),initial.camera.point,0.))
	print("OFFSCREEN ",screen(initial.remote.point)," viewport ",w.get_viewport_rect())
	assert(not w.rift.ground_line(w.rift.held_source("gravity-gun"),initial.remote.point,0.) or not w.get_viewport_rect().intersects(initial.remote.art.get_global_transform_with_canvas()*initial.remote.art.get_rect()))
	arm("gravity-gun",23109)
	await frames(.17)
	var moving:Dictionary=w.loose_tools.physical(w)
	print("TOOLS WAVE ",initial.camera.point," -> ",moving.camera.point,"  ",w.loose_tools.velocities)
	assert(moving.camera.point.distance_to(initial.camera.point)>1.)
	assert(moving.laptop.point.distance_to(initial.laptop.point)>1.)
	assert(moving.wand.point.distance_to(initial.wand.point)>1.)
	for id in ["camera","wand","laptop"]:
		assert(moving[id].height>3. and not moving[id].motion.grounded,"real airborne body "+id)
	assert(moving.remote.point==initial.remote.point and not w.loose_tools.velocities.has("remote"))
	assert(w.rift._bursts.has(Rift.tool_key("camera")))
	# Stop time mid-inertia, and resume the exact real movement.
	assert(w.world_clock.set_pace_scale(0.))
	var still:Vector2=w._showcase_ground.camera.point
	var still_v:Vector2=w.loose_tools.velocities.camera
	var still_height:float=w._showcase_ground.camera.drop.elevation
	var still_vz:float=w._showcase_ground.camera.drop.vertical_speed
	await frames(.6)
	assert(w._showcase_ground.camera.point==still and w.loose_tools.velocities.camera==still_v)
	assert(w._showcase_ground.camera.drop.elevation==still_height and w._showcase_ground.camera.drop.vertical_speed==still_vz)
	assert(w.world_clock.set_pace_scale(1.))
	# Ordinary profile captures the real position and in-flight planar velocity.
	assert(w.rift.states.has(Rift.tool_key("gravity-gun")))
	w.rift.states[Rift.tool_key("gravity-gun")].delay=5.
	var checkpoint:Dictionary=Profile.make(w)
	assert(checkpoint.loose_tool_velocity.has("camera") and checkpoint.ground.camera.has("motion") and not checkpoint.wand_motion.is_empty())
	assert(Profile.valid_tool_flight(checkpoint.ground.camera.motion,w._showcase_ground.camera.point,0.))
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	assert(w.loose_tools.velocities.has("camera") and not w.tool_is_carried("camera") and not w.projection.carried)
	assert(is_equal_approx(w._showcase_ground.camera.drop.elevation,float(checkpoint.ground.camera.motion.elevation)))
	assert(is_equal_approx(w._showcase_ground.camera.drop.vertical_speed,float(checkpoint.ground.camera.motion.vertical_speed)))
	assert(is_equal_approx(w._wand_drop_motion.elevation,float(checkpoint.wand_motion.elevation)))
	await frames(.25)
	assert(w._showcase_ground.camera.point.distance_to(still)>2.)
	await frames(.9)
	assert(w._showcase_ground.camera.drop.grounded and w._wand_drop_motion.grounded)
	# A physical tool near water cannot disappear into the lake because
	# a planar slide crosses a support/water boundary.
	place(w.actor,Vector2(5375,395))
	await frames(.12)
	assert(w._place_showcase_tool("scanner",Vector2(5413,395),0.))
	await frames(.8)
	var edge:Vector2=w._showcase_ground.scanner.point
	assert(w.loose_tools.push(w,"scanner",Vector2(170,0),145.))
	await frames(1.)
	var stopped:Vector2=w._showcase_ground.scanner.point
	assert(stopped.x>=edge.x and stopped.x<5430.)
	assert(w.loose_tools._support(w,stopped,0.) and w._showcase_ground.scanner.drop.grounded)
	place(w.actor,Vector2(5180,420))
	await frames(.15)
	assert(not w.loose_tools.restore(w,{"bestiary":[1.,1.]}))
	assert(not w.loose_tools.restore(w,{"remote":[200.,200.]}))
	# New floor pulse affects both existing movable artifacts (not itself).
	await drop("gravity-gun")
	var source:Dictionary=w.rift.ground_source("gravity-gun")
	var before:Vector2=w._showcase_ground.camera.point
	assert(not source.is_empty() and w.rift.ground_line(source,before,0.))
	arm("gravity-gun",39231)
	await frames(.3)
	assert(w._showcase_ground.camera.point.distance_to(before)>1.)
	assert(w._showcase_ground["gravity-gun"].point==source.point)
	w.rift.states[Rift.tool_key("gravity-gun")].delay=5.
	await frames(.8)
	await pick("wand")
	assert(w.projection.carried and not w.loose_tools.physical(w).has("wand"))
	print("PASS F6 LOOSE TOOLS: actual held/floor hops, far tools, wand, offscreen exclusion, pause, exact XY/Z profile, shore and pickup ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
