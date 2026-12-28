extends "res://tests/test_meadows_rift_ground.gd"
## Continuous native stress take. Setup uses physical dips and ordinary
## tool drops, then no forced pulses or synchronized timers for 15 seconds.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_chaos_natural.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	w.rift._rng.seed=712903
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	var fox:Node=w._fox
	place(fox,Vector2(5530,495))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	var turtle:Node=w._spawn_demo_fauna("QA_CHAOS_TURTLE","turtle","Черепашка",[Vector2(5060,538),Vector2(5050,555)],1.,1.)
	assert(is_instance_valid(turtle))
	var cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,cel)
	turtle.location_id=Region
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("ai_enabled",false)
	for j in 5:
		var point:Vector2=[Vector2(5030,410),Vector2(5150,538),Vector2(5360,490),Vector2(5465,535),Vector2(5550,550)][j]
		assert(is_instance_valid(w.create_meadow_consumable("CHAOS_DONUT_%d"%j,"DONUT",point,0.)))
	await frames(.3)
	# Drop genuine sources in separate parts of the visible screen.
	var placements:Dictionary={"compass":Vector2(5210,510),"gravity-gun":Vector2(5370,465),"laptop":Vector2(5450,480),"remote":Vector2(5510,575),"catalog":Vector2(5250,570),"mia-lab":Vector2(5375,540),"tamagotchi":Vector2(5100,505),"wand":Vector2(5120,425)}
	for id:String in placements:
		for key:String in w.rift.states:w.rift.states[key].delay=5.
		await dip(id)
		for key:String in w.rift.states:w.rift.states[key].delay=5.
		var target:Vector2=placements[id]
		var near:=target+Vector2(-55.,18.)
		place(w.actor,near)
		await frames(.2)
		w.cam.force_update_scroll()
		assert(w.hud.activate_tool(id))
		assert(w._tool_floor_clear(id,target,0.),str([id,target,near]))
		await drag(w.hud.tool_center(),screen(target))
		await frames(.9)
		assert(not w.tool_is_carried(id),id)
		for key:String in w.rift.states:w.rift.states[key].delay=5.
		u.gravity_index=0
		w.world_clock.set_pace_scale(1.)
	place(w.actor,Vector2(5180,470))
	await frames(.2)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("scanner")) # uninfected: no hidden extra emitter
	for id:String in placements:
		var row:Dictionary=w.rift.states[Rift.tool_key(id)]
		row.remaining=60.
		row.delay=lerpf(1.0,4.7,w.rift._rand(row))
		assert(not w.rift.ground_source(id).is_empty(),id)
	print("CHAOS_BEGIN ",Engine.get_process_frames())
	var original:Dictionary={}
	for id:String in w.entities.list_ids():
		var b=w.entities.get_entity(id)
		if is_instance_valid(b):original[id]=[b.position,b.get_parameter("size"),b.get_parameter("mass")]
	var start_actions:Dictionary=w.rift.actions.duplicate()
	var puddles_seen:=false
	var ball_path:=0.
	var ball_last:Vector2=w._showcase_ground["tamagotchi"].point
	var air_body:=false
	var moved_food:=false
	var saw_window:=false
	var captured:=false
	var released:=false
	for i in hz*18:
		await physics_frame
		puddles_seen=puddles_seen or not w.rift.puddles.rows.is_empty()
		var ball_now:Vector2=w._showcase_ground["tamagotchi"].point
		ball_path+=ball_last.distance_to(ball_now)
		ball_last=ball_now
		for creature:Node in [w.actor,fox,turtle]:
			if is_instance_valid(creature) and not creature.stowed:air_body=air_body or creature.motion.elevation>5.
		var donut:Node=w.entities.get_entity("CHAOS_DONUT_0")
		if is_instance_valid(donut):moved_food=moved_food or donut.position.distance_to(original["CHAOS_DONUT_0"][0])>40.
		saw_window=saw_window or not w.rift._hack_panels.is_empty()
		if u.capsule.occupied():captured=true
		elif captured:released=true
		assert(w.pause_world.mode.is_empty() and not w.editor.visible and not u.has_window())
		for id:String in placements:
			assert(not w.tool_is_carried(id))

	print("CHAOS_END ",Engine.get_process_frames()," ACTIONS ",w.rift.actions)
	var distinct:=0
	var count:=0
	for id:String in placements:
		var key:=Rift.tool_key(id)
		var n:int=int(w.rift.actions.get(key,0))-int(start_actions.get(key,0))
		if n>0:distinct+=1
		count+=n
	assert(distinct>=6 and count>=16,str(w.rift.actions))
	assert(puddles_seen and ball_path>60. and moved_food and (air_body or saw_window),str([puddles_seen,ball_path,moved_food,air_body,saw_window,captured,released]))
	var ids:Array=w.entities.list_ids()
	var seen:Dictionary={}
	for id:String in ids:
		assert(not seen.has(id))
		seen[id]=true
	# A stored pet remains exactly the same registered body, never a clone.
	if u.capsule.occupied():assert(w.entities.get_entity(u.capsule.body.entity_id)==u.capsule.body and u.capsule.body.stowed)
	print("ENSEMBLE DETAILS puddles ",puddles_seen," ball_path ",ball_path," moved food ",moved_food," body air ",air_body," wand panels ",saw_window," captured/released ",captured,"/",released)
	assert(w.pause_world.mode.is_empty() and not w.editor.visible and w.hud.active_tool()=="scanner")
	# The eight independent leases share one full state. Wait for a real
	# transaction boundary, not a reset/forced stop, then round-trip the
	# mixed world while the sources retain their active timers and phases.
	for i in hz*8:
		if w._profile_quiet():break
		await physics_frame
	assert(w._profile_quiet(),"No safe mixed checkpoint")
	var before:Dictionary=Profile.make(w)
	var old_ids:Array=w.entities.list_ids()
	assert(w.save_meadow_profile(),"Mixed chaos snapshot rejected")
	if hz==30:
		# The real run drives a donut close to the oblique native rim. Its
		# legal checkpoint must load, but an otherwise identical counterfeit
		# with the physical footprint intersecting that rim must not.
		var bad:Dictionary=JSON.parse_string(JSON.stringify(before,"",true,true))
		for state:Dictionary in bad.world.entities:
			if state.id!="CHAOS_DONUT_1":continue
			state.position=[5042.,694.]
			state.motion.grounded=false
			state.motion.elevation=0.
			state.motion.vertical_speed=0.
		assert(not Profile._preflight(w,bad,host.profile_path),"Intersecting native contour accepted")
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	u=w.utility_artifacts
	assert(w.entities.list_ids()==old_ids and w.hud.active_tool()=="scanner")
	for state:Dictionary in before.world.entities:
		if state.id!="CHAOS_DONUT_1":continue
		var restored:Node=w.entities.get_entity(state.id)
		assert(restored.position.distance_to(Vector2(state.position[0],state.position[1]))<.001)
		assert(restored._impulse_velocity.distance_to(Vector2(state.dynamics.impulse_velocity[0],state.dynamics.impulse_velocity[1]))<.001)
	assert(w.rift.states.size()==before.rift_states.size() and w.rift.puddles.rows.size()==before.potion_puddles.size())
	for key:String in before.rift_states:
		assert(JSON.parse_string(JSON.stringify(w.rift.states[key],"",true,true))==JSON.parse_string(JSON.stringify(before.rift_states[key],"",true,true)),key)
	for id:String in placements:assert(not w.tool_is_carried(id))
	if not before.capsule.is_empty():
		assert(u.capsule.occupied() and u.capsule.body.entity_id==before.capsule and u.capsule.body.stowed)
	await frames(4.)
	assert(not w.rift.actions.is_empty() and w.pause_world.mode.is_empty())
	print("PASS F6 RIFT NATURAL CHAOS: unforced independent actions from ",distinct," tools / ",count," real commits; mixed profile and resumed actions")
	host.queue_free()
	await process_frame
	quit()
