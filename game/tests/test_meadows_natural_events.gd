extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fixture="res://tests/fixtures/meadow_natural_events_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const DAY="QA_DAY_BLOOM"
const NIGHT="QA_NIGHT_BLOOM"
const PATH="QA_BLOOM_PATH"
const NIGHT_PATH="QA_NIGHT_PATH"
const ROOTS="QA_BLOOM_ROOTS"
const NIGHT_ROOTS="QA_NIGHT_ROOTS"
const Schedule=preload("res://scripts/meadows/meadow_daily_schedule.gd")
const DAY_VISITOR="LEVEL_QA_DAY_VISITOR"
const NIGHT_VISITOR="LEVEL_QA_NIGHT_VISITOR"
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func support(id:String)->bool:return w.observation_surfaces.active.has(id)
func solid(id:String)->bool:return w.observation_gates.is_solid(id)
func openness(id:String)->float:return w.observation_gates.openness(id)
func place(body:Body,at:Vector2,h:=0.):
	body.position=at
	body.location_id=Third
	body.motion.reset_on_surface(at,0.0)
	body.motion.elevation=h
	body.motion.grounded=h==0.0
	body.motion.vertical_speed=0.
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
	w.sync_location_recovery(body)
func edit_clock(value:String):
	assert(w.hud.activate_tool("wand") and w.access.set_wand_mode("DEVELOPER"))
	var p:Vector2=w.hud.clock_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=p
		event.pressed=down
		w._input(event)
	assert(w._target=="CLOCK" and w.pause_world.mode=="editor")
	assert(w.commit_target("CLOCK",{"TIME":value}))
	assert(w._target.is_empty())
func check_authoring():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router),space.last_error)
	assert(space.natural_support_specs().size()==2 and space.natural_barrier_specs().size()==2)
	var day_plan:Array=space.population[DAY_VISITOR].daily_schedule
	var night_plan:Array=space.population[NIGHT_VISITOR].daily_schedule
	assert(day_plan[0].at==802 and day_plan[0].action=="WAIT" and day_plan[1].at==805)
	assert(night_plan[0].at==2 and night_plan[0].action=="WANDER" and night_plan[1].at==1439)
	assert(not space.phenomenon_active(DAY,801.999) and space.phenomenon_active(DAY,802.) and not space.phenomenon_active(DAY,805.))
	assert(space.phenomenon_active(NIGHT,1439.) and space.phenomenon_active(NIGHT,0.) and not space.phenomenon_active(NIGHT,2.))
	assert(not space.phenomenon_active("UNKNOWN",0.) and not space.phenomenon_active(NIGHT,1440.))
	for error in ["bad_range","fractional","duplicate_event","outside_support","duplicate_geometry","overlap","entry","bad_gate_height","water","extra_field","unknown_visit","bad_visit_path","duplicate_schedule"]:
		var corrupt:Dictionary=original.duplicate(true)
		var spatial:Dictionary=corrupt.locations.back().spatial
		var e:Dictionary=spatial.phenomena[0]
		match error:
			"bad_range":e.end=e.start
			"fractional":e.start=801.5
			"duplicate_event":e.id=NIGHT
			"outside_support":e.supports[0].outline[0]=[9000,9000]
			"duplicate_geometry":e.barriers[0].id=PATH
			"overlap":e.barriers[0].bounds=[5250,520,20,75]
			"entry":e.barriers[0].bounds=[5090,470,20,25]
			"bad_gate_height":e.barriers[0].height=0
			"water":e.barriers[0].bounds=[5450,370,20,60]
			"extra_field":e.requires_tool="wand"
			"unknown_visit":corrupt.locations.back().entities[0].natural_visit.event="UNKNOWN"
			"bad_visit_path":corrupt.locations.back().entities[0].natural_visit.path=[[5450,380]]
			"duplicate_schedule":corrupt.locations.back().entities[0].daily_schedule=[]
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),error)
		assert(space.natural_support_specs().size()==2 and space.phenomenon_active(DAY,802.))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	check_authoring()
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://natural_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.2)
	w=host.world
	assert(not w.natural_event_active(DAY) and not support(PATH) and solid(ROOTS))
	var fox:Body=w._fox
	assert(Travel.move_to_address(w,fox,Third,"entry") and fox.set_parameter("behavior_mode","IDLE"))
	var visitor:Body=w.entities.get_entity(DAY_VISITOR)
	var visit_start:=visitor.position
	var night_visitor:Body=w.entities.get_entity(NIGHT_VISITOR)
	assert(visitor.location_id==Third and night_visitor.location_id==Third)
	assert(w.world_clock.set_time_of_day(801.9))
	# Ordinary time reaches the first instant, then real barrier animation
	# begins. The player remains in the Meadows, not the event region.
	await frames(.19)
	assert(w.natural_event_active(DAY) and support(PATH) and solid(ROOTS) and openness(ROOTS)>0.)
	assert(w.world_clock.set_pace_scale(0.))
	var phase:=openness(ROOTS)
	await frames(.35)
	assert(openness(ROOTS)==phase and solid(ROOTS) and support(PATH))
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.35)
	assert(not solid(ROOTS) and openness(ROOTS)==1.)
	# Real animal falls onto the now-existing surface. An item in the
	# opening is physical and survives when the phase closes.
	place(fox,Vector2(5260,550),70.)
	var donut:Body=w.create_meadow_consumable("QA_NATURAL_DONUT","RAINBOW_DONUT",Vector2(5300,400),0.)
	assert(donut!=null)
	assert(donut.set_parameter("mass",1.0))
	var last_visit:=visitor.position
	for i in ceili(hz*1.1):
		await physics_frame
		assert(visitor.position.distance_to(last_visit)<20.,"visitor is not teleported")
		last_visit=visitor.position
	assert(visitor.position.distance_to(Vector2(5455,640))<10. and visitor.position.distance_to(visit_start)>10.,str([visitor.position,visit_start]))
	assert(visitor.has_meta(Schedule.DRIVE))
	assert(fox.motion.grounded and is_equal_approx(fox.motion.elevation,36.))
	assert(donut.motion.grounded and donut.location_id==Third)
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(not snapshot.observation_surfaces.has(PATH) and snapshot.observation_gates.has(ROOTS))
	assert(w.save_meadow_profile())
	# A forged independent support flag or inconsistent saved minute fails.
	var corrupt:Dictionary=snapshot.duplicate(true)
	corrupt.observation_surfaces.append(PATH)
	assert(not w.restore_meadow_profile(corrupt))
	corrupt=snapshot.duplicate(true)
	corrupt.clock.day_minute=806.
	assert(not w.restore_meadow_profile(corrupt))
	assert(support(PATH) and fox.motion.grounded)
	# Exact time through the actual HUD hack updates support immediately,
	# before the next checkpoint. It does not teleport or delete the fox.
	edit_clock("13:25")
	assert(not support(PATH) and not fox.motion.grounded and is_equal_approx(fox.motion.elevation,36.))
	await frames(.7)
	assert(fox.motion.grounded and is_equal_approx(fox.motion.elevation,0.))
	assert(not solid(ROOTS) and openness(ROOTS)==1. and donut.position.distance_to(Vector2(5300,400))<1.)
	var blocked_snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(not w.natural_event_active(DAY) and not support(PATH))
	assert(w.restore_meadow_profile(blocked_snapshot))
	donut=w.entities.get_entity("QA_NATURAL_DONUT")
	await frames(.35)
	assert(not solid(ROOTS) and not support(PATH) and donut.position.distance_to(Vector2(5300,400))<1.)
	place(donut,Vector2(5370,470))
	await frames(.4)
	assert(solid(ROOTS) and w._walls.has(w.observation_gates.entries[ROOTS].wall))
	# Old profiles did not contain calendar barriers; derived geometry is
	# staged from the saved clock before validating physical bodies.
	var legacy:Dictionary=snapshot.duplicate(true)
	legacy.observation_gates.erase(ROOTS)
	legacy.observation_gates.erase(NIGHT_ROOTS)
	assert(w.restore_meadow_profile(legacy))
	assert(not solid(ROOTS) and solid(NIGHT_ROOTS))
	assert(w.restore_meadow_profile(snapshot))
	fox=w._fox
	donut=w.entities.get_entity("QA_NATURAL_DONUT")
	visitor=w.entities.get_entity(DAY_VISITOR)
	night_visitor=w.entities.get_entity(NIGHT_VISITOR)
	assert(visitor.position.distance_to(Vector2(5455,640))<10.)
	assert(support(PATH) and not solid(ROOTS) and fox.motion.grounded and fox.motion.elevation==36.)
	assert(donut.position.distance_to(Vector2(5300,400))<1.)
	# Midnight wrapping is a single continuous window, not a second daily
	# event. Observe it even when the actor isn't there.
	edit_clock("23:59")
	assert(support(NIGHT_PATH) and not support(PATH))
	await frames(1.3)
	assert(w.world_clock.minute_of_day()==0 and support(NIGHT_PATH) and not solid(NIGHT_ROOTS))
	assert(night_visitor.has_meta(Schedule.DRIVE))
	await frames(2.)
	assert(not support(NIGHT_PATH) and solid(NIGHT_ROOTS))
	assert(not night_visitor.has_meta(Schedule.DRIVE))
	# Make the same event recur without self-created items or powers.
	edit_clock("13:22")
	assert(support(PATH))
	place(fox,Vector2(5260,550),70.)
	place(donut,Vector2(5370,470))
	await frames(1.05)
	assert(fox.motion.grounded and fox.motion.elevation==36. and support(PATH))
	var history=w.world_history
	var choice:Dictionary=history.selection(.05)
	assert(not choice.is_empty(),"real history")
	assert(choice.state.clock.day_minute>=802. and choice.state.clock.day_minute<805.)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_E
		event.physical_keycode=KEY_E
		event.pressed=down
		w._input(event)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(not w.utility_artifacts.time_forward.active() and not support(PATH) and solid(ROOTS))
	assert(w._fox.motion.grounded and is_equal_approx(w._fox.motion.elevation,0.))
	w.utility_artifacts.time_direction="REWIND"
	assert(not history.selection().is_empty())
	assert(w.request_history_jump())
	await frames(.3)
	w=current_scene.world
	assert(support(PATH) and not solid(ROOTS) and w._fox.motion.grounded and is_equal_approx(w._fox.motion.elevation,36.))
	assert(w.entities.get_entity("QA_NATURAL_DONUT")!=null)
	# Player movement meets the real native wall, then crosses the very
	# same lane after the bloom. No quest flag or status UI is involved.
	var actor:Body=w.actor
	assert(Travel.move_to_address(w,actor,Third,"entry"))
	place(actor,Vector2(5250,420))
	w.reset_player_travel_trace()
	place(w.entities.get_entity("QA_NATURAL_DONUT"),Vector2(5380,480))
	edit_clock("13:25")
	await frames(.4)
	assert(solid(ROOTS))
	w.set_test_input(Vector2.RIGHT)
	await frames(.65)
	w.set_test_input(Vector2.ZERO)
	assert(actor.position.x<5290-actor.foot_radius()+2.,str(actor.position))
	edit_clock("13:22")
	await frames(.35)
	assert(not solid(ROOTS))
	w.set_test_input(Vector2.RIGHT)
	await frames(.85)
	w.set_test_input(Vector2.ZERO)
	assert(actor.position.x>5310+actor.foot_radius(),str(actor.position))
	print("PASS F6 natural calendar, physical support/barrier/visits, actual FORWARD/REWIND ",hz)
	quit()
