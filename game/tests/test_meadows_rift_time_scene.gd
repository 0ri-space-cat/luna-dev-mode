extends "res://tests/test_meadows_rift_ground.gd"
# Actual corrupted forward (random duration, real autonomous simulation)
# or rewind (random immutable checkpoint, actual scene replacement).
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var reverse:bool="--qa-rewind" in OS.get_cmdline_user_args()
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_directed_time_%s_%d.json"%["back" if reverse else "forward",hz]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5450,525) if reverse else Vector2(5180,450))
	assert(w.world_clock.set_time_of_day(780.))
	var id:String=w.actor.entity_id
	var fox:Node=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(fox,Vector2(5520,500))
	assert(fox.set_parameter("mass",1.25))
	await frames(.15)
	if reverse:
		# Real fourfold world clock, not fabricated checkpoint rows.
		assert(w.world_clock.set_pace_scale(4.))
		await frames(8.)
		assert(w.world_clock.set_pace_scale(1.))
		assert(fox.set_parameter("mass",3.))
	await setup_tool("time-button")
	var u=w.utility_artifacts
	var f=u.time_forward
	f._rng.seed=219
	var initial_position:Vector2=w.actor.position
	var initial_location:String=w.actor.location_id
	var initial_phase:int=w.world_clock.phase()
	var before:float=w.world_history.now
	var branch:int=w.world_history.branch
	var key:=Rift.tool_key("time-button")
	print("CLIP_BEGIN ",("rewind" if reverse else "forward")," ",Engine.get_process_frames())
	arm("time-button",5 if reverse else 7)
	if reverse:
		# Seed 5 chooses a real ~28.49 minute rewind; observe actual swap
		# and the selected historical coordinate, body identity and mass.
		var wanted:float=12.+36.*.458 # approximate only; actual committed age below
		var candidate:Dictionary=w.world_history.selection(wanted)
		assert(not candidate.is_empty() and not candidate.state.rift_states.has(key))
		for i in hz*3:
			await physics_frame
			if current_scene!=host:break
		await process_frame
		assert(current_scene!=host)
		host=current_scene
		w=host.world
		var age:float=before-w.world_history.now
		print("REWIND actual age ",age," phase ",w.world_clock.phase()," fox mass ",w._fox.get_parameter("mass")," location ",w.actor.position)
		assert(w.world_history.branch==branch+1 and age>25. and age<31.)
		assert(w.actor.entity_id==id and w.actor.position.distance_to(Vector2(5450,525))<8.)
		assert(is_equal_approx(float(w._fox.get_parameter("mass")),1.25) and not w.rift.contaminated("time-button",true))
		assert(w.world_clock.phase()!=initial_phase and w.actor.position.distance_to(initial_position)>50.)
	else:
		var activated:=false
		for i in 18000:
			await physics_frame
			if f.active():activated=true
			elif activated:break
			elif i>hz*3:break
		assert(activated and f.last_result=="COMPLETED",str([activated,f.last_result,f.elapsed_world]))
		var delta:float=w.world_history.now-before
		print("FORWARD actual span ",f.elapsed_world," history delta ",delta," phase ",w.world_clock.phase()," location ",w.actor.location_id," ",w.actor.position)
		assert(f.elapsed_world>19. and f.elapsed_world<23. and absf(delta-f.elapsed_world)<.6)
		assert(w.actor.entity_id==id and (w.actor.location_id!=initial_location or w.actor.position.distance_to(initial_position)>5.))
		assert(w.world_clock.phase()!=initial_phase and Engine.physics_ticks_per_second==hz)
	await frames(.8)
	print("CLIP_END ",("rewind" if reverse else "forward")," ",Engine.get_process_frames())
	print("PASS F6 RIFT TIME ",("REWIND" if reverse else "FORWARD"),": real short interval, actual world and calendar phase")
	host.queue_free()
	await process_frame
	quit()
