extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const ABILITY:="GUST"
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
	b._sync_projection()
func press_g(at:Vector2):
	var vp:Viewport=w.get_viewport()
	var move:=InputEventMouseMotion.new()
	move.position=at
	vp.push_input(move,true)
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_G
	key.pressed=true
	vp.push_input(key,true)
	key.pressed=false
	vp.push_input(key,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_GUST_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://gust_%d.json"%OS.get_process_id()
		host.display_path="user://gust_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_turtle_enabled=true
		w.profile_path="user://gust_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	var actor=w.actor
	var fox=w._fox
	var turtle=w._turtle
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
	var item=w.create_meadow_consumable("GUST_TEST_ITEM","DONUT",Vector2(750,450),0.0)
	assert(is_instance_valid(item))
	await frames(4)
	assert(Runtime.supports(ABILITY) and not active.request(fox,ABILITY,item))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"GUST_TOKEN":{"ability_id":ABILITY,"enabled":true,"protected":false}}}))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"GUST_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"GUST_TOKEN",false))
	assert(fox.uses_module(ABILITY) and not turtle.uses_module(ABILITY))
	# Natural wind is a cone, not telekinesis nor a wand action. The same token
	# propels real items and creatures; sideways and foreign bodies are spared.
	place(fox,Vector2(610,450))
	place(turtle,Vector2(742,450))
	place(item,Vector2(688,474))
	place(actor,Vector2(580,550))
	var behind=w.create_meadow_consumable("GUST_BLOCKED","DONUT",Vector2(850,420),0.0)
	var off=w.create_meadow_consumable("GUST_OFF_AXIS","DONUT",Vector2(920,530),0.0)
	var foreign=w.create_meadow_consumable("GUST_FOREIGN","DONUT",Vector2(900,400),0.0)
	assert(is_instance_valid(behind) and is_instance_valid(off) and is_instance_valid(foreign))
	place(behind,Vector2(798,450))
	place(off,Vector2(630,555))
	place(foreign,Vector2(688,405))
	await frames(4)
	# A target beyond a solid wall cannot even start a directed request.
	var wall:Dictionary={"bounds":Rect2(775,390,12,120),"height":130.0,"layer":1}
	w._walls.append(wall)
	assert(not active.request(fox,ABILITY,behind))
	var orig_scope:String=foreign.location_id
	foreign.location_id="ET_OTHER"
	assert(not active.request(fox,ABILITY,foreign))
	foreign.location_id=orig_scope
	var old:Vector2=item.position
	var t0:Vector2=turtle.position
	var b0:Vector2=behind.position
	var o0:Vector2=off.position
	var f0:Vector2=foreign.position
	var mana:float=w.mana
	var releases:int=w.fire.releases
	assert(active.request(fox,ABILITY,turtle) and not active.request(fox,ABILITY,turtle))
	await frames(2)
	assert(contacts.is_empty() and item.position.distance_to(old)<1.0)
	assert(w.world_clock.set_pace_scale(0.0))
	var age:float=active.actions[fox.entity_id].age
	await frames(roundi(hz*.3))
	assert(absf(active.actions[fox.entity_id].age-age)<.04 and contacts.is_empty())
	assert(w.world_clock.set_pace_scale(1.0))
	# Stowed bodies are not struck by wind even if physically near.
	foreign.set_stowed(true)
	await frames(roundi(hz*.24))
	assert(contacts.has([ABILITY,fox.entity_id,item.entity_id]) and contacts.has([ABILITY,fox.entity_id,turtle.entity_id]))
	assert(not contacts.has([ABILITY,fox.entity_id,behind.entity_id]) and not contacts.has([ABILITY,fox.entity_id,off.entity_id]) and not contacts.has([ABILITY,fox.entity_id,foreign.entity_id]))
	await frames(roundi(hz*.55))
	print("GUST push item/creature ",item.position.x-old.x," / ",turtle.position.x-t0.x)
	assert(item.position.x-old.x>15.0 and turtle.position.x-t0.x>5.0)
	assert(behind.position.distance_to(b0)<2.0 and off.position.distance_to(o0)<2.0 and foreign.position.distance_to(f0)<2.0)
	assert(w.fire.releases==releases and w.mana>=mana and not active.busy())
	w._walls.erase(wall)
	foreign.set_stowed(false)
	# Transfer, same effect from a differently shaped body and attacker attribution.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"GUST_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"GUST_TOKEN",false))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"GUST_DEFENSE":{"ability_id":"PARALYSIS","enabled":true,"protected":false}}}))
	place(turtle,Vector2(760,450))
	place(fox,Vector2(635,450))
	place(item,Vector2(520,510))
	await frames(4)
	var start:float=fox.position.x
	assert(active.request(turtle,ABILITY,fox))
	await frames(roundi(hz*.3))
	assert(contacts.has([ABILITY,turtle.entity_id,fox.entity_id]) and turtle.paralysis_remaining>0.0 and fox.position.x<start)
	await frames(roundi(hz*.4))
	assert(not active.busy() and not turtle.has_meta(&"module_aim"))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"GUST_TOKEN",true))
	# Self stamp through real player controls. Expiry before launch cancels.
	place(actor,Vector2(550,444))
	place(fox,Vector2(685,444))
	place(turtle,Vector2(860,470))
	await frames(4)
	press_g(w._hack_pick_rect(fox).get_center())
	assert(not active.busy())
	assert(w.hud.activate_tool("stamp") and stamp.load_template("GUST_TOKEN"))
	var self_at:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=self_at
	assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(actor.uses_module(ABILITY) and active.active_id(actor)==ABILITY)
	assert(w.hud.activate_tool("wand"))
	press_g(w._hack_pick_rect(fox).get_center())
	assert(active.busy())
	var old_count:int=contacts.size()
	await frames(roundi(hz*.24))
	assert(contacts.has([ABILITY,actor.entity_id,fox.entity_id]) and contacts.size()>old_count)
	await frames(roundi(hz*.6))
	assert(not active.busy())
	# Defense can stop the first self action; clear it before expiry test.
	actor.paralysis_remaining=0.0
	place(fox,Vector2(685,444))
	place(actor,Vector2(550,444))
	await frames(4)
	press_g(w._hack_pick_rect(fox).get_center())
	assert(active.busy())
	old_count=contacts.size()
	stamp.tick(95.0)
	await frames(4)
	assert(not active.busy() and contacts.size()==old_count and not actor.has_meta(&"module_aim"))
	assert(stamp.unload_template() and bank.amount(actor.entity_id,ABILITY)==1)
	assert(not actor.uses_module(ABILITY) and w.save_meadow_profile())
	print("MEADOWS UNIVERSAL GUST OK fox/turtle/Luna cone, wall, time, defense, no wand mana, real G, token ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
