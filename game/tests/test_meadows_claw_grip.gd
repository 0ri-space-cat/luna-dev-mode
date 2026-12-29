extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Grip=preload("res://scripts/meadows/meadow_claw_grip.gd")
const Ability="CLAW_GRIP"
const Token="CLAW_QA_TOKEN"
var host:Node
var w:Node
var luna:Node
var fox:Node
var turtle:Node
var grip:RefCounted
var bank:RefCounted
var directed:Node
var fox_id:String
var turtle_id:String
var hz:=60
var catches:Array=[]
var hits:Array=[]
var shakes:Array=[]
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
	grip=w.module_runtime.grip
	bank=w.utility_artifacts.module_bank
	directed=w.module_runtime.directed
func hook():
	grip.caught.connect(func(a,b):catches.append([a,b]))
	grip.struck.connect(func(a,b,h):hits.append([a,b,h]))
	grip.shaken.connect(func(a,b,success):shakes.append([a,b,success]))
	grip.released.connect(func(a,b,reason):releases.append([a,b,reason]))
func pair(source:Node,target:Node)->bool:
	return grip.active(source) and grip.incoming(target)==source and not source.is_attached() and not target.is_attached() and not source.has_passenger() and not target.has_passenger()
func near(source:Node,target:Node)->bool:
	return source.position.distance_to(target.position)<=source.foot_radius()+target.foot_radius()+3.1
func close_pair(source:Node,target:Node,origin:Vector2):
	place(source,origin)
	place(target,origin+Vector2(source.foot_radius()+target.foot_radius()+10.,0))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://claw_qa_%d_%d.json"%[hz,OS.get_process_id()]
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
	refresh()
	hook()
	var ids:Array=w.entities.list_ids()
	for body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	assert(Runtime.supports(Ability) and directed.supports(Ability))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{Token:{"ability_id":Ability,"enabled":true,"protected":false}}}))
	assert(bank.move_instance(luna.entity_id,turtle_id,Token,true) and bank.move_instance(luna.entity_id,fox_id,Token,false))
	place(luna,Vector2(470,440))
	place(fox,Vector2(590,450))
	place(turtle,Vector2(855,470))
	assert(not directed.request(fox,Ability,turtle) and not grip.active(fox))
	close_pair(fox,turtle,Vector2(590,450))
	var wall:Dictionary={"bounds":Rect2((fox.position.x+turtle.position.x)*.5,420.,3.,60.),"height":250.,"layer":1}
	w._walls.append(wall)
	assert(not directed.request(fox,Ability,turtle))
	w._walls.erase(wall)
	fox.set_relation_cards({"LUNA":"NEUTRAL","turtle":"FRIEND"})
	assert(not directed.request(fox,Ability,turtle))
	fox.set_relation_cards({"LUNA":"NEUTRAL","turtle":"NEUTRAL"})
	var hp:int=turtle.get_parameter("health")
	assert(directed.request(fox,Ability,turtle))
	assert(pair(fox,turtle) and not directed.request(fox,Ability,turtle))
	await frames(.65)
	assert(pair(fox,turtle) and near(fox,turtle) and turtle.get_parameter("health")<hp and hits.size()==1,str([fox.position,turtle.position,hits,releases]))
	var prey_start:Vector2=turtle.position
	var source_start:Vector2=fox.position
	assert(turtle.apply_impulse(Vector2(100,0)*turtle._total_mass()))
	await frames(.35)
	assert(turtle.position.x>prey_start.x+12. and fox.position.x>source_start.x+12. and near(fox,turtle) and pair(fox,turtle),str([fox.position,turtle.position,releases]))
	# Both bodies keep independent movement and provenance. Stop freezes
	# the real joint and damage accumulator, not their ordinary parameters.
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=grip.snapshot()
	hp=turtle.get_parameter("health")
	await frames(.35)
	assert(grip.snapshot()==stop and hp==turtle.get_parameter("health"))
	assert(w.world_clock.set_pace_scale(1.))
	# Validate before mutation and reload an active joint in a fresh host.
	var saved:Dictionary=Profile.make(w)
	var bad:=saved.duplicate(true)
	bad.claw_grip[fox_id].link.target=fox_id
	assert(not Profile.restore(w,bad) and w.actor==luna and pair(fox,turtle))
	bad=saved.duplicate(true)
	bad.claw_grip[fox_id].rng=0
	assert(not Profile.restore(w,bad) and pair(fox,turtle))
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	refresh()
	hook()
	assert(pair(fox,turtle) and is_equal_approx(float(grip.states[fox_id].link.age),float(saved.claw_grip[fox_id].link.age)) and is_equal_approx(float(grip.states[fox_id].link.hit_wait),float(saved.claw_grip[fox_id].link.hit_wait)) and grip.states[fox_id].rng==saved.claw_grip[fox_id].rng and turtle.get_parameter("health")==hp,str([grip.snapshot(),saved.claw_grip,turtle.get_parameter("health"),hp]))
	await frames(.6)
	assert(pair(fox,turtle) and turtle.get_parameter("health")<hp)
	# A physical teleport of either endpoint releases rather than moving
	# the other body, even within the same location.
	var attacker_start:Vector2=fox.position
	place(turtle,Vector2(780,450))
	assert(not grip.active(fox) and fox.position==attacker_start and releases.back()[2]=="TRAVEL")
	close_pair(fox,turtle,Vector2(590,450))
	assert(not directed.request(fox,Ability,turtle))
	assert(bank.move_instance(luna.entity_id,fox_id,Token,true) and bank.move_instance(luna.entity_id,fox_id,Token,false))
	assert(not directed.request(fox,Ability,turtle))
	await frames(Grip.RECOVERY+.1)
	assert(directed.request(fox,Ability,turtle))
	await frames(.3)
	# Native frozen state cancels contact without shifting the frozen body.
	turtle.magic_stasis_remaining=1.2
	var frozen:Vector2=turtle.position
	hp=turtle.get_parameter("health")
	await frames(.2)
	assert(not grip.active(fox) and turtle.position==frozen and turtle.get_parameter("health")==hp)
	await frames(Grip.RECOVERY+.25)
	# Real floor portal, native physical crossing, not a local coordinate
	# rewrite: the victim traverses alone and the grip is released at commit.
	place(luna,Vector2(670,470))
	place(fox,Vector2(620,520))
	place(turtle,Vector2(850,470))
	await settle()
	assert(w.hud.activate_tool("portal-gun"))
	var portals=w.utility_artifacts.portals
	var mouth:=Vector2(531,470)
	var exit:=Vector2(790,450)
	assert(portals.place_at_screen(w.get_viewport().get_canvas_transform()*mouth,0))
	assert(portals.place_at_screen(w.get_viewport().get_canvas_transform()*exit,1))
	close_pair(fox,turtle,Vector2(458,470))
	portals.reset_traveler_trace()
	await frames(.1)
	assert(directed.request(fox,Ability,turtle))
	assert(turtle.apply_impulse(Vector2(170,0)*turtle._total_mass()))
	await frames(.5)
	assert(not grip.active(fox) and turtle.position.distance_to(exit)<100. and fox.position.x<600. and releases.back()[2]=="PORTAL",str([fox.position,turtle.position,releases]))
	portals.clear_pair()
	await frames(Grip.RECOVERY+.2)
	# A true ridden target is unavailable, rather than losing its passenger.
	assert(turtle.set_parameter("rideable",true))
	place(turtle,Vector2(530,440))
	place(luna,turtle.position-Vector2(27,0))
	place(fox,turtle.position+Vector2(turtle.foot_radius()+fox.foot_radius()+9.,0))
	w.moon.direction=&"east"
	tap(KEY_R)
	await frames(.15)
	assert(luna.is_riding() and luna._carrier==turtle,str([luna.position,turtle.position,w.hud.active_tool()]))
	assert(not directed.request(fox,Ability,turtle) and luna.is_riding())
	tap(KEY_R)
	await frames(.2)
	assert(not luna.is_attached())
	# An in-flight extraction stops contact without substituting a body.
	place(luna,Vector2(470,440))
	close_pair(fox,turtle,Vector2(590,450))
	assert(directed.request(fox,Ability,turtle))
	await frames(.1)
	assert(bank.move_instance(luna.entity_id,fox_id,Token,true))
	await frames(.1)
	assert(not grip.active(fox))
	# One real token transferred to a different shape. The player can
	# shake by aiming at the actual attacker and pressing ordinary E.
	assert(bank.move_instance(luna.entity_id,turtle_id,Token,false))
	place(fox,Vector2(850,470))
	close_pair(turtle,luna,Vector2(500,440))
	assert(directed.request(turtle,Ability,luna))
	var seeded:Dictionary=Profile.make(w)
	seeded.claw_grip[turtle_id].rng=8903
	assert(w.restore_meadow_profile(seeded))
	refresh()
	assert(pair(turtle,luna))
	await settle()
	await frames(.8)
	pointer(w._hack_pick_rect(turtle).get_center())
	tap(KEY_E)
	assert(shakes.size()==1 and shakes.back()==[luna.entity_id,turtle_id,false] and pair(turtle,luna),str([shakes,releases]))
	# Repeated E before the physical interval cannot draw new chances.
	var roll:int=grip.states[turtle_id].rng
	tap(KEY_E)
	assert(grip.states[turtle_id].rng==roll and shakes.size()==1)
	await frames(.85)
	pointer(w._hack_pick_rect(turtle).get_center())
	tap(KEY_E)
	assert(shakes.size()==2 and shakes.back()==[luna.entity_id,turtle_id,true] and not grip.active(turtle))
	# An autonomous living target really attempts its own struggle on the
	# same interval. Both failure and success use the stored random cursor.
	await frames(Grip.RECOVERY+.1)
	place(luna,Vector2(470,440))
	close_pair(turtle,fox,Vector2(620,450))
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",true))
	assert(directed.request(turtle,Ability,fox))
	var npc_seed:Dictionary=Profile.make(w)
	npc_seed.claw_grip[turtle_id].rng=8903
	assert(w.restore_meadow_profile(npc_seed))
	refresh()
	await frames(.9)
	assert(pair(turtle,fox) and shakes.size()==3 and shakes.back()==[fox_id,turtle_id,false],str(shakes))
	await frames(.85)
	assert(not grip.active(turtle) and shakes.size()==4 and shakes.back()==[fox_id,turtle_id,true],str(shakes))
	assert(fox.set_parameter("ai_enabled",false))
	# Autonomous aggression is a real chase relation, not proximity alone.
	await frames(Grip.RECOVERY+.15)
	place(luna,Vector2(470,440))
	close_pair(turtle,fox,Vector2(620,450))
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"HOSTILE"})
	assert(turtle.set_parameter("behavior_mode","WANDER") and turtle.set_parameter("ai_enabled",true))
	await frames(.5)
	assert(pair(turtle,fox),str([turtle.brain.last_resolved_mode,turtle.brain.last_target_id,turtle.position,fox.position]))
	# Use the common life law; a lethal physical hit does not leave a
	# living body at zero HP or produce a split/copy.
	assert(fox.record.set_parameter("health",1))
	await frames(.6)
	assert(not fox.get_parameter("alive") and not grip.active(turtle) and w.entities.list_ids()==ids)
	assert(fox.is_in_early_revival_window() and fox.set_parameter("alive",true))
	assert(turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("behavior_mode","IDLE"))
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"NEUTRAL"})
	await frames(Grip.RECOVERY+.2)
	# The same physical damage respects the previously approved lethal
	# recovery property. No free new life or extra Entity is created.
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"CLAW_QA_REBIRTH":{"ability_id":"FROM_ASHES","enabled":true,"protected":false}}}))
	assert(fox.record.set_parameter("health",1))
	close_pair(turtle,fox,Vector2(620,450))
	assert(directed.request(turtle,Ability,fox))
	await frames(.6)
	assert(fox.get_parameter("alive") and fox.get_parameter("health")>1 and w.entities.list_ids()==ids)
	place(fox,Vector2(850,470))
	fox.heal_body(1000)
	await frames(Grip.RECOVERY+.2)
	# In another real region, save an active contact, let the genuine
	# full-hour simulation run, then restore exactly that contact.
	close_pair(turtle,fox,Vector2(2450,660))
	assert(directed.request(turtle,Ability,fox))
	w.world_history.reset()
	await frames(1.15)
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty() and not mark.state.claw_grip[turtle_id].link.is_empty(),str(mark.keys()))
	var old:Dictionary=mark.state.claw_grip[turtle_id]
	var old_health:int=fox.get_parameter("health")
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	pointer(w.hud.tool_center())
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and not grip.active(turtle) and fox.get_parameter("health")<old_health)
	assert(w.world_clock.set_pace_scale(1.))
	var selected:Dictionary=w.world_history.selection()
	assert(not selected.is_empty() and selected.stamp==mark.stamp and selected.state.claw_grip[turtle_id]==old)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	refresh()
	assert(pair(turtle,fox) and turtle.location_id=="ET_DUPLICATION_LAKE_TEST" and fox.location_id==turtle.location_id and grip.states[turtle_id].rng==old.rng and absf(float(grip.states[turtle_id].link.age)-float(old.link.age))<.06 and absf(float(grip.states[turtle_id].link.hit_wait)-float(old.link.hit_wait))<.06 and w.entities.list_ids()==ids,str([grip.snapshot(),old]))
	var legacy:Dictionary=Profile.make(w)
	legacy.erase("claw_grip")
	assert(w.restore_meadow_profile(legacy) and grip.states.is_empty())
	refresh()
	assert(not fox.has_meta(&"claw_grip_attacker") and not turtle.has_meta(&"claw_grip_attacker"))
	# Actual self stamp and ordinary pointed E: no new input or permanent
	# player ability, no second extra generated entity.
	assert(bank.move_instance(luna.entity_id,turtle_id,Token,true))
	place(fox,Vector2(850,470))
	place(luna,Vector2(505,410))
	place(turtle,Vector2(720,440))
	await settle()
	var stamp=w.utility_artifacts.reality_stamp
	assert(w.hud.activate_tool("stamp") and stamp.load_template(Token))
	pointer(w._hack_pick_rect(luna).get_center())
	assert(stamp._can_self_hold(w._aim_pointer),str([w._aim_pointer,w._interaction_context(w._aim_pointer),w.hud.hit(w._aim_pointer),w._can_use_scene_controls(),w.hud.active_tool(),stamp.current(),luna.temporary_ability]))
	key(KEY_E,true)
	assert(stamp._self_hold>=0.,str([w._interaction_context(w._aim_pointer),w._aim_pointer,luna.position]))
	await frames(stamp.SELF_HOLD+.25)
	key(KEY_E,false)
	assert(luna.uses_module(Ability))
	close_pair(luna,turtle,Vector2(500,440))
	await settle()
	pointer(w._hack_pick_rect(turtle).get_center())
	tap(KEY_E)
	assert(pair(luna,turtle))
	hp=turtle.get_parameter("health")
	await frames(.65)
	assert(turtle.get_parameter("health")<hp and pair(luna,turtle) and w.entities.list_ids()==ids)
	# Save the actual timed self stamp while holding; expiry in a restored
	# profile must stop the same contact without giving a permanent module.
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,path))
	host=current_scene
	refresh()
	assert(luna.uses_module(Ability) and pair(luna,turtle))
	var expiring:Dictionary=Profile.make(w)
	expiring.marks[luna.entity_id].remaining=.15
	assert(w.restore_meadow_profile(expiring))
	refresh()
	await frames(.35)
	assert(not luna.uses_module(Ability) and not grip.active(luna) and luna.temporary_ability.is_empty() and w.entities.list_ids()==ids)
	print("PASS CLAW_GRIP: real physical follow, gradual HP, true E random shake, two carriers, autonomous chase, death, save, STOP, actual FORWARD/REWIND and self stamp ",hz," ",root.size)
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit()
