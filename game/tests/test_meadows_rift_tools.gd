extends SceneTree
# Real F6 scene, physical held art dips and runtime pulses, not fake effects.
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
func dip(id:String):
	place(w.actor,Vector2(5180,420))
	await frames(.15)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool(id),id)
	var target:Vector2=w.get_viewport().get_canvas_transform()*Vector2(5250,420)
	mouse(w.hud.tool_center(),true)
	assert(not w._drag_id.is_empty(),id)
	aim(target)
	await frames(.95)
	assert(w.rift.contaminated(id,true),id)
	mouse(target,false)
	await frames(.12)
	assert(w._drag_id.is_empty() and w.tool_is_carried(id),id)
func pulse(id:String,limit:=7.):
	var k:=Rift.tool_key(id)
	assert(w.rift.contaminated(id,true),id)
	# Isolate each behavior; all leases originated from real dips above.
	w.rift.states[k].remaining=60.
	w.rift.states[k].delay=.05
	var count:int=w.rift.actions.get(k,0)
	for i in ceili(hz*limit):
		await physics_frame
		if w.rift.actions.get(k,0)>count:break
	await process_frame
	if w.rift.states.has(k):w.rift.states[k].delay=5.
	assert(w.rift.actions.get(k,0)>count,"No actual pulse: "+id)
	assert(w.pause_world.mode.is_empty() and not w.editor.visible and not w.utility_artifacts.has_window(),id)
	print("ACTION ",id)
func module_token(ability:String)->Dictionary:
	return {"ability_id":ability,"enabled":true,"protected":false}
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_tools_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	w.rift._rng.seed=93732
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	var fox:Node=w._fox
	assert(is_instance_valid(fox))
	place(fox,Vector2(5240,490))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	fox.record.set_component("ABILITY_SET",{"instances":{"RIFT_TEST_STOMP":module_token("STOMP")}})
	await frames(.3)
	w.cam.force_update_scroll()
	# All tool entries must be dippable, including the actual remote.
	var known:Array=Tools.IDs.duplicate()
	known.append("remote")
	for id:String in known:
		await dip(id)
		# Verify persistent identity without letting earlier autonomous
		# effects interfere with the next physical gesture.
		w.rift.states[Rift.tool_key(id)].delay=5.0
		w.rift.states[Rift.tool_key(id)].remaining=60.0
	assert(known.size()==19 and w.rift.states.size()==known.size(),str(w.rift.states.keys()))
	# Reset only the QA clock between independent real pulses.
	for key:String in w.rift.states:
		w.rift.states[key].remaining=60.
		w.rift.states[key].delay=5.
	assert(w.hud.activate_tool("portal-gun"))
	await pulse("portal-gun")
	assert(u.portals.pair_mask()!=0)
	u.portals.clear_pair()
	assert(w.hud.activate_tool("camera"))
	var locked:bool=u.camera_locked
	await pulse("camera")
	assert(locked!=u.camera_locked)
	u.return_camera()
	assert(w.hud.activate_tool("flute"))
	await pulse("flute")
	assert(not w.flute._rift_phrase.is_empty())
	await pulse("flute")
	assert(not w.rift.flute_attraction_source().is_empty())
	fox.set_parameter("asleep",false)
	# Remote either uses the real paint FX or learned item print.
	assert(w.hud.activate_tool("remote"))
	await pulse("remote")
	await frames(2.)
	assert(w.remote.painted_hues.size()>0 or w.remote.created>0)
	assert(w.hud.activate_tool("prism"))
	var zoom:float=w._prism_zoom_target
	await pulse("prism")
	assert(zoom==w._prism_zoom_target,"Corruption must not change the real optical zoom")
	assert(w.hud.activate_tool("laptop"))
	var runs:int=w.notebook.runs
	await pulse("laptop")
	assert(w.notebook.runs>runs and not w.notebook.has_focus_mode())
	assert(w.hud.activate_tool("catalog"))
	var serial:int=u.summons.serial
	await pulse("catalog")
	await frames(2.)
	assert(u.summons.serial>serial and not u.summons.live_id.is_empty() and w.entities.get_entity(u.summons.live_id)!=null)
	assert(w.hud.activate_tool("mia-lab"))
	serial=u.brewing._serial
	await pulse("mia-lab")
	await frames(1.)
	assert(u.brewing._serial>serial)
	var pool:Dictionary=w.rift.puddles.rows.get("PUDDLE_BREWED_VIAL_%d"%u.brewing._serial,{})
	assert(not pool.is_empty() and pool.effects[0].id in ["COLOR","RAINBOW"] and not is_instance_valid(w.entities.get_entity("BREWED_VIAL_%d"%u.brewing._serial)))
	assert(w.hud.activate_tool("bestiary"))
	assert(not w.rift._tool_pulse("bestiary",w.rift.states[Rift.tool_key("bestiary")]) and not u.field_guide.visible)
	assert(u.open_field_guide())
	await frames(.5)
	assert(u.field_guide.rift_visual and u.field_guide.rift_page_id in u._encountered)
	u.field_guide.hide()
	await frames(.1)
	assert(not u.field_guide.rift_visual)
	assert(w.hud.activate_tool("scanner"))
	# The anomaly now grants abilities from the full real runtime catalog,
	# leaving the ordinary original token and player stock unchanged.
	var holder:Node=w.ability_owner()
	var stock:Dictionary=holder.record.get_component("ABILITY_BANK").duplicate(true)
	await pulse("scanner")
	assert(fox.record.get_component("ABILITY_SET").get("instances",{}).has("RIFT_TEST_STOMP"))
	assert(holder.record.get_component("ABILITY_BANK")==stock)
	assert(w.entities.list_ids().any(func(id):return w.entities.get_entity(id).record.get_component("ABILITY_SET").get("instances",{}).keys().any(func(token):return token.begins_with("RIFT_MODULE_"))))
	assert(w.hud.activate_tool("stamp"))
	var template:Dictionary=u.reality_stamp.current().duplicate(true)
	await pulse("stamp")
	assert(u.reality_stamp.current()==template and not u.reality_stamp.marks.is_empty())
	assert(u.reality_stamp.marks.values().all(func(mark):return mark.get("rift",false)))
	assert(w.hud.activate_tool("tamagotchi"))
	await pulse("tamagotchi")
	await frames(1.7)
	assert(u.capsule.occupied())
	var pet:Node=u.capsule.body
	var pet_id:String=pet.entity_id
	assert(w.hud.activate_tool("tamagotchi-care"))
	var care:Vector2=u._tama_meters(pet)
	assert(not w.rift._tool_pulse("tamagotchi-care",w.rift.states[Rift.tool_key("tamagotchi-care")]))
	assert(u.open_tamagotchi())
	await frames(.5)
	assert(u.tama_shell.rift_visual and u._tama_meters(pet)==care)
	u._dismiss_tama()
	await frames(.1)
	assert(not u.tama_shell.rift_visual)
	assert(w.hud.activate_tool("tamagotchi"))
	await pulse("tamagotchi")
	await frames(1.7)
	assert(not u.capsule.occupied() and not pet.stowed and w.entities.get_entity(pet_id)==pet)
	# A physical threshold needs an unoccupied doorway footprint.
	place(w.actor,Vector2(5580,535))
	await frames(.3)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("luna-door"))
	await pulse("luna-door")
	assert(not w.tool_is_carried("luna-door") and not u.has_window() and not w.luna_door.running())
	await frames(1.)
	assert(w._showcase_ground.has("luna-door"))
	# Persist the real effects and corruption leases; no broken UI or duplicates.
	assert(w.save_meadow_profile())
	var snap:Dictionary=Profile.make(w)
	assert(snap.rift_states.has(Rift.tool_key("luna-door")) and snap.rift_states.has(Rift.tool_key("catalog")))
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.4)
	host=current_scene
	w=host.world
	assert(w.rift.contaminated("catalog",true) and w._showcase_ground.has("luna-door") and w.entities.get_entity(pet_id)!=null)
	print("PASS F6 RIFT TOOL COVERAGE: 19 real dips, ten new real tool functions, actual effects and persistent state ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
