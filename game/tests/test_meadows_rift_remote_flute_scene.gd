extends "res://tests/test_meadows_rift_ground.gd"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_remote_flute_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	var fox=w._fox
	place(fox,Vector2(5300,490))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	var turtle:Node=w._spawn_demo_fauna("QA_MUSIC_TURTLE","turtle","Черепашка",[Vector2(5510,545),Vector2(5550,550)],1.,1.)
	assert(is_instance_valid(turtle))
	var cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,cel)
	turtle.location_id=Region
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("ai_enabled",false)
	var food=w.create_meadow_consumable("QA_REMOTE_DONUT","DONUT",Vector2(5360,500),0.)
	assert(is_instance_valid(food))
	await frames(.35)
	w.remote.discover_props()
	assert(w.remote._can_print("DONUT"))
	await setup_tool("remote")
	var serial:int=w.remote.created
	print("CLIP_BEGIN remote ",Engine.get_process_frames())
	arm("remote",913)
	for i in hz*12:
		await physics_frame
		if w.rift.actions.get(Rift.tool_key("remote"),0)>=4 and not is_instance_valid(w.remote.pending_spawn) and not is_instance_valid(w.remote.fx):break
	assert(w.rift.actions.get(Rift.tool_key("remote"),0)>=4)
	assert(w.remote.created>=serial+2 and w.remote.painted_hues.size()>=2,str([w.remote.created,w.remote.painted_hues]))
	var sizes:Array=[]
	for identity:String in w.entities.list_ids():
		if identity.begins_with("REMOTE_DONUT_"):sizes.append(float(w.entities.get_entity(identity).get_parameter("size")))
	assert(sizes.size()>=2 and not sizes.all(func(size):return is_equal_approx(size,float(food.get_parameter("size")))),str(sizes))
	print("REMOTE SIZES ",sizes," PAINT ",w.remote.painted_hues)
	print("CLIP_END remote ",Engine.get_process_frames())
	await pick("remote")
	w.rift.states[Rift.tool_key("remote")].delay=5.
	await setup_tool("flute")
	# The real source is placed well away from the animals. The rift
	# broadcasts through real clear lines across the visible screen.
	var source:Dictionary=w.rift.ground_source("flute")
	assert(not source.is_empty())
	for b in [fox,turtle]:
		b.set_parameter("asleep",false)
		b.set_parameter("ai_enabled",true)
		b.set_parameter("control_source","NONE")
		b.set_parameter("behavior_mode","AUTO")
		b.set_parameter("luna_relation","NEUTRAL")
	var origin:Vector2=fox.position
	var attracted:=false
	var moved:=false
	var asleep:=false
	var notes:=false
	print("CLIP_BEGIN flute ",Engine.get_process_frames())
	arm("flute",971)
	for i in hz*10:
		await physics_frame
		if not w.rift.flute_attraction_source().is_empty():
			if fox.music_interest.is_equal_approx(source.point) or turtle.music_interest.is_equal_approx(source.point):attracted=true
			if fox.position.distance_to(origin)>3.:moved=true
		notes=notes or not w.flute._rift_phrase.is_empty()
		asleep=asleep or (fox.get_parameter("asleep") and turtle.get_parameter("asleep"))
		if w.rift.actions.get(Rift.tool_key("flute"),0)>=5 and not w.flute._rift_phrase.is_empty():break
	assert(attracted and moved and asleep and notes,str([attracted,moved,asleep,notes]))
	await frames(.45)
	print("CLIP_END flute ",Engine.get_process_frames())
	assert(w.save_meadow_profile())
	var snap:Dictionary=Profile.make(w)
	assert(Profile.load_scene(host,host.profile_path))
	w=current_scene.world
	assert(w.remote.created>=serial+2 and w.remote.painted_hues.size()>=2)
	var restored:Dictionary=Profile.make(w).rift_states
	assert(restored.size()==snap.rift_states.size() and restored.keys().all(func(key):return snap.rift_states.has(key)),str([restored.keys(),snap.rift_states.keys()]))
	for key:String in restored:
		var before:Dictionary=snap.rift_states[key]
		var after:Dictionary=restored[key]
		assert(before.get("sequence",{})==after.get("sequence",{}) and before.seed==after.seed and before.pulse==after.pulse,str([before,after]))
		assert(absf(float(before.remaining)-float(after.remaining))<=.12 and absf(float(before.delay)-float(after.delay))<=.12,str([before,after]))
	print("PASS F6 RIFT REMOTE FLUTE: real print sizes, two paint waves, visible phrase, actual source attraction and sleep, persistent profile")
	current_scene.queue_free()
	await process_frame
	quit()
