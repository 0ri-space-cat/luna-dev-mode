extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Copy=preload("res://scripts/meadows/meadow_self_duplicate.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Properties=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const TOKEN:="DUPLICATE_QA_TOKEN"
var hz:=60
var host:Node
var w:Node
var fox:Node
var turtle:Node
var a:Node
var system:RefCounted
var bank:RefCounted
var fox_id:String
var turtle_id:String
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,w._entity_location(p)),str([body.entity_id,p]))
func click(point:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.position=point
		e.button_index=MOUSE_BUTTON_RIGHT
		root.push_input(e,true)
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
func refresh():
	w=host.world
	a=w.actor
	fox=w.entities.get_entity(fox_id)
	turtle=w.entities.get_entity(turtle_id)
	system=w.module_runtime.self_duplicate
	bank=w.utility_artifacts.module_bank
func check_copy(source:Node,index:int)->Node:
	var clone:Node=w.entities.get_entity(Copy.copy_id(source.entity_id,index))
	assert(is_instance_valid(clone) and clone!=source and clone.record.category==source.record.category)
	assert(clone.get_parameter("size")==source.get_parameter("size") and clone.get_parameter("mass")==source.get_parameter("mass"))
	assert(clone.companion_owner.is_empty() and clone.get_parameter("control_source")=="NONE" and clone.get_parameter("ai_enabled"))
	assert(clone.record.get_component("ABILITY_SET").get("instances",{}).is_empty() and not clone.uses_module("DUPLICATE") and not Runtime.compatible(clone,"DUPLICATE",true))
	assert(w._visual_for_target(clone.entity_id).coat_palette==w._visual_for_target(source.entity_id).coat_palette)
	assert(clone.position.distance_to(source.position)>clone.foot_radius()+source.foot_radius()-1.)
	return clone
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://self_duplicate_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.4)
	w=host.world
	w.cam.position_smoothing_enabled=false
	fox_id=w._fox.entity_id
	place(w.actor,Vector2(670,470))
	place(w._fox,Vector2(540,575))
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
	assert(w.hud.activate_tool("catalog"))
	var summon=w.utility_artifacts.summons
	assert(summon.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(760,470)))
	var rain=summon.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.2)
	turtle_id=summon.live_id
	refresh()
	for body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	place(a,Vector2(780,450))
	place(fox,Vector2(590,450))
	place(turtle,Vector2(710,450))
	assert(Properties.icon("DUPLICATE")!=null and Runtime.supports("DUPLICATE"))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{TOKEN:{"ability_id":"DUPLICATE","enabled":true,"protected":false}}}))
	assert(fox.set_parameter("size",1.3) and fox.set_parameter("mass",1.4))
	var count:int=w.entities.count_live()
	fox.set_relation_cards({"LUNA":"NEUTRAL","turtle":"NEUTRAL"})
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"HOSTILE"})
	await frames(.5)
	assert(system.groups.is_empty())
	assert(fox.set_parameter("ai_enabled",true))
	assert(turtle.set_parameter("behavior_mode","WANDER") and turtle.set_parameter("ai_enabled",true))
	await frames(.4)
	assert(turtle.is_pursuing(fox_id) and system.groups.has(fox_id) and system.groups[fox_id].count==1,str([turtle.brain.last_resolved_mode,system.snapshot()]))
	assert(w.entities.count_live()==count+1)
	var clone:=check_copy(fox,1)
	var cloned_id:String=clone.entity_id
	# No new daughter on every physics tick. STOP halts the interval.
	await frames(.5)
	assert(w.entities.count_live()==count+1)
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=system.snapshot()
	await frames(.6)
	assert(system.snapshot()==stop)
	assert(w.world_clock.set_pace_scale(1.))
	assert(turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("behavior_mode","IDLE"))
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE"))
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(Profile.restore(w,data))
	refresh()
	clone=w.entities.get_entity(cloned_id)
	assert(is_instance_valid(clone) and system.snapshot()==data.self_duplicate)
	var bad:Dictionary=data.duplicate(true)
	bad.self_duplicate[fox_id].count=0
	assert(not Profile.restore(w,bad))
	bad=data.duplicate(true)
	bad.self_duplicate.clear()
	assert(not Profile.restore(w,bad))
	assert(bank.move_instance(a.entity_id,fox_id,TOKEN,true) and not bank.move_instance(a.entity_id,cloned_id,TOKEN,false))
	assert(bank.move_instance(a.entity_id,turtle_id,TOKEN,false))
	assert(not fox.uses_module("DUPLICATE") and turtle.uses_module("DUPLICATE"))
	# Actual right-mouse contact, not a crafted danger flag.
	place(a,Vector2(590,493))
	place(turtle,Vector2(632,493))
	place(fox,Vector2(830,450))
	await frames(.15)
	assert(w.hud.activate_tool("wand"))
	click(w._hack_pick_rect(turtle).get_center())
	await frames(.4)
	assert(w.comic_nudge.last_target==turtle_id and system.groups.has(turtle_id) and system.groups[turtle_id].count==1,str([w.comic_nudge.last_target,system.snapshot()]))
	var second:=check_copy(turtle,1)
	assert(w.entities.count_live()==count+2 and second.record.category=="turtle")
	# Save in a different actual region.
	assert(Travel.move_to_address(w,clone,"ET_DUPLICATION_LAKE_TEST"))
	await frames(.2)
	var mark:Dictionary=Profile.make(w)
	assert(Profile.restore(w,mark))
	refresh()
	assert(w.entities.get_entity(cloned_id).location_id=="ET_DUPLICATION_LAKE_TEST" and system.groups[fox_id].count==1 and system.groups[turtle_id].count==1)
	# History uses the same validated snapshot, and a real simulated hour
	# consumes the interval without creating copies out of thin air.
	w.world_history.reset()
	await frames(1.2)
	var historical:Dictionary=w.world_history.selection(.05)
	assert(not historical.is_empty() and historical.state.self_duplicate[turtle_id].rest>0.)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	var e:=InputEventMouseMotion.new()
	e.position=w.hud.tool_center()
	root.push_input(e,true)
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and system.groups[turtle_id].rest==0. and w.entities.count_live()==count+2,str(system.snapshot()))
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	refresh()
	assert(system.groups[turtle_id].rest>0. and w.entities.count_live()==count+2 and w.entities.get_entity(cloned_id).location_id=="ET_DUPLICATION_LAKE_TEST")
	# Prove the finite lifetime ceiling with actual repeated hits and native
	# time, without removing a child from play or changing its cooldown.
	assert(turtle.set_parameter("behavior_mode","IDLE") and turtle.set_parameter("ai_enabled",false))
	assert(w.world_clock.set_pace_scale(4.))
	for index in range(2,6):
		await frames(3.35)
		assert(system.groups[turtle_id].rest==0.,str(system.snapshot()))
		# Untouched children are real persistent bodies. The test only
		# moves them away so the mouse can hit the original, not a child.
		for i in range(1,mini(index,5)):
			var child:Node=w.entities.get_entity(Copy.copy_id(turtle_id,i))
			if is_instance_valid(child):
				assert(child.set_parameter("ai_enabled",false))
				place(child,[Vector2(855,430),Vector2(855,465),Vector2(855,500),Vector2(775,430)][i-1])
		place(a,Vector2(590,493))
		place(turtle,Vector2(632,493))
		await frames(.15)
		assert(w.hud.activate_tool("wand"))
		click(w._hack_pick_rect(turtle).get_center())
		await frames(.40)
		assert(w.comic_nudge.last_target==turtle_id and system.groups[turtle_id].count==mini(index,4),str([index,system.snapshot()]))
	assert(w.entities.get_entity(Copy.copy_id(turtle_id,5))==null and w.entities.count_live()==count+5)
	# A physically captured daughter stays a real independent identity.
	var pet:Node=w.entities.get_entity(Copy.copy_id(turtle_id,1))
	place(pet,Vector2(760,470))
	assert(Travel.move_near(w,a,pet))
	w._update_camera()
	w.cam.force_update_scroll()
	await process_frame
	assert(w.hud.activate_tool("tamagotchi"))
	var aim:Vector2=w._hack_pick_rect(pet).get_center()
	assert(w.utility_artifacts.capsule.aim(aim)==pet and w.utility_artifacts.capsule.use(aim))
	await frames(1.8)
	assert(pet.stowed and system.groups[turtle_id].count==4)
	var pet_id:String=pet.entity_id
	var pocket:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(Profile.restore(w,pocket))
	refresh()
	assert(w.utility_artifacts.capsule.body.entity_id==pet_id and w.entities.count_live()==count+5)
	# A temporary lease works on an original, not on even a deliberately
	# selected daughter. It does not duplicate the real bank token.
	assert(bank.move_instance(a.entity_id,turtle_id,TOKEN,true))
	var stamp=w.utility_artifacts.reality_stamp
	assert(stamp.load_template(TOKEN) and w.hud.activate_tool("stamp"))
	place(a,Vector2(590,493))
	place(fox,Vector2(632,493))
	place(turtle,Vector2(790,450))
	await frames(.15)
	assert(stamp.apply(fox) and fox.temporary_ability=="DUPLICATE")
	assert(not stamp.apply(w.entities.get_entity(Copy.copy_id(turtle_id,2))))
	assert(w.hud.activate_tool("wand"))
	click(w._hack_pick_rect(fox).get_center())
	await frames(.4)
	assert(system.groups[fox_id].count==2 and w.entities.count_live()==count+6,str(system.snapshot()))
	check_copy(fox,2)
	print("PASS DUPLICATE defensive chase, physical hit, 2 species, finite identities, bank, STOP, save, FORWARD and REWIND, lifetime ceiling ",hz," ",root.size)
	quit()
