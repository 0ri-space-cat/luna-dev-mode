extends "res://tests/test_meadows_rift_ground.gd"
## Real native footage, separate take per physical artifact. Editorial
## cuts only between takes; real dip, actual ground action and same art.
func begin_clip(id:String)->void:
	print("CLIP_BEGIN ",id," ",Engine.get_process_frames())

func end_clip(id:String,t:float)->void:
	await frames(t)
	print("CLIP_END ",id," ",Engine.get_process_frames())

func disarm(id:String)->void:
	w.rift.states.erase(Rift.tool_key(id))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_gallery_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	w.rift._rng.seed=92732
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	var fox:Node=w._fox
	place(fox,Vector2(5145,475))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	fox.record.set_component("ABILITY_SET",{"instances":{"GROUND_STOMP":module_token("STOMP")}})
	await frames(.25)
	var donut:Node=w.create_meadow_consumable("QA_GROUND_DONUT","DONUT",Vector2(5120,390),0.)
	assert(is_instance_valid(donut))
	# Isolated compass, clock and physical gravity pulses before the rest.
	begin_clip("compass")
	await setup_tool("compass")
	arm("compass",1)
	await frames(.25)
	assert(w.rift.compass_lifting() and donut.motion.elevation>1.)
	w.rift.states[Rift.tool_key("compass")].delay=5.
	await end_clip("compass",1.9)
	await pick("compass")
	disarm("compass")
	u.gravity_index=0
	begin_clip("hourglass")
	fox.set_parameter("behavior_mode","WANDER")
	fox.set_parameter("ai_enabled",true)
	await setup_tool("hourglass")
	await pulse("hourglass")
	await end_clip("hourglass",1.6)
	w.world_clock.set_pace_scale(1.)
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(fox,Vector2(5145,475))
	await pick("hourglass")
	disarm("hourglass")
	begin_clip("gravity-gun")
	for j in 3:
		var b:Node=w.create_meadow_consumable("QA_GALLERY_GRAVITY_%d"%j,"DONUT",[Vector2(5380,480),Vector2(5540,493),Vector2(5480,550)][j],0.)
		assert(is_instance_valid(b))
	await setup_tool("gravity-gun")
	arm("gravity-gun",1)
	await frames(.75)
	arm("gravity-gun",2)
	await end_clip("gravity-gun",1.1)
	await pick("gravity-gun")
	disarm("gravity-gun")
	begin_clip("wand")
	await setup_tool("wand")
	await pulse("wand")
	assert(w.rift._hack_panels.size()>0)
	await end_clip("wand",.85)
	await pick("wand")
	disarm("wand")
	begin_clip("portal-gun")
	await setup_tool("portal-gun")
	await pulse("portal-gun")
	assert(u.portals.pair_mask()!=0)
	u.portals.clear_pair()
	await end_clip("portal-gun",.85)
	await pick("portal-gun")
	disarm("portal-gun")
	begin_clip("camera")
	await setup_tool("camera")
	var locked:bool=u.camera_locked
	await pulse("camera")
	assert(locked!=u.camera_locked)
	u.return_camera()
	await end_clip("camera",.85)
	await pick("camera")
	disarm("camera")
	begin_clip("prism")
	await setup_tool("prism")
	await pulse("prism")
	await frames(.18)
	assert(w._prism_glass.visible and not w.prism_held())
	await end_clip("prism",.85)
	await pick("prism")
	disarm("prism")
	begin_clip("remote")
	await setup_tool("remote")
	await pulse("remote")
	await frames(2.)
	assert(w.remote.painted_hues.size()>0 or w.remote.created>0)
	await end_clip("remote",.85)
	await pick("remote")
	disarm("remote")
	begin_clip("laptop")
	await setup_tool("laptop")
	var runs:int=w.notebook.runs
	await pulse("laptop")
	assert(w.notebook.runs>runs and not w.notebook.has_focus_mode())
	await end_clip("laptop",.85)
	await pick("laptop")
	disarm("laptop")
	begin_clip("catalog")
	await setup_tool("catalog")
	var serial:int=u.summons.serial
	await pulse("catalog")
	await frames(2.)
	assert(u.summons.serial>serial and is_instance_valid(w.entities.get_entity(u.summons.live_id)))
	var printed:Node=w.entities.get_entity(u.summons.live_id)
	printed.set_parameter("behavior_mode","IDLE")
	printed.set_parameter("ai_enabled",false)
	await end_clip("catalog",.85)
	await pick("catalog")
	disarm("catalog")
	begin_clip("mia-lab")
	await setup_tool("mia-lab")
	serial=u.brewing._serial
	await pulse("mia-lab")
	await frames(1.)
	assert(u.brewing._serial>serial and w.rift.puddles.rows.has("PUDDLE_BREWED_VIAL_%d"%u.brewing._serial) and not is_instance_valid(w.entities.get_entity("BREWED_VIAL_%d"%u.brewing._serial)))
	await end_clip("mia-lab",.85)
	await pick("mia-lab")
	disarm("mia-lab")
	begin_clip("bestiary")
	await setup_tool("bestiary")
	await pick("bestiary")
	assert(w.hud.activate_tool("bestiary") and u.open_field_guide())
	assert(not w.rift._tool_pulse("bestiary",w.rift.states[Rift.tool_key("bestiary")]))
	await end_clip("bestiary",.85)
	u.field_guide.hide()
	await frames(.1)
	disarm("bestiary")
	begin_clip("scanner")
	await setup_tool("scanner")
	await pulse("scanner")
	var holder:Node=w.ability_owner()
	assert(holder.record.get_component("ABILITY_BANK").get("instances",{}).has("GROUND_STOMP"))
	await end_clip("scanner",.85)
	await pick("scanner")
	disarm("scanner")
	begin_clip("stamp")
	await setup_tool("stamp")
	await pulse("stamp")
	assert(u.reality_stamp.current().id=="GROUND_STOMP")
	await pulse("stamp")
	assert(not u.reality_stamp.marks.is_empty())
	await end_clip("stamp",.85)
	await pick("stamp")
	disarm("stamp")
	begin_clip("flute")
	await setup_tool("flute")
	# Reset sleep so the actual melody can change the creature.
	fox.set_parameter("asleep",false)
	for i in 4:
		await pulse("flute")
	assert(fox.get_parameter("asleep") or w.entities.get_entity(u.summons.live_id).get_parameter("asleep"))
	await end_clip("flute",.85)
	await pick("flute")
	disarm("flute")
	begin_clip("tamagotchi")
	await setup_tool("tamagotchi")
	await pulse("tamagotchi")
	await frames(1.7)
	assert(u.capsule.occupied())
	await end_clip("tamagotchi",.7)
	var pet:Node=u.capsule.body
	var pet_id:String=pet.entity_id
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	begin_clip("tamagotchi-care")
	await dip("tamagotchi-care")
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	await drop("tamagotchi-care")
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	var care:Vector2=u._tama_meters(pet)
	await pick("tamagotchi-care")
	assert(w.hud.activate_tool("tamagotchi-care") and u.open_tamagotchi())
	assert(u._tama_meters(pet)==care)
	await end_clip("tamagotchi-care",1.)
	u._dismiss_tama()
	await frames(.1)
	disarm("tamagotchi-care")
	begin_clip("tamagotchi-release")
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	await pulse("tamagotchi")
	await frames(1.6)
	await pulse("tamagotchi")
	await frames(1.7)
	assert(not u.capsule.occupied() and not pet.stowed and w.entities.get_entity(pet_id)==pet)
	await end_clip("tamagotchi-release",.5)
	await pick("tamagotchi")
	disarm("tamagotchi")
	begin_clip("luna-door")
	await setup_tool("luna-door")
	await pulse("luna-door")
	assert(w._showcase_ground["luna-door"].appearance.age<.7)
	await frames(1.)
	await end_clip("luna-door",.85)
	await pick("luna-door")
	disarm("luna-door")
	# Do not leave a second corrupted held tool active during this
	# independent time-button case. Expire the unrelated camera lease.
	if w.rift.states.has(Rift.tool_key("camera")):
		w.rift.states[Rift.tool_key("camera")].remaining=.01
		await frames(.15)
	begin_clip("time-button")
	await setup_tool("time-button")
	# Test actual forward controller from the ground with short historical
	# QA interval; original integration tests cover the full hour.
	u.time_forward.qa_short_interval=true
	var t:Dictionary=w.rift.states[Rift.tool_key("time-button")]
	# Tick selects a new delay and the time chaos uses the next random draw.
	for n in range(1,100):
		var seed:int=n
		for j in 2:seed=(seed*48271)%2147483647
		if float(seed)/2147483647.>=.5:
			t.seed=n
			break
	t.delay=.01
	for i in hz*2:
		await physics_frame
		if u.time_forward.active():break
	assert(u.time_forward.active() and u.time_forward._ground_activation and w.hud.active_tool()!="time-button")
	await frames(7.)
	assert(not u.time_forward.active() and u.time_forward.last_result=="COMPLETED")
	print("GROUND ACTION time-button forward FRAME ",Engine.get_process_frames())
	await end_clip("time-button",.5)
	print("PASS F6 RIFT INDIVIDUAL GALLERY")
	host.queue_free()
	await process_frame
	quit()
