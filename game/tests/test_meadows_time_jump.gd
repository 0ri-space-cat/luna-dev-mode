extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Spatial=preload("res://scripts/meadows/meadow_wand_spatial.gd")
const TimeJump=preload("res://scripts/meadows/meadow_time_jump.gd")
const ABILITY:="TIME_JUMP"
const TOKEN:="JUMP_TEST_TOKEN"
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,w._entity_location(p)),str([body.entity_id,p]))
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	root.push_input(e,true)
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func stable_view():
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
func displacement(body:Node,axis:Vector2):
	var start:Vector2=body.position
	assert(body.apply_impulse(axis*body._total_mass(),0.))
	await frames(.36)
	body._impulse_velocity=Vector2.ZERO
	assert(body.position.distance_to(start)>15.,str([body.position,start]))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://time_jump_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.4)
	w=host.world
	var luna:Node=w.actor
	var fox:Node=w._fox
	var turtle:Node
	place(luna,Vector2(670,470))
	place(fox,Vector2(540,575))
	await stable_view()
	assert(w.hud.activate_tool("catalog"))
	var summon=w.utility_artifacts.summons
	assert(summon.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(760,470)))
	var rain=summon.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.15)
	turtle=w.entities.get_entity(summon.live_id)
	assert(is_instance_valid(turtle))
	var turtle_id:String=turtle.entity_id
	var fox_id:String=fox.entity_id
	var bank=w.utility_artifacts.module_bank
	var active=w.module_runtime.directed
	var jump=w.module_runtime.time_jump
	var stamp=w.utility_artifacts.reality_stamp
	var events:Array=[]
	jump.jumped.connect(func(id,a,b):events.append([id,a,b]))
	for body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	assert(Runtime.supports(ABILITY) and active.supports(ABILITY))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{TOKEN:{"ability_id":ABILITY,"enabled":true,"protected":false}}}))
	assert(bank.move_instance(luna.entity_id,turtle_id,TOKEN,true) and bank.move_instance(luna.entity_id,fox_id,TOKEN,false))
	place(luna,Vector2(470,440))
	place(fox,Vector2(620,450))
	place(turtle,Vector2(855,470))
	w.world_history.reset()
	assert(not active.request(fox,ABILITY) and jump.remaining(fox)==0.)
	await frames(3.3)
	# Even an address round trip between consecutive history samples
	# cannot be mistaken for continuous movement within one screen.
	assert(Travel.move_to_address(w,fox,"ET_DUPLICATION_LAKE_TEST"))
	place(fox,Vector2(660,450))
	assert(not active.request(fox,ABILITY) and jump.remaining(fox)==0.,"same-tick address trip must invalidate a historical return")
	place(fox,Vector2(620,450))
	await frames(3.4)
	# The real stowing transition likewise changes identity continuity.
	# Here the QA fixture does it within a tick to expose the sampling gap.
	fox.set_stowed(true)
	fox.set_stowed(false)
	place(fox,Vector2(660,450))
	assert(not active.request(fox,ABILITY) and jump.remaining(fox)==0.)
	place(fox,Vector2(620,450))
	await frames(3.4)
	# A real visit to another registered region breaks the local witness;
	# returning to the same address cannot invent continuous history.
	assert(Travel.move_to_address(w,fox,"ET_DUPLICATION_LAKE_TEST"))
	await frames(1.15)
	place(fox,Vector2(660,450))
	assert(not active.request(fox,ABILITY) and jump.remaining(fox)==0.)
	place(fox,Vector2(620,450))
	await frames(3.4)
	await displacement(fox,Vector2(175,0))
	var past:=Spatial.echo_landing(w,fox,TimeJump.LOOKBACK)
	assert(past.is_finite())
	var start:Vector2=fox.position
	# Occupied prior support, intervening wall, and wrong target all fail.
	place(turtle,Vector2(past.x,past.y))
	assert(not active.request(fox,ABILITY) and fox.position==start and jump.remaining(fox)==0.)
	place(turtle,Vector2(855,470))
	var wall:Dictionary={"bounds":Rect2((start.x+past.x)*.5,420.,5.,70.),"height":250.,"layer":1}
	w._walls.append(wall)
	assert(not active.request(fox,ABILITY) and fox.position==start)
	w._walls.erase(wall)
	assert(not active.request(fox,ABILITY,turtle))
	assert(fox.set_parameter("mass",2.5) and fox.record.set_parameter("health",71))
	var life:Dictionary=fox.life_snapshot()
	var before_time:float=w.world_history.now
	var ids:Array=w.entities.list_ids()
	var mana:float=w.mana
	assert(active.request(fox,ABILITY))
	assert(fox.position.is_equal_approx(Vector2(past.x,past.y)) and fox.life_snapshot()==life and is_equal_approx(float(fox.get_parameter("mass")),2.5))
	assert(w.world_history.now==before_time and w.mana==mana and w.entities.list_ids()==ids and jump.remaining(fox)==TimeJump.RECOVERY)
	assert(events.size()==1 and events[0][0]==fox_id and not active.request(fox,ABILITY))
	# Removing and reinstalling a token never resets a body-local recovery.
	assert(bank.move_instance(luna.entity_id,fox_id,TOKEN,true) and bank.move_instance(luna.entity_id,fox_id,TOKEN,false))
	assert(jump.remaining(fox)==TimeJump.RECOVERY and not active.request(fox,ABILITY))
	assert(bank.move_instance(luna.entity_id,fox_id,TOKEN,true) and bank.move_instance(luna.entity_id,turtle_id,TOKEN,false))
	# A different-shaped legitimate bearer uses the same law, not fox code.
	await frames(3.3)
	await displacement(turtle,Vector2(-175,0))
	past=Spatial.echo_landing(w,turtle,TimeJump.LOOKBACK)
	assert(past.is_finite() and active.request(turtle,ABILITY))
	assert(turtle.position.is_equal_approx(Vector2(past.x,past.y)) and jump.remaining(turtle)==TimeJump.RECOVERY and events.size()==2)
	assert(bank.move_instance(luna.entity_id,turtle_id,TOKEN,true))
	# Real self stamp using E hold, then actual context E, without a targeted
	# cursor or any wand mana. The character is its own historical target.
	place(luna,Vector2(505,410))
	await stable_view()
	assert(w.hud.activate_tool("stamp") and stamp.load_template(TOKEN))
	motion(w._hack_pick_rect(luna).get_center())
	key(KEY_E,true)
	await frames(stamp.SELF_HOLD+.25)
	key(KEY_E,false)
	assert(luna.uses_module(ABILITY) and active.active_id(luna)==ABILITY)
	await frames(3.3)
	w.set_test_input(Vector2(1,0))
	await frames(.36)
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
	past=Spatial.echo_landing(w,luna,TimeJump.LOOKBACK)
	assert(past.is_finite(),str([luna.position,w.world_history.now]))
	mana=w.mana
	motion(w.hud.tool_center())
	tap(KEY_E)
	assert(luna.position.is_equal_approx(Vector2(past.x,past.y)) and jump.remaining(luna)==TimeJump.RECOVERY and w.mana==mana)
	assert(w.entities.list_ids()==ids and events.size()==3)
	# Malformed state is rejected before live replacement; old profile field
	# is optional. Actual disk load starts a genuinely fresh body history.
	var saved:Dictionary=Profile.make(w)
	var bad:=saved.duplicate(true)
	bad.time_jump[luna.entity_id]=99.
	assert(not Profile.restore(w,bad) and w.actor==luna and jump.remaining(luna)==TimeJump.RECOVERY)
	bad=saved.duplicate(true)
	bad.time_jump["UNKNOWN_BODY"]=1.
	assert(not Profile.restore(w,bad) and w.actor==luna)
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	luna=w.actor
	jump=w.module_runtime.time_jump
	assert(luna.uses_module(ABILITY) and jump.remaining(luna)>4.9 and w.world_history.count()==0)
	assert(not w.module_runtime.directed.request(luna,ABILITY))
	# STOP is a real clock, not a way to refill a frozen target's recovery.
	w.world_clock.affects_luna=true
	assert(w.world_clock.set_pace_scale(0.))
	var stop:float=jump.remaining(luna)
	await frames(.4)
	assert(is_equal_approx(jump.remaining(luna),stop))
	assert(w.world_clock.set_pace_scale(1.))
	await frames(1.35)
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty() and mark.state.time_jump.has(luna.entity_id))
	var old_remaining:float=mark.state.time_jump[luna.entity_id]
	assert(old_remaining>0.)
	# Real full-hour absence, not manually advancing the ledger. The
	# effect's recovery elapsed in the same simulated world as everything.
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	motion(w.hud.tool_center())
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and jump.remaining(luna)==0.)
	assert(w.world_clock.set_pace_scale(1.))
	var selected:Dictionary=w.world_history.selection()
	assert(not selected.is_empty() and selected.stamp==mark.stamp and is_equal_approx(float(selected.state.time_jump[luna.entity_id]),old_remaining))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	luna=w.actor
	assert(w.module_runtime.time_jump.remaining(luna)>0. and w.entities.list_ids()==ids)
	assert(absf(w.module_runtime.time_jump.remaining(luna)-old_remaining)<.15)
	var legacy:Dictionary=Profile.make(w)
	legacy.erase("time_jump")
	assert(w.restore_meadow_profile(legacy) and w.module_runtime.time_jump.remaining(w.actor)==0.)
	assert(w.actor.uses_module(ABILITY) and w.entities.list_ids()==ids)
	print("PASS F6 TIME_JUMP: two real body shapes, transferable token, self E, blocked history, personal timer, save, full FORWARD and genuine REWIND ",hz," ",root.size)
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit()
