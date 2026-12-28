extends "res://tests/test_meadows_elemental_modules.gd"
const WATER:="WATER_STREAM"

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://stream_%d.json"%OS.get_process_id()
	host.display_path="user://stream_display_%d.cfg"%OS.get_process_id()
	root.add_child(host)
	current_scene=host
	await frames(10)
	w=host.world
	var actor=w.actor
	var fox=w._fox
	var turtle=await test_turtle()
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var active=w.module_runtime.directed
	var contacts:Array=[]
	active.landed.connect(func(ability,source,target):contacts.append([ability,source,target]))
	fox.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("behavior_mode","IDLE")
	place(actor,Vector2(550,530))
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(4)
	assert(Runtime.supports(WATER) and not active.request(turtle,WATER,fox))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"STREAM_TOKEN":{"ability_id":WATER,"enabled":true,"protected":false},"BOLT_TOKEN":{"ability_id":BOLT,"enabled":true,"protected":false},"FIRE_TOKEN":{"ability_id":FIRE,"enabled":true,"protected":false}}}))
	var hp:int=fox.get_parameter("health")
	var spells:int=w.fire.releases
	fox.thermal_state={"mode":"burn","remaining":6.0}
	assert(active.request(turtle,WATER,fox))
	await frames(2)
	var age:float=active.actions[turtle.entity_id].age
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.3))
	assert(is_equal_approx(active.actions[turtle.entity_id].age,age) and fox.thermal_state.mode=="burn" and contacts.is_empty())
	assert(w.world_clock.set_pace_scale(1.0))
	await frames(roundi(hz*.48))
	assert(fox.thermal_state.is_empty() and fox.get_parameter("health")==hp and contacts.size()==1)
	assert(fox.position.x<635.0 and w.fire.releases==spells)
	await frames(roundi(hz*.4))
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(3)
	assert(active.request(turtle,WATER,fox))
	await frames(roundi(hz*.8))
	assert(fox.is_alchemically_wet() and fox.get_parameter("health")==hp and not active.busy())
	# Wet condition is the real existing fire/electric law.
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(3)
	assert(active.request(turtle,FIRE,fox))
	await frames(roundi(hz*.8))
	assert(fox.is_alchemically_wet() and fox.get_parameter("health")==hp)
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(3)
	assert(active.request(turtle,BOLT,fox))
	await frames(roundi(hz*.8))
	assert(fox.get_parameter("health")<hp and not fox.electric_charge.is_empty())
	fox.thermal_state={}
	fox.electric_charge={}
	# Fixed endpoint: a wall and a moving target cannot receive magic contact.
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(3)
	var wall:Dictionary={"bounds":Rect2(690,425,15,50),"height":180.0,"layer":1}
	w._walls.append(wall)
	assert(not active.request(turtle,WATER,fox))
	w._walls.erase(wall)
	assert(active.request(turtle,WATER,fox))
	await frames(roundi(hz*.17))
	place(fox,Vector2(635,515))
	await frames(roundi(hz*.7))
	assert(fox.thermal_state.is_empty() and not active.busy())
	# Existing token transfer. The fox now emits the same physical stream.
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"STREAM_TOKEN",true))
	assert(not turtle.uses_module(WATER))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"STREAM_TOKEN",false))
	place(fox,Vector2(610,450))
	place(turtle,Vector2(755,450))
	place(actor,Vector2(680,450))
	await frames(3)
	assert(active.request(fox,WATER,turtle))
	await frames(roundi(hz*.8))
	assert(actor.is_alchemically_wet() and turtle.thermal_state.is_empty())
	assert(contacts.has([WATER,fox.entity_id,actor.entity_id]))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"STREAM_TOKEN",true))
	assert(w.hud.activate_tool("stamp") and stamp.load_template("STREAM_TOKEN"))
	place(actor,Vector2(550,444))
	place(fox,Vector2(685,444))
	place(turtle,Vector2(860,470))
	actor.thermal_state={}
	await frames(4)
	var self_at:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=self_at
	assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(actor.uses_module(WATER) and active.active_id(actor)==WATER)
	assert(w.hud.activate_tool("wand"))
	press_g(w._hack_pick_rect(fox).get_center())
	assert(active.busy())
	await frames(roundi(hz*.8))
	assert(fox.is_alchemically_wet() and contacts.has([WATER,actor.entity_id,fox.entity_id]))
	var data:Dictionary=Profile.make(w)
	assert(w.save_meadow_profile())
	var fresh=Entry.instantiate()
	Profile.copy_world_blueprint(w,fresh)
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	assert(fresh.actor.uses_module(WATER) and fresh._fox.is_alchemically_wet())
	fresh.queue_free()
	await process_frame
	stamp.tick(95.0)
	assert(stamp.unload_template() and not actor.uses_module(WATER) and bank.amount(actor.entity_id,WATER)==1)
	assert(not active.request(actor,WATER,fox))
	for path:String in [host.profile_path,host.profile_path+".bak",host.display_path]:
		if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS F6 water stream: pause, extinguish/wet, fire/electric, obstacle and miss, transfer, real G, reload, return ",root.size," @",hz)
	quit()
