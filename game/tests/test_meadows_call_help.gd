extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Help=preload("res://scripts/meadows/meadow_call_help.gd")
const ABILITY="CALL_FOR_HELP"
const TOKEN="HELP_QA_TOKEN"
var host:Node
var w:Node
var luna:Node
var fox:Node
var turtle:Node
var other:Node
var help:RefCounted
var bank:RefCounted
var fox_id:String
var turtle_id:String
var other_id:String
var hz:=60
var starts:Array=[]
var waves:Array=[]
var ends:Array=[]
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,w._entity_location(p)),str([body.entity_id,p]))
func pointer(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	root.push_input(e,true)
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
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
	help=w.module_runtime.call_help
	bank=w.utility_artifacts.module_bank
func hook():
	help.started.connect(func(a,b):starts.append([a,b]))
	help.assembled.connect(func(a,b):waves.append([a,b]))
	help.finished.connect(func(a,b):ends.append([a,b]))
func ids(kind:String,scope:String)->Array:
	var group:Dictionary=help.groups.get(scope+"|"+kind,{})
	return group.get("members",[]).map(func(m):return m.id)
func group(kind:String,scope:String)->Dictionary:
	return help.groups.get(scope+"|"+kind,{})
func wave(kind:String,scope:String)->Dictionary:
	return group(kind,scope).get("round",{})
func palette_ids(kin:Array)->Array:
	var colors:Array=[]
	for id:String in kin:
		var body:Node=w.entities.get_entity(id)
		assert(body!=null and body.get_parameter("alive") and body.companion_owner.is_empty() and not body.uses_module(ABILITY) and body.record.get_component("ABILITY_SET").get("instances",{}).is_empty())
		var art:Node=w._visual_for_target(id)
		assert(art!=null)
		colors.append(art.coat_palette)
	return colors
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://help_qa_%d_%d.json"%[hz,OS.get_process_id()]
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
	var initial_count:int=w.entities.count_live()
	for body in [fox,turtle,other]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	assert(Runtime.supports(ABILITY) and not Runtime.compatible(luna,ABILITY,true))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{TOKEN:{"ability_id":ABILITY,"enabled":true,"protected":false},"HELP_QA_WIND":{"ability_id":"GUST","enabled":true,"protected":false}}}))
	assert(bank.move_instance(luna.entity_id,turtle_id,TOKEN,true) and bank.move_instance(luna.entity_id,fox_id,TOKEN,false))
	place(luna,Vector2(850,470))
	place(fox,Vector2(590,450))
	place(turtle,Vector2(740,450))
	place(other,Vector2(430,440))
	fox.set_relation_cards({"LUNA":"NEUTRAL","turtle":"NEUTRAL"})
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"NEUTRAL"})
	assert(fox.set_parameter("ai_enabled",true))
	var scope:String=fox.location_id
	await frames(.35)
	assert(help.groups.is_empty() and starts.is_empty(),"neutral proximity is not danger")
	# Raw hostility on a motionless/disarmed creature is also not a chase.
	turtle.set_relation_cards({"LUNA":"NEUTRAL","fox":"HOSTILE"})
	await frames(.3)
	assert(help.groups.is_empty())
	assert(turtle.set_parameter("behavior_mode","WANDER") and turtle.set_parameter("ai_enabled",true))
	await frames(.25)
	assert(turtle.is_pursuing(fox_id) and wave("fox",scope).get("phase")=="CALL",str([turtle.position,fox.position,turtle.brain.last_resolved_mode,help.snapshot()]))
	assert(fox.has_meta(&"help_call_singing") and w.entities.count_live()==initial_count)
	var singing:Dictionary=Profile.make(w)
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=help.snapshot()
	await frames(.4)
	assert(help.snapshot()==stop and fox.has_meta(&"help_call_singing"))
	assert(w.world_clock.set_pace_scale(1.))
	assert(Profile.restore(w,singing))
	refresh()
	assert(fox.has_meta(&"help_call_singing") and wave("fox",scope).song==singing.call_help.groups[scope+"|fox"].round.song)
	await frames(Help.SONG+.2)
	var kin:Array=ids("fox",scope)
	assert(kin.size()==6 and w.entities.count_live()==initial_count+6 and wave("fox",scope).get("phase")=="GUARD",str(help.snapshot()))
	assert(not fox.has_meta(&"help_call_singing") and waves.size()==1)
	assert(palette_ids(kin).size()==6 and palette_ids(kin).reduce(func(acc,v):return acc+[v] if v not in acc else acc,[]).size()==6)
	var positions:Dictionary={}
	for id:String in kin:
		var body:Node=w.entities.get_entity(id)
		assert(body.record.category=="fox" and body.location_id==scope and body.relation_to(turtle)=="NEUTRAL")
		positions[id]=body.position
		assert(help.directive_for(body).get("mode")=="GUARD")
	var contact_gap:=INF
	for i in 2*hz:
		await physics_frame
		for id:String in kin:
			var helper:Node=w.entities.get_entity(id)
			contact_gap=minf(contact_gap,helper.position.distance_to(turtle.position)-helper.foot_radius()-turtle.foot_radius())
	await process_frame
	var moved:=0
	for id:String in kin:
		var body:Node=w.entities.get_entity(id)
		if positions[id].distance_to(body.position)>5.:moved+=1
	assert(moved>=4 and wave("fox",scope).phase=="GUARD" and w.entities.count_live()==initial_count+6,str([moved,help.snapshot(),turtle.position]))
	var gap:=INF
	for id:String in kin:
		var helper:Node=w.entities.get_entity(id)
		gap=minf(gap,helper.position.distance_to(turtle.position)-helper.foot_radius()-turtle.foot_radius())
	print("HELP actual protective crowd minimum gap ",contact_gap," final gap ",gap," ward gap ",fox.position.distance_to(turtle.position))
	assert(contact_gap<=3.,"guard must really reach the attacker, not idle nearby")
	# Full live save/restore before touching individual cohort members.
	var saved:Dictionary=Profile.make(w)
	var bad:=saved.duplicate(true)
	bad.call_help.groups[scope+"|fox"].members[1].id=kin[0]
	assert(not Profile.restore(w,bad) and ids("fox",scope)==kin)
	bad=saved.duplicate(true)
	bad.call_help.groups[scope+"|fox"].round.threat=fox_id
	assert(not Profile.restore(w,bad) and ids("fox",scope)==kin)
	bad=saved.duplicate(true)
	bad.call_help.groups.erase(scope+"|fox")
	assert(not Profile.restore(w,bad) and ids("fox",scope)==kin)
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	refresh()
	hook()
	assert(ids("fox",scope)==kin and wave("fox",scope).phase=="GUARD" and palette_ids(kin).size()==6)
	# A chosen helper becomes an actual ordinary captured creature; the
	# group must neither empty its capsule nor duplicate its identity.
	var pet:Node=w.entities.get_entity(kin[0])
	# Use actual clear support rather than assuming a crowded guard point
	# is an empty spot. The selected ID remains one of the active kin.
	var room_found:=false
	for point:Vector2 in [Vector2(840,450),Vector2(820,520),Vector2(440,420),Vector2(460,520),Vector2(1000,470)]:
		if Travel._place(w,pet,point,0.,scope) and Travel.move_near(w,luna,pet):
			room_found=true
			break
	assert(room_found)
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await process_frame
	assert(w.hud.activate_tool("tamagotchi"))
	var aim:Vector2=w._hack_pick_rect(pet).get_center()
	assert(w.utility_artifacts.capsule.aim(aim)==pet and w.utility_artifacts.capsule.use(aim))
	await frames(1.8)
	assert(pet.stowed and w.utility_artifacts.capsule.body==pet and kin[0] not in wave("fox",scope).participants)
	assert(w.entities.count_live()==initial_count+6)
	# An actual address change ends the local encounter. Helpers run back
	# under native normal drive, the captured one remains in its capsule.
	assert(Travel.move_to_address(w,turtle,"ET_DUPLICATION_LAKE_TEST"))
	await frames(Help.GRACE+.3)
	assert(wave("fox",scope).phase in ["RETREAT","IDLE"] and pet.stowed)
	await frames(11.)
	assert(wave("fox",scope).phase=="IDLE",str([help.snapshot(),help.directives]))
	assert(ids("fox",scope)==kin and w.entities.count_live()==initial_count+6 and pet.stowed)
	await frames(Help.REST+.2)
	# Same region, same species, second call: reuse the same five real
	# free relatives; no second army and no new identity.
	assert(turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("behavior_mode","IDLE"))
	place(fox,Vector2(590,450))
	place(turtle,Vector2(670,450))
	# Confirmed directed attack with no CHASE: the actual released wind
	# must land on the source, not a crafted danger flag.
	var hits:Array=[]
	w.module_runtime.directed.landed.connect(func(ability,a,b):hits.append([ability,a,b]))
	assert(w.module_runtime.directed.request(turtle,"GUST",fox))
	await frames(.55)
	assert(["GUST",turtle_id,fox_id] in hits and not turtle.is_pursuing(fox_id) and wave("fox",scope).phase in ["CALL","GUARD"],str([hits,help.snapshot(),fox.position,turtle.position]))
	await frames(Help.SONG+.2)
	assert(wave("fox",scope).phase=="GUARD" and wave("fox",scope).participants.size()==5 and ids("fox",scope)==kin and w.entities.count_live()==initial_count+6,str(help.snapshot()))
	assert(pet.stowed and w.utility_artifacts.capsule.body==pet)
	# The same finite card now belongs to a turtle. The old cohort no
	# longer guards its revoked bearer and no module was copied.
	assert(bank.move_instance(luna.entity_id,fox_id,TOKEN,true) and bank.move_instance(luna.entity_id,turtle_id,TOKEN,false))
	assert(turtle.set_parameter("behavior_mode","IDLE") and turtle.set_parameter("ai_enabled",true))
	turtle.set_relation_cards({"LUNA":"LOYAL","fox":"NEUTRAL"})
	place(luna,Vector2(590,450))
	place(turtle,Vector2(540,450))
	place(other,Vector2(755,450))
	assert(other.set_parameter("behavior_mode","WANDER") and other.set_parameter("ai_enabled",true))
	other.set_relation_cards({"LUNA":"HOSTILE","fox":"NEUTRAL","turtle":"NEUTRAL"})
	await frames(Help.SONG+.65)
	var turtles:Array=ids("turtle",scope)
	assert(turtles.size()==6 and wave("turtle",scope).phase=="GUARD" and wave("turtle",scope).ward==luna.entity_id and wave("turtle",scope).source==turtle_id,str([help.snapshot(),other.brain.last_resolved_mode,other.brain.last_target_id]))
	for id:String in turtles:
		assert(w.entities.get_entity(id).record.category=="turtle")
	assert(palette_ids(turtles).reduce(func(acc,v):return acc+[v] if v not in acc else acc,[]).size()==6)
	assert(w.entities.count_live()==initial_count+12 and not fox.uses_module(ABILITY) and turtle.uses_module(ABILITY))
	# Actual history, not a local synthetic reset: the cohort and its
	# finite membership travel through the time button's common snapshot.
	w.world_history.reset()
	await frames(1.2)
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty() and mark.state.call_help.groups[scope+"|turtle"].round.phase=="GUARD")
	var historical:Dictionary=mark.state.call_help
	var all_ids:Array=w.entities.list_ids()
	assert(other.set_parameter("ai_enabled",false) and other.set_parameter("behavior_mode","IDLE"))
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	pointer(w.hud.tool_center())
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and w.entities.list_ids()==all_ids)
	assert(w.world_clock.set_pace_scale(1.))
	var selected:Dictionary=w.world_history.selection()
	assert(selected.stamp==mark.stamp and selected.state.call_help==historical)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	refresh()
	assert(ids("turtle",scope)==turtles and ids("fox",scope)==kin and wave("turtle",scope).phase=="GUARD" and w.entities.list_ids()==all_ids and w.utility_artifacts.capsule.body.entity_id==kin[0])
	print("PASS CALL_FOR_HELP: actual chase and loyal defense, six distinct physical kin each, real capsule, finite reuse, STOP, save, FORWARD and REWIND ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
