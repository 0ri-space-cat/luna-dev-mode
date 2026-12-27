extends "res://tests/test_meadows_rift_ground.gd"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_directed_content_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	var fox:Node=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(fox,Vector2(5480,495))
	var turtle:Node=w._spawn_demo_fauna("QA_DIRECTED_TURTLE","turtle","Черепашка",[Vector2(5520,530),Vector2(5540,550)],1.,1.)
	assert(is_instance_valid(turtle))
	var cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,cel)
	turtle.location_id=Region
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("ai_enabled",false)
	var donut:Node=w.create_meadow_consumable("DIRECTED_COLOR_DONUT","DONUT",Vector2(5430,525),0.)
	assert(is_instance_valid(donut))
	await frames(.2)
	var size:float=donut.get_parameter("size")
	await dip("wand")
	print("CLIP_BEGIN wand ",Engine.get_process_frames())
	arm("wand",1993)
	await frames(.22)
	assert(w.remote.painted_hues.has(donut.entity_id) and not is_equal_approx(float(donut.get_parameter("size")),size),str([w.remote.painted_hues,donut.get_parameter("size")]))
	await frames(.65)
	print("CLIP_END wand ",Engine.get_process_frames())
	print("WAND DONUT real size and persisted color ",donut.get_parameter("size")," ",w.remote.painted_hues[donut.entity_id])
	await dip("laptop")
	var initial_runs:int=w.notebook.runs
	w.notebook._unbound.clear()
	w.notebook.installed.clear()
	var bank:Dictionary=w.notebook._my_scripts().duplicate(true)
	assert(bank.is_empty())
	print("CLIP_BEGIN laptop ",Engine.get_process_frames())
	arm("laptop",7128)
	var before_actions:int=w.rift.actions.get(Rift.tool_key("laptop"),0)
	for i in hz*4:
		await physics_frame
		if w.rift.actions.get(Rift.tool_key("laptop"),0)>=before_actions+3 and not w.rift.states[Rift.tool_key("laptop")].has("sequence"):break
	assert(w.rift.actions.get(Rift.tool_key("laptop"),0)>=before_actions+3 and w.notebook.runs>initial_runs+3 and w.notebook._my_scripts()==bank)
	await frames(.45)
	print("CLIP_END laptop ",Engine.get_process_frames())
	print("NOTEBOOK ",w.notebook.runs-initial_runs," language commands across three motifs")
	await dip("catalog")
	var initial_serial:int=u.summons.serial
	var prior:Array=w.entities.list_ids()
	print("CLIP_BEGIN catalog ",Engine.get_process_frames())
	arm("catalog",3173)
	for i in hz*10:
		await physics_frame
		if u.summons.serial>=initial_serial+3 and not is_instance_valid(u.summons.pending):break
	assert(u.summons.serial>=initial_serial+3,"three real printer transactions")
	var prints:Array=[]
	for id in w.entities.list_ids():
		if not id in prior and id.begins_with("CATALOG_"):prints.append(id)
	assert(prints.size()>=3,str(prints))
	await frames(.6)
	print("CLIP_END catalog ",Engine.get_process_frames())
	print("CATALOG ",prints)
	print("PASS F6 DIRECTED CONTENT: colored resized real donut, three script motifs without touching bank, three actual creature prints")
	host.queue_free()
	await process_frame
	quit()
