extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const Fixture="res://tests/fixtures/meadow_burrow_catalog.json"
const Meadow="ET_MEADOWS_ART_TEST"
const Lake="ET_DUPLICATION_LAKE_TEST"
const Secret="QA_BURROW_SECRET"
const Token="BURROW_QA_TOKEN"
const Properties=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
var host:Node
var w:Node
var luna:Node
var fox:Node
var turtle:Node
var burrow:RefCounted
var hz:=60
var events:Array=[]
var signals:Array=[]
var starts:Array=[]
var fox_id:String
var turtle_id:String
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key,pressed:bool):
	var e:=InputEventKey.new()
	e.pressed=pressed
	e.keycode=code
	e.physical_keycode=code
	root.push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func pointer(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	root.push_input(e,true)
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,w._entity_location(p)),str([body.entity_id,p]))
func refresh():
	w=host.world
	luna=w.actor
	fox=w.entities.get_entity(fox_id)
	turtle=w.entities.get_entity(turtle_id)
	burrow=w.module_runtime.burrow
func hook():
	burrow.burrow_arrived.connect(func(id,a,b):events.append([id,a,b]))
	burrow.ready_to_burrow.connect(func(id):signals.append(id))
	burrow.burrow_started.connect(func(id):starts.append(id))
func catalog_checks():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var original:Dictionary=space.burrow_routes.duplicate(true)
	assert(original.size()==2)
	for kind in ["duplicate","missing","wrong_near","wrong_far","secret_weight","public_secret","no_return","invalid_delay","invalid_weight","protected"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.burrow_routes[0]
		match kind:
			"duplicate":bad.burrow_routes.append(row.duplicate(true))
			"missing":row.exits[0].entry="MISSING"
			"wrong_near":row.exits[0].address="QA_BURROW_FAR";row.exits[0].entry="entry"
			"wrong_far":row.exits[1].address=Lake;row.exits[1].entry="entry"
			"secret_weight":row.exits[2].weight=20
			"public_secret":row.exits[2].address="QA_BURROW_FAR"
			"no_return":bad.locations[-1].spatial.gates=[]
			"invalid_delay":row.delay=[6,4]
			"invalid_weight":row.exits[0].weight=80.5
			"protected":bad.locations[-1].required_access=1
		assert(router.import_catalog(bad),kind)
		assert(not space.import_catalog(bad,router) and space.burrow_routes==original,kind+" "+space.last_error)
func mount(body:Node):
	assert(not luna.is_attached())
	w.moon.direction=&"east"
	tap(KEY_R)
	assert(luna.is_riding() and luna._carrier==body,str([luna.position,body.position,body.get_parameter("rideable")]))
func dismount():
	tap(KEY_R)
	await frames(.1)
	assert(not luna.is_attached())
func set_seed(body:Node,value:int):
	# A validated historical profile with a known stored random cursor
	# exercises rare and common exits deterministically.
	var saved:Dictionary=Profile.make(w)
	saved.burrow[body.entity_id].rng=value
	assert(w.restore_meadow_profile(saved))
	refresh()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	catalog_checks()
	assert(Properties.icon("BURROW")!=null and Properties.ROWS.keys().find("TIME_JUMP")==17 and Properties.ROWS.keys().find("FROM_ASHES")==18)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://burrow_qa_%d_%d.json"%[hz,OS.get_process_id()]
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
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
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
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false) and body.set_parameter("rideable",true))
	place(luna,Vector2(470,440))
	place(fox,Vector2(500,440))
	fox.set_relation_cards({"LUNA":"LOYAL"})
	assert(Runtime.supports("BURROW") and not w.module_runtime.directed.supports("BURROW"))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{Token:{"ability_id":"BURROW","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(luna.entity_id,turtle_id,Token,true) and bank.move_instance(luna.entity_id,fox_id,Token,false))
	await frames(.5)
	assert(signals==[fox_id] and events.is_empty() and burrow.remaining(fox)==0. and burrow.holds_voluntary_motion(fox))
	await frames(.5)
	assert(signals==[fox_id] and fox.location_id==Meadow)
	set_seed(fox,1)
	# Restoration is in-place; signal connections survive, body links are refreshed.
	assert(burrow.states[fox_id].rng==1)
	place(luna,Vector2(470,440))
	place(fox,Vector2(500,440))
	mount(fox)
	await frames(.12)
	assert(burrow.states[fox_id].windup>0. and starts.size()==1 and burrow.holds_voluntary_motion(fox))
	var chosen:int=burrow.states[fox_id].choice
	var rng:int=burrow.states[fox_id].rng
	var pending:Dictionary=Profile.make(w)
	assert(w.restore_meadow_profile(pending))
	refresh()
	assert(luna._carrier==fox and burrow.states[fox_id].windup>0. and burrow.states[fox_id].rng==rng and burrow.states[fox_id].choice==chosen)
	await dismount()
	assert(burrow.states[fox_id].choice==chosen and burrow.states[fox_id].rng==rng and burrow.remaining(fox)==0.)
	place(luna,fox.position-Vector2(27,0))
	mount(fox)
	await frames(.65)
	assert(events==[[fox_id,Meadow,Lake]],str(events))
	assert(luna.location_id==Lake and fox.location_id==Lake and luna.is_riding() and luna._carrier==fox and w.entities.list_ids()==ids)
	var left:float=burrow.remaining(fox)
	assert(left>3.5 and left<=6.)
	await dismount()
	assert(burrow.remaining(fox)<left and burrow.remaining(fox)>3.)
	place(luna,fox.position-Vector2(27,0))
	mount(fox)
	var after_board:float=burrow.remaining(fox)
	assert(after_board>0. and after_board<=left)
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.5)
	assert(is_equal_approx(burrow.remaining(fox),after_board) and events.size()==1)
	assert(w.world_clock.set_pace_scale(1.))
	# A physical blocker at the chosen return anchor preserves the roll.
	await frames(after_board+.12)
	assert(burrow.states[fox_id].windup>0.,str(burrow.states[fox_id]))
	place(turtle,Vector2(670,470))
	await frames(.7)
	assert(luna.location_id==Lake and fox.location_id==Lake and events.size()==1 and burrow.remaining(fox)==0.)
	var blocked_rng:int=burrow.states[fox_id].rng
	await frames(.4)
	assert(burrow.states[fox_id].rng==blocked_rng and burrow.states[fox_id].retry>=0.)
	place(turtle,Vector2(860,470))
	await frames(.7)
	assert(events.size()==2 and luna.location_id==Meadow and fox.location_id==Meadow and luna.is_riding())
	await dismount()
	# Save the actual cooldown, then move the sole real module to another body.
	var cooldown:float=burrow.remaining(fox)
	assert(cooldown>0.)
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	refresh()
	hook()
	assert(absf(burrow.remaining(fox)-cooldown)<.2 and fox.uses_module("BURROW"))
	bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(luna.entity_id,fox_id,Token,true) and bank.move_instance(luna.entity_id,turtle_id,Token,false))
	turtle.set_relation_cards({"LUNA":"LOYAL"})
	place(luna,Vector2(840,470))
	await frames(.2)
	assert(burrow.remaining(turtle)==0. and turtle.location_id==Meadow and not fox.uses_module("BURROW"))
	# Select the rare authored exit by stored random cursor, not by forcing
	# the travel method or moving an entity in the runtime test.
	set_seed(turtle,38)
	place(luna,turtle.position-Vector2(27,0))
	mount(turtle)
	await frames(.7)
	assert(events.back()==[turtle_id,Meadow,Secret],str(events))
	assert(luna.location_id==Secret and turtle.location_id==Secret and luna._carrier==turtle and w.entities.list_ids()==ids)
	await dismount()
	# Ordinary independent departure: walk the last part to the authored
	# gate using normal player input rather than another burrow roll.
	w.set_test_input(Vector2.RIGHT)
	await frames(1.1)
	w.set_test_input(Vector2.ZERO)
	await frames(.15)
	tap(KEY_E)
	await frames(.2)
	assert(luna.location_id==Meadow and turtle.location_id==Secret, str(luna.position))
	# Genuine wild departure (same token on turtle, now alone).
	place(turtle,Vector2(650,450))
	turtle.set_relation_cards({"LUNA":"NEUTRAL"})
	set_seed(turtle,4)
	await frames(burrow.remaining(turtle)+.65)
	assert(turtle.location_id=="QA_BURROW_FAR" and luna.location_id==Meadow)
	assert(events.back()[0]==turtle_id)
	# Keep the real wild carrier at a routed address as the hour passes.
	place(fox,Vector2(500,440))
	assert(Travel.move_to_address(w,turtle,Lake))
	turtle.set_relation_cards({"LUNA":"NEUTRAL"})
	set_seed(turtle,1)
	var mark_left:float=burrow.remaining(turtle)
	assert(mark_left>0.)
	w.world_history.reset()
	await frames(1.1)
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty() and mark.state.burrow.has(turtle_id))
	var old:Dictionary=mark.state.burrow[turtle_id]
	var bad:Dictionary=Profile.make(w)
	bad.burrow[turtle_id].rng=0
	assert(not Profile.restore(w,bad))
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and burrow.remaining(turtle)==0. and turtle.location_id=="QA_BURROW_FAR",str([turtle.location_id,burrow.remaining(turtle),burrow.states[turtle_id],fox.position,luna.position]))
	assert(w.world_clock.set_pace_scale(1.))
	var selected:Dictionary=w.world_history.selection()
	assert(not selected.is_empty() and selected.stamp==mark.stamp and selected.state.burrow[turtle_id]==old)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	refresh()
	assert(absf(burrow.remaining(turtle)-float(old.remaining))<.2 and w.entities.list_ids()==ids)
	var legacy:Dictionary=Profile.make(w)
	legacy.erase("burrow")
	assert(w.restore_meadow_profile(legacy) and burrow.states.is_empty())
	refresh()
	# The current Tamagotchi is linked to a real capsule, not the old
	# pet constructor. Care of a captured body survives release as that
	# body's fact, without editing its ordinary relation.
	fox.set_relation_cards({"LUNA":"NEUTRAL"})
	place(luna,Vector2(470,440))
	place(fox,Vector2(540,440))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
	var u=w.utility_artifacts
	assert(w.hud.activate_tool("tamagotchi"))
	assert(u.capsule.use(w._hack_pick_rect(fox).get_center()))
	await frames(1.65)
	assert(u.capsule.occupied() and u.capsule.body==fox)
	assert(not fox.get_meta(u.TAMA_CARED,false))
	assert(w.hud.activate_tool("tamagotchi-care") and u.open_tamagotchi())
	assert(u.apply_pet_care("play"))
	u._dismiss_tama()
	assert(fox.get_meta(u.TAMA_CARED,false) and fox.relation_to(luna)=="NEUTRAL")
	assert(w.hud.activate_tool("tamagotchi"))
	var landing_point:Vector2=luna.position+Vector2(70,0)
	assert(u.capsule.use(root.get_canvas_transform()*landing_point))
	await frames(1.65)
	assert(not fox.stowed and not u.capsule.occupied())
	bank=u.module_bank
	assert(bank.move_instance(luna.entity_id,turtle_id,Token,true) and bank.move_instance(luna.entity_id,fox_id,Token,false))
	await frames(.85)
	assert(fox.location_id==Meadow and burrow.remaining(fox)==0. and fox.relation_to(luna)=="NEUTRAL" and burrow.states[fox_id].signaled)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,path))
	host=current_scene
	refresh()
	assert(fox.get_meta(w.utility_artifacts.TAMA_CARED,false) and burrow.states[fox_id].signaled)
	await frames(.7)
	assert(fox.location_id==Meadow)
	# A real temporary self-stamp uses the same autonomous law; there is
	# no extra E invocation, no permanent player module and no manual TP.
	bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(luna.entity_id,fox_id,Token,true))
	place(turtle,Vector2(860,470))
	place(luna,Vector2(2440,660))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
	var stamp=w.utility_artifacts.reality_stamp
	assert(w.hud.activate_tool("stamp") and stamp.load_template(Token))
	pointer(w._hack_pick_rect(luna).get_center())
	key(KEY_E,true)
	await frames(stamp.SELF_HOLD+.1)
	key(KEY_E,false)
	assert(luna.uses_module("BURROW") and w.module_runtime.directed.active_id(luna).is_empty())
	await frames(.65)
	assert(luna.location_id==Meadow and burrow.remaining(luna)>0. and w.entities.list_ids()==ids)
	print("PASS burrow: real two carriers, autonomous loyal and wild near/far/rare routes, R pair, ordinary walk, care pet, timer/blocked route, transfer, save, wild FORWARD and REWIND ",hz," ",root.size)
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit()
