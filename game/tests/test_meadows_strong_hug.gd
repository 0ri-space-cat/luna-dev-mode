extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Hug=preload("res://scripts/meadows/meadow_strong_hug.gd")
const Grip=preload("res://scripts/meadows/meadow_claw_grip.gd")
const ABILITY="STRONG_HUG"
const TOKEN="HUG_QA_TOKEN"
var host:Node
var w:Node
var luna:Node
var fox:Node
var turtle:Node
var other:Node
var hug:RefCounted
var bank:RefCounted
var directed:Node
var fox_id:String
var turtle_id:String
var other_id:String
var hz:=60
var catches:Array=[]
var struggles:Array=[]
var surrenders:Array=[]
var releases:Array=[]
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,w._entity_location(p)),str([body.entity_id,p]))
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func pointer(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	root.push_input(e,true)
func settle():
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
func refresh():
	w=host.world
	luna=w.actor
	fox=w.entities.get_entity(fox_id)
	turtle=w.entities.get_entity(turtle_id)
	other=w.entities.get_entity(other_id)
	hug=w.module_runtime.hug
	bank=w.utility_artifacts.module_bank
	directed=w.module_runtime.directed
func hook():
	hug.caught.connect(func(a,b):catches.append([a,b]))
	hug.struggled.connect(func(b):struggles.append(b))
	hug.surrendered.connect(func(b):surrenders.append(b))
	hug.released.connect(func(a,b,r):releases.append([a,b,r]))
func pair(source:Node,target:Node)->bool:
	return hug.active(source) and hug.incoming(target)==source and source.has_meta(&"strong_hug_held") and target.has_meta(&"strong_hug_held") and not source.is_attached() and not target.is_attached() and not source.has_passenger() and not target.has_passenger()
func close_pair(source:Node,target:Node,origin:Vector2):
	place(source,origin)
	place(target,origin+Vector2(source.foot_radius()+target.foot_radius()+8.,0))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://hug_qa_%d_%d.json"%[hz,OS.get_process_id()]
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.4)
	w=host.world
	luna=w.actor
	fox=w._fox
	fox_id=fox.entity_id
	place(luna,Vector2(670,470))
	place(fox,Vector2(540,575))
	await settle()
	assert(w.hud.activate_tool("catalog"))
	var summon=w.utility_artifacts.summons
	assert(summon.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(760,470)))
	var rain=summon.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.15)
	turtle=w.entities.get_entity(summon.live_id)
	turtle_id=turtle.entity_id
	var before:Array=w.entities.list_ids()
	assert(summon.spawn_plain("fox",1,{})==1)
	await frames(.1)
	for id:String in w.entities.list_ids():
		if id not in before:other_id=id
	assert(not other_id.is_empty())
	refresh()
	hook()
	var ids:Array=w.entities.list_ids()
	for body in [fox,turtle,other]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	assert(Runtime.supports(ABILITY) and directed.supports(ABILITY))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{TOKEN:{"ability_id":ABILITY,"enabled":true,"protected":false},"HUG_QA_WIND":{"ability_id":"GUST","enabled":true,"protected":false}}}))
	assert(bank.move_instance(luna.entity_id,turtle_id,TOKEN,true) and bank.move_instance(luna.entity_id,fox_id,TOKEN,false))
	place(luna,Vector2(850,470))
	place(other,Vector2(430,440))
	close_pair(fox,turtle,Vector2(590,450))
	fox.set_relation_cards({"LUNA":"NEUTRAL","turtle":"NEUTRAL"})
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"NEUTRAL"})
	assert(not directed.request(fox,ABILITY,turtle),"neutral proximity is not a fight")
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"HOSTILE"})
	assert(turtle.set_parameter("ai_enabled",true))
	var foe_cards:Dictionary=turtle.relation_cards()
	var wall:Dictionary={"bounds":Rect2((fox.position.x+turtle.position.x)*.5,420.,3.,60.),"height":250.,"layer":1}
	w._walls.append(wall)
	assert(not directed.request(fox,ABILITY,turtle))
	w._walls.erase(wall)
	other.set_relation_cards({"LUNA":"NEUTRAL","fox":"HOSTILE","turtle":"NEUTRAL"})
	assert(other.set_parameter("behavior_mode","WANDER") and other.set_parameter("ai_enabled",true))
	await frames(.15)
	assert(other.is_pursuing(fox_id),str([other.brain.last_resolved_mode,other.brain.last_target_id]))
	var hp:int=turtle.get_parameter("health")
	var source_hp:int=fox.get_parameter("health")
	assert(directed.request(fox,ABILITY,turtle))
	assert(pair(fox,turtle) and not directed.request(fox,ABILITY,turtle) and not directed.request(turtle,"GUST",other))
	await frames(.65)
	assert(pair(fox,turtle) and not struggles.is_empty() and surrenders.is_empty(),str([struggles,surrenders,releases]))
	# A second physical hold cannot latch onto either participant.
	assert(other.record.set_component("ABILITY_SET",{"instances":{"HUG_QA_CLAW":{"ability_id":"CLAW_GRIP","enabled":true,"protected":false}}}))
	assert(not directed.request(other,"CLAW_GRIP",fox) and not w.module_runtime.grip.active(other))
	turtle.jump()
	assert(turtle.motion.grounded and turtle.motion.vertical_speed==0.)
	# Real external force still moves a neutralized body and the close pair.
	var start:Vector2=turtle.position
	assert(turtle.apply_impulse(Vector2(50,0)*turtle._total_mass()))
	await frames(.4)
	assert(pair(fox,turtle) and turtle.position.distance_to(start)>2. and turtle.paralysis_remaining==0. and fox.paralysis_remaining==0.,str([fox.position,turtle.position,releases]))
	await frames(2.)
	assert(pair(fox,turtle) and surrenders==[turtle_id] and turtle.get_parameter("health")==hp and fox.get_parameter("health")==source_hp and turtle.relation_cards()==foe_cards and other.is_pursuing(fox_id),str([hug.snapshot(),releases]))
	# It is not a six-second grapple or fixed-duration paralysis. Actual
	# external threat in this local conflict keeps the surrendered pair.
	await frames(5.5)
	assert(pair(fox,turtle) and other.is_pursuing(fox_id) and turtle.get_parameter("health")==hp)
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=hug.snapshot()
	await frames(.45)
	assert(hug.snapshot()==stop and pair(fox,turtle))
	assert(w.world_clock.set_pace_scale(1.))
	# Validate and save the surrendered pair plus live third party.
	var saved:Dictionary=Profile.make(w)
	var bad:=saved.duplicate(true)
	bad.strong_hug.states[fox_id].link.target=fox_id
	assert(not Profile.restore(w,bad) and w.actor==luna and pair(fox,turtle))
	bad=saved.duplicate(true)
	bad.strong_hug.states[fox_id].link.pressure=999.
	assert(not Profile.restore(w,bad) and pair(fox,turtle))
	# Even a well-formed damaging joint cannot overlap the embrace in a
	# fabricated profile. Check the cross-family validation explicitly.
	var by_id:Dictionary={}
	for entry:Dictionary in saved.world.entities:by_id[entry.id]=entry
	var axis:Vector2=fox.position.direction_to(other.position)
	bad=saved.duplicate(true)
	bad.claw_grip[other_id]={"rng":1,"cooldown":0.,"link":{"target":fox_id,"scope":fox.location_id,"axis":[axis.x,axis.y],"age":0.,"hit_wait":.5,"shake_wait":.8,"struck":false}}
	assert(Grip.valid_state(bad.claw_grip,by_id,bad.marks))
	assert(not Hug.valid_state(bad.strong_hug,by_id,bad.marks,bad.claw_grip))
	assert(not Profile.restore(w,bad) and pair(fox,turtle))
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	refresh()
	hook()
	assert(pair(fox,turtle) and turtle.get_parameter("health")==hp and turtle.relation_cards()==foe_cards and is_equal_approx(float(hug.states[fox_id].link.pressure),float(saved.strong_hug.states[fox_id].link.pressure)))
	await frames(.7)
	assert(pair(fox,turtle) and other.is_pursuing(fox_id) and not w.module_runtime.grip.active(other))
	assert(bank.move_instance(luna.entity_id,other_id,"HUG_QA_CLAW",true))
	# Other regions do not participate in this encounter. Actual departure
	# ends the local pressure, not a fictional combat stopwatch.
	assert(Travel.move_to_address(w,other,"ET_DUPLICATION_LAKE_TEST"))
	await frames(Hug.PRESSURE_GRACE+.3)
	assert(not hug.active(fox) and fox.sleep_remaining>2.5 and hug.calm(turtle) and turtle.relation_cards()==foe_cards and turtle.get_parameter("health")==hp,str([hug.snapshot(),fox.sleep_remaining,releases]))
	assert(turtle.paralysis_remaining==0. and not turtle.is_pursuing(fox_id) and not turtle.has_meta(&"strong_hug_held"))
	assert(not directed.request(turtle,"GUST",fox))
	await frames(Hug.REST+.2)
	assert(not hug.calm(turtle) and fox.sleep_remaining<=0.)
	# In-place historical restore must detach both old pair families before
	# either one binds the same real body again.
	var neutral_snapshot:Dictionary=Profile.make(w)
	assert(bank.move_instance(luna.entity_id,fox_id,TOKEN,true))
	assert(bank.move_instance(luna.entity_id,fox_id,"HUG_QA_CLAW",false))
	close_pair(fox,turtle,Vector2(590,450))
	assert(directed.request(fox,"CLAW_GRIP",turtle))
	await frames(.25)
	assert(w.module_runtime.grip.active(fox))
	var claw_snapshot:Dictionary=Profile.make(w)
	assert(Profile.restore(w,saved))
	refresh()
	assert(pair(fox,turtle) and not w.module_runtime.grip.active(fox) and fox.has_meta(&"module_aim"))
	assert(Profile.restore(w,claw_snapshot))
	refresh()
	assert(w.module_runtime.grip.active(fox) and not hug.active(fox) and fox.has_meta(&"claw_grip_attacker") and fox.has_meta(&"module_aim") and not fox.has_meta(&"strong_hug_held"))
	assert(fox.voluntary_motion_block_provider.is_valid())
	assert(Profile.restore(w,neutral_snapshot))
	refresh()
	assert(not hug.active(fox) and not w.module_runtime.grip.active(fox) and not fox.has_meta(&"module_aim"))
	# Same unique transferable module on the other actual species. One
	# opponent with no third-party conflict is released after surrender.
	assert(bank.move_instance(luna.entity_id,fox_id,TOKEN,true) and bank.move_instance(luna.entity_id,turtle_id,TOKEN,false))
	# A loyal companion uses the same contact to intercept a genuine
	# pursuit of Luna, without converting its FOLLOW behavior into CHASE.
	place(luna,Vector2(610,450))
	place(turtle,Vector2(545,450))
	place(other,Vector2(570,450))
	place(fox,Vector2(850,470))
	fox.set_parameter("ai_enabled",false)
	turtle.set_relation_cards({"LUNA":"LOYAL","fox":"NEUTRAL"})
	assert(turtle.set_parameter("behavior_mode","WANDER") and turtle.set_parameter("ai_enabled",true))
	other.set_relation_cards({"LUNA":"HOSTILE","fox":"NEUTRAL","turtle":"NEUTRAL"})
	assert(other.set_parameter("behavior_mode","WANDER") and other.set_parameter("ai_enabled",true))
	await frames(.65)
	assert(pair(turtle,other) and turtle.relation_to(luna)=="LOYAL",str([turtle.position,other.position,other.brain.last_target_id,catches,releases]))
	await frames(Hug.STRUGGLE+Hug.SETTLE+.3)
	assert(not hug.active(turtle) and turtle.sleep_remaining>1.8 and hug.calm(other))
	assert(other.set_parameter("ai_enabled",false))
	assert(Travel.move_to_address(w,other,"ET_DUPLICATION_LAKE_TEST"))
	await frames(Hug.REST+.2)
	assert(turtle.sleep_remaining<=0.)
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"NEUTRAL"})
	assert(turtle.set_parameter("ai_enabled",false) and fox.set_parameter("ai_enabled",true))
	fox.set_relation_cards({"turtle":"HOSTILE","LUNA":"NEUTRAL"})
	assert(fox.set_parameter("behavior_mode","IDLE"))
	close_pair(turtle,fox,Vector2(620,450))
	assert(directed.request(turtle,ABILITY,fox))
	await frames(Hug.STRUGGLE+Hug.SETTLE+.35)
	assert(not hug.active(turtle) and turtle.sleep_remaining>2.5 and hug.calm(fox) and fox.get_parameter("health")==source_hp,str([hug.snapshot(),releases]))
	await frames(Hug.REST+.2)
	assert(not hug.calm(fox) and turtle.sleep_remaining<=0.)
	assert(fox.set_parameter("ai_enabled",false))
	# A physically held player cannot jump or attack, but external travel
	# of the carrier separates the actual bodies, not a passenger transfer.
	turtle.set_relation_cards({"LUNA":"HOSTILE","fox":"NEUTRAL"})
	close_pair(turtle,luna,Vector2(500,440))
	await settle()
	assert(w.hud.activate_tool("wand") and w._casting_allowed())
	assert(directed.request(turtle,ABILITY,luna))
	await frames(.25)
	assert(pair(turtle,luna) and luna.accepts_player_input() and not w._casting_allowed())
	var mana:float=w.mana
	pointer(w._hack_pick_rect(turtle).get_center())
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(is_equal_approx(w.mana,mana) and not is_instance_valid(w.fire.shot) and w.fire.clock<0.)
	w.set_test_input(Vector2.RIGHT)
	await frames(.15)
	assert(pair(turtle,luna) and luna.direction.is_zero_approx())
	w.set_test_input(Vector2.ZERO)
	tap(KEY_SPACE)
	await frames(.1)
	assert(luna.motion.grounded and pair(turtle,luna))
	var at:Vector2=luna.position
	place(other,Vector2(2650,660))
	assert(Travel.move_to_address(w,turtle,"ET_DUPLICATION_LAKE_TEST"))
	assert(not hug.active(turtle) and luna.position==at and luna.location_id==w.LevelID and turtle.sleep_remaining<=0.)
	await frames(Hug.RECOVERY+.1)
	# The real local floor portal may separate an embrace through outside
	# force. There is no copied passenger or exhaustion from interruption.
	place(luna,Vector2(670,470))
	place(turtle,Vector2(620,520))
	place(fox,Vector2(850,470))
	await settle()
	assert(w.hud.activate_tool("portal-gun"))
	var portals=w.utility_artifacts.portals
	var mouth:=Vector2(531,470)
	var exit:=Vector2(790,450)
	assert(portals.place_at_screen(w.get_viewport().get_canvas_transform()*mouth,0))
	assert(portals.place_at_screen(w.get_viewport().get_canvas_transform()*exit,1))
	fox.set_relation_cards({"turtle":"HOSTILE","LUNA":"NEUTRAL"})
	close_pair(turtle,fox,Vector2(458,470))
	portals.reset_traveler_trace()
	await frames(.1)
	assert(directed.request(turtle,ABILITY,fox))
	assert(fox.apply_impulse(Vector2(170,0)*fox._total_mass()))
	await frames(.5)
	assert(not hug.active(turtle) and fox.position.distance_to(exit)<100. and turtle.position.x<600. and turtle.sleep_remaining<=0. and releases.back()[2]=="PORTAL",str([fox.position,turtle.position,releases]))
	portals.clear_pair()
	# Real temporary self stamp and ordinary E. Voluntary release is E on
	# the actual opponent; it is not a second ability key.
	assert(bank.move_instance(luna.entity_id,turtle_id,TOKEN,true))
	place(luna,Vector2(505,410))
	place(fox,Vector2(850,470))
	place(turtle,Vector2(720,440))
	fox.set_relation_cards({"LUNA":"HOSTILE"})
	await settle()
	var stamp=w.utility_artifacts.reality_stamp
	assert(w.hud.activate_tool("stamp") and stamp.load_template(TOKEN))
	pointer(w._hack_pick_rect(luna).get_center())
	key(KEY_E,true)
	await frames(stamp.SELF_HOLD+.25)
	key(KEY_E,false)
	assert(luna.uses_module(ABILITY) and directed.active_id(luna)==ABILITY)
	close_pair(luna,fox,Vector2(500,440))
	await settle()
	pointer(w._hack_pick_rect(fox).get_center())
	tap(KEY_E)
	assert(pair(luna,fox))
	await frames(.4)
	pointer(w._hack_pick_rect(fox).get_center())
	tap(KEY_E)
	assert(not hug.active(luna) and luna.sleep_remaining>3.,str(releases))
	await frames(Hug.REST+.2)
	# A real self-stamped active embrace can save and load. A timed mark
	# expires through the same ordinary profile/clock law, not a second
	# permanent token or an artificial rest from interruption.
	close_pair(luna,fox,Vector2(500,440))
	await settle()
	pointer(w._hack_pick_rect(fox).get_center())
	tap(KEY_E)
	assert(pair(luna,fox))
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,path))
	host=current_scene
	refresh()
	assert(pair(luna,fox) and luna.uses_module(ABILITY))
	var expiring:Dictionary=Profile.make(w)
	expiring.marks[luna.entity_id].remaining=.15
	assert(w.restore_meadow_profile(expiring))
	refresh()
	await frames(.4)
	assert(not luna.uses_module(ABILITY) and not hug.active(luna) and luna.sleep_remaining<=0.)
	# Reload the same finite template from the slot to the shared bank,
	# then transfer it again for a real offscreen historical conflict.
	stamp=w.utility_artifacts.reality_stamp
	assert(stamp.unload_template())
	assert(bank.move_instance(luna.entity_id,fox_id,TOKEN,false))
	place(luna,Vector2(470,440))
	close_pair(fox,turtle,Vector2(2450,660))
	place(other,Vector2(2360,660))
	fox.set_relation_cards({"LUNA":"NEUTRAL","turtle":"NEUTRAL"})
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"HOSTILE"})
	other.set_relation_cards({"LUNA":"NEUTRAL","fox":"HOSTILE","turtle":"NEUTRAL"})
	assert(other.set_parameter("ai_enabled",true) and other.set_parameter("behavior_mode","WANDER"))
	await frames(.25)
	assert(other.is_pursuing(fox_id),str([other.brain.last_resolved_mode,other.brain.last_target_id]))
	assert(directed.request(fox,ABILITY,turtle))
	w.world_history.reset()
	await frames(1.15)
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty() and not mark.state.strong_hug.states[fox_id].link.is_empty())
	var old:Dictionary=mark.state.strong_hug.states[fox_id]
	assert(other.set_parameter("ai_enabled",false) and other.set_parameter("behavior_mode","IDLE"))
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	pointer(w.hud.tool_center())
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and not hug.active(fox) and fox.sleep_remaining<=0. and not hug.calm(turtle))
	assert(w.world_clock.set_pace_scale(1.))
	var selected:Dictionary=w.world_history.selection()
	assert(not selected.is_empty() and selected.stamp==mark.stamp and selected.state.strong_hug.states[fox_id]==old)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	refresh()
	assert(pair(fox,turtle) and fox.location_id=="ET_DUPLICATION_LAKE_TEST" and absf(float(hug.states[fox_id].link.struggle)-float(old.link.struggle))<.06 and w.entities.list_ids()==ids)
	var legacy:Dictionary=Profile.make(w)
	legacy.erase("strong_hug")
	assert(w.restore_meadow_profile(legacy) and hug.states.is_empty())
	refresh()
	assert(not fox.has_meta(&"strong_hug_held") and not turtle.has_meta(&"strong_hug_held"))
	print("PASS STRONG_HUG: actual contact, struggle/surrender, live local encounter, no HP/paralysis, sleep, real E stamp, both species, save, STOP, actual FORWARD/REWIND ",hz," ",root.size)
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit()
