extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Schedule=preload("res://scripts/meadows/meadow_daily_schedule.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fixture:="res://tests/fixtures/meadow_daily_schedule_catalog.json"
const FOX:="LEVEL_QA_FOX"
const TURTLE:="LEVEL_QA_TURTLE"
const REGION:="QA_SPATIAL_TEMPLATE"
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func check_authoring():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router))
	var plan:Array=space.population[FOX].daily_schedule
	assert(Schedule.phase_for(plan,0)==2 and Schedule.phase_for(plan,359)==2 and Schedule.phase_for(plan,360)==0 and Schedule.phase_for(plan,720)==1 and Schedule.phase_for(plan,1439)==2)
	var baseline:Dictionary=space.population.duplicate()
	for error in ["bad_minute","duplicate_minute","reverse","bad_action","path_for_wander","missing_path","water","food","bad_leg"]:
		var corrupt:Dictionary=original.duplicate(true)
		var rows:Array=corrupt.locations.back().entities
		var phases:Array=rows[0].daily_schedule
		match error:
			"bad_minute":phases[0].at=1440
			"duplicate_minute":phases[1].at=phases[0].at
			"reverse":phases.reverse()
			"bad_action":phases[0].action="teleport"
			"path_for_wander":phases[1].path=[[5600,530]]
			"missing_path":phases[0].erase("path")
			"water":phases[0].path=[[5450,380]]
			"food":rows[2].daily_schedule=phases
			"bad_leg":phases[2].path=[[5600,530],[5600,530]]
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),error)
		assert(space.population==baseline,error)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	check_authoring()
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	root.add_child(host)
	current_scene=host
	await frames(.2)
	w=host.world
	var fox:Node=w.entities.get_entity(FOX)
	var turtle:Node=w.entities.get_entity(TURTLE)
	assert(w.actor.location_id!=REGION,"other location really simulates")
	assert(fox.location_id==REGION and turtle.location_id==REGION)
	assert(w.world_clock.set_time_of_day(17*60.+30.))
	var fox_start:Vector2=fox.position
	var turtle_start:Vector2=turtle.position
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_E
		event.physical_keycode=KEY_E
		event.pressed=down
		w._input(event)
	assert(w.utility_artifacts.time_forward.active())
	var last_fox:Vector2=fox.position
	var last_turtle:Vector2=turtle.position
	for i in 4000:
		await physics_frame
		assert(fox.position.distance_to(last_fox)<20. and turtle.position.distance_to(last_turtle)<20.,"calendar never teleports")
		last_fox=fox.position
		last_turtle=turtle.position
		if not w.utility_artifacts.time_forward.active():break
	assert(not w.utility_artifacts.time_forward.active())
	assert(w.world_clock.precise_minute_of_day()>18*60.)
	assert(fox.get_parameter("asleep") and turtle.get_parameter("asleep"),"both reach real beds off-screen")
	assert(fox.position.distance_to(fox_start)>15. and turtle.position.distance_to(turtle_start)>15.)
	assert(fox.position.distance_to(Vector2(5600,565))<10. and turtle.position.distance_to(Vector2(5710,610))<10.)
	assert(Schedule.state(fox).rest_owned and Schedule.state(turtle).rest_owned)
	var rest_save:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	var wake:float=fox.sleep_remaining
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.4)
	assert(is_equal_approx(fox.sleep_remaining,wake))
	assert(w.world_clock.set_pace_scale(1.))
	# A physical wake must not be instantly defeated by the timetable.
	fox.take_nonlethal_damage(1)
	await frames(.2)
	assert(not fox.get_parameter("asleep") and Schedule.state(fox).wake_delay>5.)
	# Preserve the cooldown, not the mere rendered sleep pose.
	var woke:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(woke))
	fox=w.entities.get_entity(FOX);turtle=w.entities.get_entity(TURTLE)
	assert(not fox.get_parameter("asleep") and Schedule.state(fox).wake_delay>5.)
	await frames(.25)
	assert(not fox.get_parameter("asleep"))
	assert(w.restore_meadow_profile(rest_save))
	fox=w.entities.get_entity(FOX);turtle=w.entities.get_entity(TURTLE)
	assert(fox.get_parameter("asleep") and Schedule.state(fox).rest_owned)
	# Dawn switches schedules and walks to corresponding anchors.
	assert(w.world_clock.set_time_of_day(6*60.))
	await frames(.15)
	assert(not fox.get_parameter("asleep") and not turtle.get_parameter("asleep"))
	for i in 200:
		await physics_frame
		if fox.position.distance_to(Vector2(5600,530))<10. and turtle.position.distance_to(Vector2(5670,610))<10.:break
	assert(fox.position.distance_to(Vector2(5600,530))<10. and turtle.position.distance_to(Vector2(5670,610))<10.)
	# A forced spell sleep is not the scheduler's lease.
	assert(fox.try_fall_asleep(15.,false))
	assert(w.world_clock.set_time_of_day(18*60.))
	await frames(.3)
	assert(fox.get_parameter("asleep") and not fox.voluntary_rest and not Schedule.state(fox).rest_owned)
	assert(w.world_clock.set_time_of_day(12*60.))
	await frames(.2)
	assert(fox.get_parameter("asleep") and not fox.voluntary_rest)
	# Moving a scheduled resident away does not teleport it home.
	assert(Travel.move_near(w,turtle,w.actor))
	await frames(.2)
	assert(turtle.location_id==w.LevelID)
	assert(w.world_clock.set_time_of_day(18*60.))
	await frames(.25)
	assert(turtle.location_id==w.LevelID and not turtle.has_meta(Schedule.DRIVE))
	# A conscious edit overrides normal daily intent.
	assert(fox.set_parameter("asleep",false))
	assert(fox.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("control_source","PLAYER"))
	await frames(.25)
	assert(not fox.has_meta(Schedule.DRIVE) and not Schedule.state(fox).rest_owned)
	var bad:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	for row in bad.world.entities:
		if row.id==FOX:row.daily_schedule_state.phase=12
	assert(not w.restore_meadow_profile(bad))
	print("MEADOWS DAILY SCHEDULE OK: authoring, two off-screen routes, sleep, wake cooldown, dawn, forced sleep, transfer, player authority, snapshot")
	quit()
