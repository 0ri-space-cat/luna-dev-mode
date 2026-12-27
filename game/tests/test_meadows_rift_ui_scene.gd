extends "res://tests/test_meadows_rift_ground.gd"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_ui_directed_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	var fox=w._fox
	var turtle:Node=w._spawn_demo_fauna("QA_UI_TURTLE","turtle","Черепашка",[Vector2(5290,490),Vector2(5350,510)],1.,1.)
	assert(is_instance_valid(fox) and is_instance_valid(turtle))
	var cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,cel)
	turtle.location_id=Region
	place(fox,Vector2(5240,490))
	place(turtle,Vector2(5290,490))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("ai_enabled",false)
	await frames(.35)
	u._observe_fauna()
	assert(u._encountered.has("fox") and u._encountered.has("turtle"))
	await setup_tool("bestiary")
	var ledger:Dictionary=u._encountered.duplicate(true)
	var known:Array=ledger.keys()
	var bodies:Array=w.entities.list_ids()
	assert(not w.rift._tool_pulse("bestiary",w.rift.states[Rift.tool_key("bestiary")]))
	await frames(.25)
	assert(not u.field_guide.visible and u._encountered==ledger)
	await pick("bestiary")
	assert(w.hud.activate_tool("bestiary") and u.open_field_guide())
	var page:String=u.field_guide._selected_id
	var original_text:String=u.field_guide._desc.get_parsed_text()
	print("CLIP_BEGIN bestiary ",Engine.get_process_frames())
	var pages:Dictionary={}
	for i in hz*2:
		await physics_frame
		if u.field_guide.rift_visual:pages[u.field_guide.rift_page_id]=true
	assert(pages.size()>=2 and pages.keys().all(func(id):return id in known))
	assert(u.field_guide._selected_id==page and u._encountered==ledger and u.field_guide._desc.get_parsed_text()!=original_text)
	u.field_guide.hide()
	await frames(.15)
	assert(not u.field_guide.rift_visual and u.field_guide._selected_id==page and u.field_guide._desc.get_parsed_text()==original_text)
	print("CLIP_END bestiary ",Engine.get_process_frames())
	# The pet is physically captured through the ordinary real capsule.
	assert(w.hud.activate_tool("tamagotchi"))
	place(w.actor,Vector2(5180,450))
	await frames(.15)
	assert(u.capsule.use(w._hack_pick_rect(fox).get_center()))
	await frames(1.7)
	assert(u.capsule.occupied() and u.capsule.body==fox)
	await dip("tamagotchi-care")
	var care:Vector2=u._tama_meters(fox)
	var health:float=fox.get_parameter("health")
	assert(not w.rift._tool_pulse("tamagotchi-care",w.rift.states[Rift.tool_key("tamagotchi-care")]))
	assert(u.open_tamagotchi())
	var shell=u.tama_shell
	var portrait:Texture2D=shell._portrait.texture
	var heading:String=shell._heading.text
	var original_meters:Vector3=Vector3(shell._health,shell._satiety,shell._mood)
	var pet_id:String=fox.entity_id
	var shown:Dictionary={}
	var values:Dictionary={}
	print("CLIP_BEGIN tamagotchi ",Engine.get_process_frames())
	for i in hz*2:
		await physics_frame
		if shell.rift_visual:
			shown[shell.rift_page_id]=true
			values[str(shell._rift_display_values)]=true
	assert(shown.size()>=2 and values.size()>=3 and shell.rift_visual)
	assert(shell._portrait.texture==portrait and Vector3(shell._health,shell._satiety,shell._mood)==original_meters)
	assert(u.capsule.body==fox and fox.get_parameter("health")==health and u._tama_meters(fox)==care)
	u._dismiss_tama()
	await frames(.15)
	assert(not shell.rift_visual and not shell._rift_ghost.visible and shell._portrait.self_modulate.a==1. and shell._heading.text==heading)
	print("CLIP_END tamagotchi ",Engine.get_process_frames())
	assert(w.entities.list_ids()==bodies and u._encountered==ledger)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	w=current_scene.world
	u=w.utility_artifacts
	assert(u.capsule.occupied() and u.capsule.body.entity_id==pet_id and u._tama_meters(u.capsule.body)==care)
	assert(not u.field_guide.visible and not u.tama_shell.visible and not u.field_guide.rift_visual and not u.tama_shell.rift_visual)
	print("PASS F6 RIFT UI: real two-page known book and pet portrait/meter lies, closed/ground dormant, exact real pet and ledger preserved")
	current_scene.queue_free()
	await process_frame
	quit()
