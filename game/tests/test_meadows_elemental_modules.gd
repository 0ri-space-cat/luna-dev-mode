extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const FIRE:="FIRE_BREATH"
const BOLT:="ELECTRICITY"
const Thermal=preload("res://scripts/skeleton/thermal_reactions_2d.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	if b.get("spell_flee_remaining")!=null:
		b.spell_flee_remaining=0.0
		b.spell_fright_remaining=0.0
		b._panic_running=false
	b._sync_projection()
func press_g(at:Vector2):
	var vp:Viewport=w.get_viewport()
	var move:=InputEventMouseMotion.new()
	move.position=at
	vp.push_input(move,true)
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_E
	key.pressed=true
	vp.push_input(key,true)
	key.pressed=false
	vp.push_input(key,true)
# Normal F6 does not create the old QA turtle. Materialize the approved
# real Catalog form first, then the same module exercise runs on its body.
func test_turtle()->Node:
	if is_instance_valid(w._turtle):return w._turtle
	place(w.actor,Vector2(550,530))
	await frames(3)
	var summons=w.utility_artifacts.summons
	assert(w.hud.activate_tool("catalog"))
	var form:Dictionary={"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0],"default_size":.8}
	var point:Vector2=summons.find_support(.8)
	assert(point.is_finite() and summons.begin(form,"original",point))
	for i in hz*4:
		if not summons.live_id.is_empty() and not is_instance_valid(summons.pending):break
		await physics_frame
	var turtle:Node=w.entities.get_entity(summons.live_id)
	assert(is_instance_valid(turtle) and turtle.record.category=="turtle")
	assert(w.hud.activate_tool("wand"))
	return turtle

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_ELEMENT_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://element_%d.json"%OS.get_process_id()
		host.display_path="user://element_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_turtle_enabled=true
		w.profile_path="user://element_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	var actor=w.actor
	var fox=w._fox
	var turtle=await test_turtle()
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var active=w.module_runtime.directed
	var contacts:Array=[]
	active.landed.connect(func(ability,source,target):contacts.append([ability,source,target]))
	w.cam.position_smoothing_enabled=false
	fox.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("behavior_mode","IDLE")
	place(actor,Vector2(490,410))
	place(fox,Vector2(620,450))
	place(turtle,Vector2(870,450))
	await frames(4)
	assert(Runtime.supports(FIRE) and Runtime.supports(BOLT))
	assert(not active.request(turtle,FIRE,fox))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"FIRE_TOKEN":{"ability_id":FIRE,"enabled":true,"protected":false},"BOLT_TOKEN":{"ability_id":BOLT,"enabled":true,"protected":false}}}))
	place(turtle,Vector2(760,450))
	place(fox,Vector2(635,450))
	place(actor,Vector2(550,530))
	await frames(4)
	var mana:float=w.mana
	var casts:int=w.fire.releases
	var hp:int=fox.get_parameter("health")
	assert(active.request(turtle,FIRE,fox) and not active.request(turtle,BOLT,fox))
	await frames(2)
	assert(contacts.is_empty() and fox.thermal_state.is_empty())
	var age:float=active.actions[turtle.entity_id].age
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.3))
	assert(absf(active.actions[turtle.entity_id].age-age)<.04 and contacts.is_empty())
	assert(w.world_clock.set_pace_scale(1.0))
	await frames(roundi(hz*.42))
	assert(contacts==[[FIRE,turtle.entity_id,fox.entity_id]] and fox.thermal_state.get("mode")=="burn" and fox.get_parameter("health")<hp)
	assert(w.fire.releases==casts and w.mana>=mana)
	await frames(roundi(hz*.5))
	assert(not active.busy() and not turtle.has_meta(&"module_aim"))
	# A wet target is not ignited. A newly inserted wall during real flight
	# intercepts the emission; the endpoint does not receive a scripted hit.
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(2)
	fox.thermal_state={"mode":"wet","remaining":6.0}
	var n:int=contacts.size()
	assert(active.request(turtle,FIRE,fox))
	await frames(roundi(hz*.8))
	assert(contacts.size()==n and fox.thermal_state.get("mode")=="wet")
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(2)
	fox.thermal_state={}
	assert(active.request(turtle,FIRE,fox))
	await frames(roundi(hz*.16))
	var wall:Dictionary={"bounds":Rect2(690,410,12,80),"height":130.0,"layer":1}
	w._walls.append(wall)
	await frames(roundi(hz*.6))
	assert(fox.thermal_state.is_empty() and contacts.size()==n and not active.busy())
	assert(not active.request(turtle,FIRE,fox))
	w._walls.erase(wall)
	# After emission, aiming is frozen: moving the target out of the ray
	# genuinely misses instead of snapping damage to the previous selection.
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(2)
	assert(active.request(turtle,FIRE,fox))
	await frames(roundi(hz*.16))
	place(fox,Vector2(635,515))
	await frames(roundi(hz*.7))
	assert(fox.thermal_state.is_empty() and contacts.size()==n and not active.busy())
	# Same physical module moves to a different form; a body in the ray takes
	# the impact in place of the intended target.
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"FIRE_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"FIRE_TOKEN",false))
	place(fox,Vector2(610,450))
	place(turtle,Vector2(775,450))
	place(actor,Vector2(690,450))
	await frames(4)
	assert(active.request(fox,FIRE,turtle))
	await frames(roundi(hz*.4))
	assert(actor.thermal_state.get("mode")=="burn" and turtle.thermal_state.is_empty())
	assert(contacts.has([FIRE,fox.entity_id,actor.entity_id]))
	await frames(roundi(hz*.5))
	actor.thermal_state={}
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"FIRE_TOKEN",true))
	# Electricity uses existing charge and bounded chain; source is excluded.
	place(turtle,Vector2(760,450))
	place(fox,Vector2(638,450))
	place(actor,Vector2(570,475))
	await frames(4)
	fox.thermal_state={"mode":"wet","remaining":6.0}
	var fox_hp:int=fox.get_parameter("health")
	var turtle_hp:int=turtle.get_parameter("health")
	assert(active.request(turtle,BOLT,fox))
	await frames(roundi(hz*.33))
	assert(contacts.has([BOLT,turtle.entity_id,fox.entity_id]))
	assert(fox.get_parameter("health")<fox_hp and not fox.electric_charge.is_empty() and not actor.electric_charge.is_empty())
	assert(turtle.get_parameter("health")==turtle_hp and turtle.electric_charge.is_empty())
	await frames(roundi(hz*.45))
	assert(not active.busy())
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"BOLT_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"BOLT_TOKEN",false))
	fox.thermal_state={}
	fox.electric_charge={}
	actor.electric_charge={}
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"DEFENSE_TOKEN":{"ability_id":"PARALYSIS","enabled":true,"protected":false}}}))
	place(fox,Vector2(635,450))
	place(turtle,Vector2(755,450))
	place(actor,Vector2(510,530))
	await frames(4)
	assert(active.request(fox,BOLT,turtle))
	await frames(roundi(hz*.35))
	assert(contacts.has([BOLT,fox.entity_id,turtle.entity_id]) and fox.paralysis_remaining>0.0)
	await frames(roundi(hz*.4))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"BOLT_TOKEN",true))
	# Real hidden self-stamp for both properties and actual G input.
	for pair in [[FIRE,"FIRE_TOKEN"],[BOLT,"BOLT_TOKEN"]]:
		place(actor,Vector2(550,444))
		place(fox,Vector2(685,444))
		place(turtle,Vector2(860,470))
		fox.thermal_state={}
		fox.electric_charge={}
		await frames(4)
		assert(w.hud.activate_tool("stamp") and stamp.load_template(pair[1]))
		var self_at:Vector2=w._hack_pick_rect(actor).get_center()
		w._aim_pointer=self_at
		assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
		assert(actor.uses_module(pair[0]) and active.active_id(actor)==pair[0])
		assert(w.hud.activate_tool("wand"))
		press_g(w._hack_pick_rect(fox).get_center())
		assert(active.busy())
		await frames(roundi(hz*.39))
		assert(contacts.has([pair[0],actor.entity_id,fox.entity_id]))
		await frames(roundi(hz*.5))
		assert(not active.busy())
		place(actor,Vector2(550,444))
		place(fox,Vector2(685,444))
		await frames(3)
		press_g(w._hack_pick_rect(fox).get_center())
		assert(active.busy())
		var old_count:int=contacts.size()
		stamp.tick(95.0)
		await frames(4)
		assert(not active.busy() and contacts.size()==old_count and not actor.has_meta(&"module_aim"))
		assert(stamp.unload_template() and bank.amount(actor.entity_id,pair[0])==1)
		assert(not actor.uses_module(pair[0]))
	assert(w.save_meadow_profile())
	print("MEADOWS ELEMENTAL MODULES OK fire and electricity, real swept contact, wet, chain, walls, actual G and exact tokens ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
