extends "res://tests/test_meadows_rift_ground.gd"
## Continuous native stress take. Setup uses physical dips and ordinary
## tool drops, then no forced pulses or synchronized timers for 15 seconds.
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,"ET_RIFT_SANDBOX"))
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://data/meadows/stroll_catalog.json"
	host.profile_path="user://rift_chaos_natural.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	w.rift._rng.seed=712903
	assert(Travel.move_to_address(w,w.actor,"ET_RIFT_SANDBOX"))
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
	turtle.location_id="ET_RIFT_SANDBOX"
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("ai_enabled",false)
	for j in 5:
		var point:Vector2=[Vector2(5030,410),Vector2(5150,538),Vector2(5360,490),Vector2(5465,535),Vector2(5550,550)][j]
		assert(is_instance_valid(w.create_meadow_consumable("CHAOS_DONUT_%d"%j,"DONUT",point,0.)))
	await frames(.3)
	# Drop genuine sources in separate parts of the visible screen.
	var placements:Dictionary={"compass":Vector2(5210,510),"gravity-gun":Vector2(5370,465),"laptop":Vector2(5450,480),"remote":Vector2(5510,575),"catalog":Vector2(5250,570),"wand":Vector2(5120,425)}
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
	place(w.actor,Vector2(5180,420))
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
	await frames(15.)
	var printed:Array[Node]=[]
	for identity:String in w.entities.list_ids():
		if identity.begins_with("CATALOG_") and not original.has(identity):printed.append(w.entities.get_entity(identity))
	print("DURABLE CATALOG ",printed.size())
	assert(printed.size()>=2,"Catalog must leave real creatures in world")
	print("CHAOS_END ",Engine.get_process_frames()," ACTIONS ",w.rift.actions)
	var distinct:=0
	var count:=0
	for id:String in placements:
		var key:=Rift.tool_key(id)
		var n:int=int(w.rift.actions.get(key,0))-int(start_actions.get(key,0))
		if n>0:distinct+=1
		count+=n
	assert(distinct>=3 and count>=8,str(w.rift.actions))
	assert(w.pause_world.mode.is_empty() and not w.editor.visible and w.hud.active_tool()=="scanner")
	print("PASS F6 RIFT NATURAL CHAOS: unforced independent actions from ",distinct," tools / ",count," real commits")
	host.queue_free()
	await process_frame
	quit()
