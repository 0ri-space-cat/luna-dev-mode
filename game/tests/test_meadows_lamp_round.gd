extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Schedule=preload("res://scripts/meadows/meadow_daily_schedule.gd")
const Round=preload("res://scripts/meadows/meadow_lamp_round.gd")
const Fixture="res://tests/fixtures/meadow_lamp_round_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const Hill="QA_EMOT_HILL"
const First="LEVEL_KEEPER_A"
const Second="LEVEL_KEEPER_B"
const LA="LEVEL_LAMP_A_1"
const LB="LEVEL_LAMP_A_2"
const LC="LEVEL_LAMP_B_1"
const LD="LEVEL_LAMP_B_2"
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		w.get_viewport().push_input(e,true)
func place(body:Body,point:Vector2,region:=Third,height:=0.):
	assert(Travel._place(w,body,point,height,region),str([body.entity_id,point]))
func resident(id:String)->Body:return w.entities.get_entity(id) as Body
func lit(id:String)->bool:return resident(id).has_active_ability("GLOW")
func lit_art(id:String)->bool:return w.utility_artifacts.reality_stamp.lamp_light(resident(id)).enabled
func token(id:String)->String:return resident(id).record.get_component("ABILITY_SET").get("instances",{}).keys()[0]
func until_light(id:String,on:bool, seconds:=12.):
	for i in ceili(seconds*hz):
		if lit(id)==on:break
		await physics_frame
	assert(lit(id)==on,str([id,on,Schedule.state(resident(First)),Schedule.state(resident(Second)),resident(First).position,resident(Second).position]))
	await frames(.08)
	assert(lit_art(id)==on)
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.population.duplicate(true)
	assert(stable.size()==6 and stable[First].lamp_ids.size()==2 and stable[Second].lamp_ids.size()==2)
	for kind in ["wrong_form","wrong_action","no_xyz","bad_leg","negative_leg","bad_bool","bad_reference","remote_lamp","duplicate_lamp","far_lamp","near_lamp","wrong_height","malformed","two_keepers"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations[-2].entities[0]
		var phase:Dictionary=row.daily_schedule[1]
		match kind:
			"wrong_form":row.form="fox"
			"wrong_action":phase.action="REST"
			"no_xyz":phase.path=[[5290,540],[5390,540]]
			"bad_leg":phase.lamp_stops[0].leg=8
			"negative_leg":phase.lamp_stops[0].leg=-1
			"bad_bool":phase.lamp_stops[0].enabled="yes"
			"bad_reference":phase.lamp_stops[0].lamp="LEVEL_MISSING"
			"remote_lamp":phase.lamp_stops[0].lamp=LC
			"duplicate_lamp":phase.lamp_stops[1].lamp=LA
			"far_lamp":phase.path[0]=[5200,540,0]
			"near_lamp":phase.path[0]=[5290,575,0]
			"wrong_height":phase.path[0]=[5290,540,40]
			"malformed":phase.lamp_stops=[{}]
			"two_keepers":
				var other:Dictionary=row.duplicate(true)
				other.id="LEVEL_SECOND_KEEPER"
				other.point=[5200,560]
				bad.locations[-2].entities.append(other)
		assert(router.import_catalog(bad),router.last_error)
		assert(not space.import_catalog(bad,router) and space.population==stable,kind)
	assert(router.import_catalog(data) and space.import_catalog(data,router) and space.population==stable)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://lamp_round.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.18)
	w=host.world
	var a:Body=w.actor
	var first:=resident(First)
	var second:=resident(Second)
	var ids:Array=w.entities.list_ids()
	var tokens:Array=[token(LA),token(LB),token(LC),token(LD)]
	assert(not first.visible and not second.visible and not a.get_parameter("see_invisible"))
	for id:String in [LA,LB,LC,LD]:assert(not lit(id) and not lit_art(id))
	# Both actual routes begin while player is on a different screen.
	assert(w.world_clock.set_time_of_day(1080.))
	await frames(.1)
	assert(not lit(LA) and not lit(LB))
	for i in ceili(10.*hz):
		if Schedule.state(first).get("lamp_wait",0.)>0.:break
		await physics_frame
	var wait_before:float=Schedule.state(first).get("lamp_wait",0.)
	assert(wait_before>0. and not lit(LA))
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.8)
	assert(is_equal_approx(float(Schedule.state(first).lamp_wait),wait_before) and not lit(LA))
	assert(w.world_clock.set_pace_scale(1.))
	first.magic_stasis_remaining=.4
	await frames(.15)
	assert(is_equal_approx(float(Schedule.state(first).lamp_wait),wait_before) and not lit(LA))
	first.magic_stasis_remaining=0.
	# Restore in the actual pause BEFORE the first exchange.
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	first=resident(First)
	second=resident(Second)
	a=w.actor
	assert(is_equal_approx(float(Schedule.state(first).lamp_wait),wait_before) and not lit(LA))
	await until_light(LA,true)
	assert(not lit(LB) and not first.visible)
	assert(first.position.distance_to(resident(LA).position)<=Round.REACH)
	# Save in the walk, and preserve the original token and cursor.
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	first=resident(First)
	second=resident(Second)
	a=w.actor
	assert(lit(LA) and not lit(LB) and not first.visible)
	await until_light(LB,true)
	await until_light(LD,true)
	assert(lit(LC) and not first.visible and not second.visible and w.entities.list_ids()==ids)
	assert([token(LA),token(LB),token(LC),token(LD)]==tokens)
	assert(is_equal_approx(Round.brightness(w,w.spatial.population[First]),.6))
	# A final completed visit cannot override a later intervention every frame.
	var components:Dictionary=resident(LB).record.get_component("ABILITY_SET")
	components.instances[tokens[1]].enabled=false
	assert(resident(LB).record.set_component("ABILITY_SET",components))
	await frames(.5)
	assert(not lit(LB) and not lit_art(LB))
	components.instances[tokens[1]].enabled=true
	assert(resident(LB).record.set_component("ABILITY_SET",components))
	await frames(.1)
	# Ordinary doorway and sight change presentation, never lamp state.
	place(a,Vector2(420,440),w.LevelID)
	tap(KEY_E)
	await frames(.15)
	assert(a.location_id==Third)
	place(a,Vector2(5360,590))
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	await frames(.12)
	assert(first.visible and not second.visible and lit(LA) and lit(LB))
	_eye_key(true)
	await frames(.15)
	assert(not first.visible and lit(LA) and lit(LB))
	_eye_key(false)
	await frames(.12)
	# Extract actual original GLOW from first lamp. No route can recreate it.
	assert(w.utility_artifacts.module_bank.move_instance(a.entity_id,LA,tokens[0],true))
	assert(not lit(LA) and not resident(LA).record.get_component("ABILITY_SET").get("instances",{}).has(tokens[0]))
	# Manual autonomy off keeps the distant keeper from switching.
	assert(second.set_parameter("ai_enabled",false))
	assert(w.world_clock.set_time_of_day(360.))
	await until_light(LB,false)
	await frames(.5)
	assert(lit(LC) and lit(LD))
	assert(second.set_parameter("ai_enabled",true))
	await until_light(LD,false)
	assert(lit(LC))
	await until_light(LC,false)
	await frames(.1)
	assert(not lit(LA) and not lit(LB) and not lit(LC) and not lit(LD))
	assert(is_equal_approx(Round.brightness(w,w.spatial.population[First]),1.))
	# Genuine midnight crossing is ordinary time; evening route still
	# exists after an extracted module and never resurrects its token.
	assert(w.world_clock.set_time_of_day(1080.))
	await until_light(LB,true)
	assert(not lit(LA) and a.record.get_component("ABILITY_BANK").get("instances",{}).has(tokens[0]))
	await until_light(LD,true)
	assert(lit(LC))
	assert(w.save_meadow_profile())
	# Save a stable scene, then a different dawn follows actual walking.
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	await frames(.2)
	var mark:Dictionary=w.world_history._records.front()
	assert(w.world_clock.set_time_of_day(360.) and w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(not lit(LB) and not lit(LC) and not lit(LD))
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button") and w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_Q)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	await frames(.12)
	assert(lit(LB) and lit(LC) and lit(LD) and not lit(LA))
	assert(w.entities.list_ids()==ids and w.actor.record.get_component("ABILITY_BANK").get("instances",{}).has(tokens[0]))
	# A bogus dwell cursor is rejected rather than executing an action.
	var forged:=Profile.make(w)
	for row:Dictionary in forged.world.entities:
		if row.id==First:row.daily_schedule_state.lamp_wait=90.
	assert(not Profile._preflight(w,forged,w.profile_path))
	# A lamp physically moved away is not changed remotely by a calendar.
	# Restoring it after the missed visit cannot replay the completed stop.
	var original:=resident(LC).position
	place(resident(LC),Vector2(6970,600),Hill,36.)
	assert(w.world_clock.set_time_of_day(360.))
	await until_light(LD,false)
	for i in ceili(12.*hz):
		var state:Dictionary=Schedule.state(resident(Second))
		if state.get("route_leg",-1)==1 and state.get("lamp_wait",-1.)==0.:break
		await physics_frame
	assert(Schedule.state(resident(Second)).get("lamp_wait",-1.)==0. and lit(LC))
	place(resident(LC),original,Hill,36.)
	await frames(.6)
	assert(lit(LC))
	assert(w.world_clock.set_time_of_day(1080.))
	await until_light(LD,true)
	await until_light(LB,true)
	if OS.get_cmdline_user_args().has("--full-forward"):
		assert(w.world_clock.set_time_of_day(359.9))
		assert(w.hud.activate_tool("time-button"))
		w.utility_artifacts.time_direction="FORWARD"
		w.utility_artifacts.time_forward.qa_disable_episodes=true
		var forward=w.utility_artifacts.time_forward
		tap(KEY_Q)
		assert(forward.active() and not w.player_is_present())
		while forward.active():await physics_frame
		assert(forward.last_result=="COMPLETED" and w.player_is_present(),forward.last_result)
		await frames(.2)
		for id:String in [LA,LB,LC,LD]:assert(not lit(id) and not lit_art(id))
		assert(w.entities.list_ids()==ids and w.save_meadow_profile())
		print("PASS actual absent hour crosses dawn and completes both distant lamp rounds")
	print("PASS F6 LAMP ROUND: actual hidden walkers and four real lamps, ordered visit, independent sight, extracted GLOW, autonomy, save and REWIND ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
