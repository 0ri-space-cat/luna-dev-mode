extends "res://tests/test_meadows_rift_ground.gd"
# Isolated genuine scenes, same public F6 input and profile. Deterministic
# order, randomized details. No forced follow-up phases.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_directed_%d.json"%hz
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
	place(fox,Vector2(5530,495))
	var donut:Node=w.create_meadow_consumable("DIRECTED_DONUT","DONUT",Vector2(5475,510),0.)
	assert(is_instance_valid(donut))
	await frames(.2)
	await setup_tool("compass")
	var initial:int=w.utility_artifacts.gravity_index
	print("CLIP_BEGIN compass ",Engine.get_process_frames())
	arm("compass",812)
	var flights:=0
	var was_grounded:=true
	var peak:=0.
	var finished:=false
	for i in hz*5:
		await physics_frame
		if not fox.motion.grounded and was_grounded:flights+=1
		was_grounded=fox.motion.grounded
		peak=maxf(peak,fox.motion.elevation)
		if flights>=2 and not w.rift.states[Rift.tool_key("compass")].has("sequence"):
			finished=true
			break
	assert(finished and flights==2 and peak>12. and fox.motion.grounded,str([finished,flights,peak,fox.motion.elevation,donut.motion.elevation]))
	await frames(.65)
	assert(donut.motion.grounded,str(donut.motion.elevation))
	assert(initial==w.utility_artifacts.gravity_index and not w.rift.compass_field())
	print("CLIP_END compass ",Engine.get_process_frames())
	print("DIRECTED COMPASS two flights peak ",peak)
	await pick("compass")
	await setup_tool("gravity-gun")
	place(donut,Vector2(5460,520))
	var source:Dictionary=w.rift.ground_source("gravity-gun")
	var directions:Array[int]=[]
	print("CLIP_BEGIN gravity-gun ",Engine.get_process_frames())
	arm("gravity-gun",713)
	var previous:=0
	for i in hz*4:
		await physics_frame
		var seq:Dictionary=w.rift.states[Rift.tool_key("gravity-gun")].get("sequence",{})
		var step:int=seq.get("step",0)
		if step!=previous:
			if step==0:break
			var axis:Vector2=source.point.direction_to(donut.position)
			var sign:=signi(roundi(donut._impulse_velocity.dot(axis)))
			directions.append(sign)
			previous=step
	assert(directions.size()>=4 and directions[0]<0 and directions[2]>0 and directions[3]<0,str(directions))
	print("CLIP_END gravity-gun ",Engine.get_process_frames())
	print("DIRECTED GRAVITY ",directions)
	await frames(.7)
	await pick("gravity-gun")
	await setup_tool("hourglass")
	var base:float=w.world_clock.scale()
	var base_luna:bool=w.world_clock.affects_luna
	print("CLIP_BEGIN hourglass ",Engine.get_process_frames())
	arm("hourglass",687)
	await frames(.16)
	assert(is_equal_approx(w.world_clock.scale(),.18) and w.world_clock.affects_luna)
	if DisplayServer.get_name()=="headless":
		# Mid-episode ordinary save/load must preserve exact semantic step
		# and resume the fast phases, rather than restart or strand slow mode.
		var state:Dictionary=Profile.make(w)
		assert(state.rift_states["T:hourglass"].sequence.step==1)
		assert(w.save_meadow_profile())
		assert(Profile.load_scene(host,host.profile_path))
		host=current_scene
		w=host.world
		assert(is_equal_approx(w.world_clock.scale(),.18) and w.rift.states["T:hourglass"].sequence.step==1)
	var seen_pace:Dictionary={}
	var seen_phase:Dictionary={}
	var began:=false
	for i in hz*5:
		await physics_frame
		var seq:Dictionary=w.rift.states[Rift.tool_key("hourglass")].get("sequence",{})
		if not seq.is_empty():
			began=true
			seen_pace[w.world_clock.scale()]=true
			if w.world_clock.scale()>6.:seen_phase[w.world_clock.phase()]=true
		elif began:break
	assert(seen_pace.has(.18) and seen_pace.has(7.) and seen_phase.size()==4 and is_equal_approx(w.world_clock.scale(),base) and w.world_clock.affects_luna==base_luna,str([seen_pace,seen_phase]))
	print("CLIP_END hourglass ",Engine.get_process_frames())
	print("DIRECTED CLOCK ",seen_pace," ",seen_phase)
	await pick("hourglass")
	w.world_clock.set_time_of_day(780.)
	await setup_tool("camera")
	var locked:bool=w.utility_artifacts.camera_locked
	print("CLIP_BEGIN camera ",Engine.get_process_frames())
	arm("camera",83)
	var changes:=0
	var prior:=locked
	for i in hz*5:
		if DisplayServer.get_name()!="headless":w.set_test_input(Vector2.DOWN if i<hz*2 else Vector2.UP)
		await physics_frame
		var now:bool=w.utility_artifacts.camera_locked
		if now!=prior:changes+=1
		prior=now
		if changes>=4 and not w.rift.states[Rift.tool_key("camera")].has("sequence"):break
	w.set_test_input(Vector2.ZERO)
	assert(changes==4 and prior==locked,str(changes))
	print("CLIP_END camera ",Engine.get_process_frames())
	print("DIRECTED CAMERA ",changes)
	await pick("camera")
	await setup_tool("prism")
	print("CLIP_BEGIN prism ",Engine.get_process_frames())
	arm("prism",814)
	var centers:Array[float]=[]
	var zooms:Dictionary={}
	var real_zoom:float=w._prism_zoom_target
	var point:Vector2=w._showcase_ground["prism"].point
	previous=0
	for i in hz*4:
		await physics_frame
		var seq:Dictionary=w.rift.states[Rift.tool_key("prism")].get("sequence",{})
		var step:int=seq.get("step",0)
		if step!=previous:
			if step==0:break
			centers.append(float(seq.uv[0]))
			zooms[seq.owned]=true
			previous=step
		assert(w._showcase_ground["prism"].point.distance_to(point)<.1)
		assert(w._prism_zoom_target==real_zoom and not w._prism_glass.visible)
	assert(centers.size()==5 and centers[0]<.5 and centers[1]==.5 and centers[2]>.5 and centers[3]==.5 and zooms.size()==1,str([centers,zooms]))
	print("CLIP_END prism ",Engine.get_process_frames())
	print("DIRECTED PRISM ",centers)
	print("PASS F6 CHOREOGRAPHY: physical lift/fall twice, pull/throw/pull, slow-fast four phases, camera toggles, fixed prism with small optical registration")
	host.queue_free()
	await process_frame
	quit()
