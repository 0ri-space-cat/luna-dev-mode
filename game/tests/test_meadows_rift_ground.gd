extends SceneTree
# Drop and retrieve actual tool art; leave the active HUD selection unrelated
# to the emitter. All actions commit through the same F6 world.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
const Tools=preload("res://scripts/meadows/meadow_tool_showcase.gd")
const Fixture="res://tests/fixtures/meadow_rift_catalog.json"
const Region="QA_SPATIAL_TEMPLATE"
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w._input(e)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	w._input(e)
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,Region))
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func ready():
	for i in hz*7:
		if w._can_use_scene_controls():break
		await physics_frame
	assert(w._can_use_scene_controls(),str(["not ready",w.actor.motion.grounded,w.actor.accepts_player_input(),w.actor.get_parameter("health"),w.actor.position,w.pause_world.mode,w._target,w._tab_clock]))
func drag(from:Vector2,to:Vector2):
	mouse(from,true)
	assert(not w._drag_id.is_empty(),str([from,w.hud.hit(from),w._can_use_scene_controls(),w.actor.position,w.actor.motion.grounded,w.actor.accepts_player_input(),w.hud.active_tool(),w._showcase_tool_at(from),w._target,w.hud.bag_open]))
	aim(to)
	await frames(.95)
	mouse(to,false)
	await frames(.12)
	assert(w._drag_id.is_empty())
func screen(point:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*point
func dip(id:String):
	await ready()
	place(w.actor,Vector2(5180,420))
	await frames(.16)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool(id),id)
	print("DIP ",id," FRAME ",Engine.get_process_frames())
	await drag(w.hud.tool_center(),screen(Vector2(5250,420)))
	assert(w.rift.contaminated(id,true) and w.tool_is_carried(id),id)
	var row:Dictionary=w.rift.states[Rift.tool_key(id)]
	row.delay=5.
	row.remaining=60.
func drop(id:String):
	await ready()
	assert(w.hud.activate_tool(id),id)
	var point:=Vector2.INF
	# All true dry support, outside rupture and current body footprint.
	for p:Vector2 in [Vector2(5100,420),Vector2(5180,340),Vector2(5180,505),Vector2(5095,460),Vector2(5110,370),Vector2(5260,480),Vector2(5225,515),Vector2(5265,363),Vector2(5085,425)]:
		if id=="wand":
			if w._can_drop_at(w.actor,p,0.) and w._clear_of_ground_tools(id,p):point=p;break
		elif w._tool_floor_clear(id,p,0.):point=p;break
	assert(point.is_finite(),id)
	await drag(w.hud.tool_center(),screen(point))
	await frames(1.)
	assert(not w.tool_is_carried(id),id)
	assert(not w.rift.ground_source(id).is_empty(),"No physical source "+id)
	var row:Dictionary=w.rift.states[Rift.tool_key(id)]
	row.delay=5.
	row.remaining=60.
	assert(w.hud.activate_tool("time-button" if id!="time-button" else "camera"))
func pick(id:String):
	await ready()
	if w.rift.states.has(Rift.tool_key(id)):w.rift.states[Rift.tool_key(id)].delay=5.
	# Real moving emitters cannot be grabbed while up in the air; let the
	# existing drop integrator finish before the real pickup gesture.
	for i in hz*4:
		var drop=w._wand_drop_motion if id=="wand" else w._showcase_ground[id].drop
		if drop.grounded:break
		await physics_frame
	var art:Sprite2D=w.rift._tool_art(id)
	assert(is_instance_valid(art),id)
	var physical:Vector2=w.projection.ground_position if id=="wand" else w._showcase_ground[id].point
	if not w._ground_tool_reachable(physical,0.):
		# QA repositions only the subject to a nearby legal support; the
		# pickup itself remains the real pointer gesture.
		for offset:Vector2 in [Vector2(50,0),Vector2(-50,0),Vector2(0,50),Vector2(0,-50)]:
			if w.utility_artifacts.portals._arrival_safe(w.actor,physical+offset,0.,1.,0.,Region,false):
				place(w.actor,physical+offset)
				break
		await frames(.15)
		w.cam.force_update_scroll()
		assert(w._ground_tool_reachable(physical,0.),id)
	var from:Vector2=(art.get_global_transform_with_canvas()*art.get_rect()).get_center()
	await drag(from,w.hud.tool_center())
	assert(w.tool_is_carried(id),id)
	assert(w.hud.activate_tool("time-button" if id!="time-button" else "camera"))
func arm(id:String,seed:=0):
	var row:Dictionary=w.rift.states[Rift.tool_key(id)]
	row.remaining=60.
	row.delay=.05
	if seed>0:row.seed=seed
func pulse(id:String,limit:=7.):
	var k:=Rift.tool_key(id)
	var count:int=w.rift.actions.get(k,0)
	arm(id)
	for i in ceili(hz*limit):
		await physics_frame
		if w.rift.actions.get(k,0)>count:break
	await process_frame
	assert(w.rift.actions.get(k,0)>count,"No physical ground pulse: "+id)
	assert(w.pause_world.mode.is_empty() and not w.editor.visible and not w.utility_artifacts.has_window(),id)
	if id!="prism":w.rift.states[k].delay=5.
	print("GROUND ACTION ",id," FRAME ",Engine.get_process_frames())
func setup_tool(id:String):
	await dip(id)
	await drop(id)
func module_token(ability:String)->Dictionary:return {"ability_id":ability,"enabled":true,"protected":false}
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_ground_%d_%d.json"%[hz,root.size.x]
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
	# Three simultaneous emitters, independent of the selected inventory tool.
	for id in ["compass","hourglass","gravity-gun"]:await setup_tool(id)
	var gravity:int=u.gravity_index
	var pace:float=w.world_clock.scale()
	var count:Dictionary=w.rift.actions.duplicate()
	for id in ["compass","hourglass","gravity-gun"]:arm(id)
	await frames(.4)
	assert(u.gravity_index==gravity and w.rift.compass_field() and w.world_clock.scale()!=pace and w.rift.actions.get(Rift.tool_key("gravity-gun"),0)>count.get(Rift.tool_key("gravity-gun"),0))
	assert(donut._impulse_velocity.length()>0. or donut.position.distance_to(Vector2(5120,390))>1.)
	print("GROUND ACTION compass, hourglass, gravity-gun together FRAME ",Engine.get_process_frames())
	w.hud.bag_open=true
	gravity=u.gravity_index
	var compass_actions:int=w.rift.actions.get(Rift.tool_key("compass"),0)
	arm("compass")
	await frames(.5)
	assert(w.hud.bag_open and u.gravity_index==gravity and w.rift.actions.get(Rift.tool_key("compass"),0)>compass_actions)
	w.hud.bag_open=false
	u.gravity_index=0
	# Finish the exercised mixed scene before moving to 16 independent
	# test subjects; no unrelated pulses while the fixture is reset.
	for id in ["compass","hourglass","gravity-gun"]:
		var row:Dictionary=w.rift.states[Rift.tool_key(id)]
		w.rift._finish_scene(id,row)
		row.delay=5.
	w.world_clock.set_pace_scale(1.)
	await frames(1.3)
	for id in ["compass","hourglass","gravity-gun"]:await pick(id)
	# Recovered but unselected infected tool must not act.
	assert(w.hud.active_tool()=="time-button")
	var dormant:int=w.rift.actions.get(Rift.tool_key("compass"),0)
	arm("compass")
	await frames(.3)
	assert(w.rift.actions.get(Rift.tool_key("compass"),0)==dormant)
	await setup_tool("wand")
	await pulse("wand")
	assert(w.rift._hack_panels.size()>0)
	await pick("wand")
	await setup_tool("portal-gun")
	await pulse("portal-gun")
	assert(u.portals.pair_mask()!=0)
	u.portals.clear_pair()
	await pick("portal-gun")
	await setup_tool("camera")
	var locked:bool=u.camera_locked
	await pulse("camera")
	assert(locked!=u.camera_locked)
	u.return_camera()
	await pick("camera")
	await setup_tool("prism")
	await pulse("prism")
	await frames(.18)
	assert(not w._prism_glass.visible and not w.prism_held() and not w.rift.prism_ground_pulse().is_empty())
	await pick("prism")
	await setup_tool("remote")
	await pulse("remote")
	await frames(2.)
	assert(w.remote.painted_hues.size()>0 or w.remote.created>0)
	await pick("remote")
	await setup_tool("laptop")
	var runs:int=w.notebook.runs
	await pulse("laptop")
	assert(w.notebook.runs>runs and not w.notebook.has_focus_mode())
	await pick("laptop")
	await setup_tool("catalog")
	var serial:int=u.summons.serial
	await pulse("catalog")
	await frames(2.)
	assert(u.summons.serial>serial and is_instance_valid(w.entities.get_entity(u.summons.live_id)))
	var printed:Node=w.entities.get_entity(u.summons.live_id)
	printed.set_parameter("behavior_mode","IDLE")
	printed.set_parameter("ai_enabled",false)
	await pick("catalog")
	await setup_tool("mia-lab")
	serial=u.brewing._serial
	await pulse("mia-lab")
	await frames(1.)
	assert(u.brewing._serial>serial and w.rift.puddles.rows.has("PUDDLE_BREWED_VIAL_%d"%u.brewing._serial) and not is_instance_valid(w.entities.get_entity("BREWED_VIAL_%d"%u.brewing._serial)))
	await pick("mia-lab")
	await setup_tool("bestiary")
	assert(not w.rift._tool_pulse("bestiary",w.rift.states[Rift.tool_key("bestiary")]) and not u.field_guide.visible)
	await pick("bestiary")
	assert(w.hud.activate_tool("bestiary") and u.open_field_guide())
	await frames(.5)
	assert(u.field_guide.rift_visual)
	u.field_guide.hide()
	await frames(.1)
	await setup_tool("scanner")
	var holder:Node=w.ability_owner()
	var stock:Dictionary=holder.record.get_component("ABILITY_BANK").duplicate(true)
	await pulse("scanner")
	assert(holder.record.get_component("ABILITY_BANK")==stock)
	assert(fox.record.get_component("ABILITY_SET").get("instances",{}).has("GROUND_STOMP"))
	assert(w.entities.list_ids().any(func(id):return w.entities.get_entity(id).record.get_component("ABILITY_SET").get("instances",{}).keys().any(func(token):return token.begins_with("RIFT_MODULE_"))))
	await pick("scanner")
	await setup_tool("stamp")
	var template:Dictionary=u.reality_stamp.current().duplicate(true)
	await pulse("stamp")
	assert(u.reality_stamp.current()==template and not u.reality_stamp.marks.is_empty())
	assert(u.reality_stamp.marks.values().all(func(mark):return mark.get("rift",false)))
	await pick("stamp")
	await setup_tool("flute")
	# Reset sleep so the actual melody can change the creature.
	fox.set_parameter("asleep",false)
	for i in 4:
		await pulse("flute")
	assert(fox.get_parameter("asleep") or w.entities.get_entity(u.summons.live_id).get_parameter("asleep"))
	await pick("flute")
	await setup_tool("tamagotchi")
	await pulse("tamagotchi")
	await frames(1.7)
	assert(u.capsule.occupied())
	var pet:Node=u.capsule.body
	var pet_id:String=pet.entity_id
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	await dip("tamagotchi-care")
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	await drop("tamagotchi-care")
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	var care:Vector2=u._tama_meters(pet)
	assert(not w.rift._tool_pulse("tamagotchi-care",w.rift.states[Rift.tool_key("tamagotchi-care")]) and u._tama_meters(pet)==care)
	await pick("tamagotchi-care")
	assert(w.hud.activate_tool("tamagotchi-care") and u.open_tamagotchi())
	await frames(.5)
	assert(u.tama_shell.rift_visual and u._tama_meters(pet)==care)
	u._dismiss_tama()
	await frames(.1)
	w.rift.states[Rift.tool_key("tamagotchi")].delay=5.
	await pulse("tamagotchi")
	await frames(1.6)
	await pulse("tamagotchi")
	await frames(1.7)
	assert(not u.capsule.occupied() and not pet.stowed and w.entities.get_entity(pet_id)==pet)
	await pick("tamagotchi")
	await setup_tool("luna-door")
	await pulse("luna-door")
	await frames(2.6)
	var addresses=w.luna_door.addresses
	if w.actor.location_id!=Region:
		# Corruption discards the return threshold immediately after arrival.
		assert(w.actor.location_id in w.spatial.rift_destinations() and not addresses.active() and addresses.nearest().is_empty())
		assert(Travel.move_to_address(w,w.actor,Region))
	else:assert(addresses.root_target() in w.spatial.rift_destinations())
	await frames(.5)
	await pick("luna-door")
	# Do not leave a second corrupted held tool active during this
	# independent time-button case. Expire the unrelated camera lease.
	if w.rift.states.has(Rift.tool_key("camera")):
		w.rift.states[Rift.tool_key("camera")].remaining=.01
		await frames(.15)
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
	# Keep physical ground tool, exact identity and lease through save/load.
	t.delay=5.
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.4)
	host=current_scene
	w=host.world
	assert(not w.tool_is_carried("time-button") and not w.rift.ground_source("time-button").is_empty())
	assert(Travel.move_to_address(w,w.actor,"ET_MEADOWS_ART_TEST"))
	await frames(.2)
	assert(w.rift.ground_source("time-button").is_empty())
	arm("time-button")
	await frames(.3)
	assert(not w.utility_artifacts.time_forward.active() and not w.history_jump_pending and w.rift.actions.get(Rift.tool_key("time-button"),0)==0)
	print("PASS F6 RIFT GROUND: nineteen tools, simultaneous real emitters, dormant inventory, actual tool identities and profile ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
