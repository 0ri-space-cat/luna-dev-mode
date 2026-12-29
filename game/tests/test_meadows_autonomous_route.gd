extends SceneTree
# Real public host, two different remote residents on independent geometry.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Schedule=preload("res://scripts/meadows/meadow_daily_schedule.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fixture="res://tests/fixtures/meadow_autonomous_route_catalog.json"
const FOX="LEVEL_QA_WALK_FOX"
const TURTLE="LEVEL_QA_WALK_TURTLE"
const TOP:=Vector3(5350,240,52)
const TOP_TURTLE:=Vector3(6850,240,52)
var hz:=60
var host:Node
var w:Node

func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func check_authoring():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router),space.last_error)
	assert(space.population[FOX].walk_route.size()==2)
	assert(space.population[TURTLE].daily_schedule[1].path3d.size()==2)
	var baseline:Dictionary=space.population.duplicate(true)
	for kind in ["malformed","wrong_height","wet","mixed","repeat","invalid_schedule"]:
		var corrupt:Dictionary=original.duplicate(true)
		var fox:Dictionary=corrupt.locations[-2].entities[0]
		match kind:
			"malformed":fox.patrol=[[5350,240,52,1]]
			"wrong_height":fox.patrol=[[5350,240,48]]
			"wet":fox.patrol=[[5480,400,0]]
			"mixed":fox.patrol.append([5350,580])
			"repeat":fox.patrol=[[4975,550,0]]
			"invalid_schedule":corrupt.locations.back().entities[0].daily_schedule[1].path[0]=[6850,600,27]
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),kind)
		assert(space.population==baseline)
func place(body:Body,point:Vector2,height:float):
	body.position=point
	body.motion.reset_on_surface(point,height)
	body.location_id=w._entity_location(point)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
	w.sync_location_recovery(body)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	check_authoring()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://walk_route_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.2)
	w=host.world
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	assert(fox!=null and turtle!=null and w.actor.location_id==w.LevelID)
	var unreachable:Dictionary=w.spatial.population[FOX].duplicate(true)
	unreachable.walk_route=[Route.at(fox),Vector3(5312,535,76.)]
	assert(not w.autonomous_routes.validate_authoring(fox,unreachable),"a valid but disconnected roof is not a walk route")
	assert(w.world_clock.set_time_of_day(800.))
	var fox_levels:Array=[]
	var turtle_levels:Array=[]
	var fox_last:=fox.position
	var turtle_last:=turtle.position
	var visited_top:=false
	var route_saved:=false
	for i in hz*30:
		await physics_frame
		assert(fox.motion.grounded and turtle.motion.grounded,"no fake jumps/falls along authored routes")
		assert(fox.position.distance_to(fox_last)<12. and turtle.position.distance_to(turtle_last)<12.,"not teleported")
		fox_last=fox.position
		turtle_last=turtle.position
		if fox_levels.is_empty() or not is_equal_approx(fox_levels.back(),fox.motion.elevation):fox_levels.append(fox.motion.elevation)
		if turtle_levels.is_empty() or not is_equal_approx(turtle_levels.back(),turtle.motion.elevation):turtle_levels.append(turtle.motion.elevation)
		if Route.arrived(fox,TOP):visited_top=true
		# Save an ordinary in-flight walking state, not a manufactured cursor.
		if not route_saved and fox.motion.elevation>0. and fox.motion.elevation<28. and turtle.motion.elevation>0.:
			assert(w.save_meadow_profile())
			var snapshot:Dictionary=Profile.make(w)
			var patrol:=Route.state(fox).duplicate(true)
			var daily:=Schedule.state(turtle).duplicate(true)
			var p:=fox.position
			var h:=fox.motion.elevation
			assert(snapshot.world.entities.any(func(e):return e.id==FOX and e.authored_walk_state==patrol))
			var bad:Dictionary=snapshot.duplicate(true)
			for e:Dictionary in bad.world.entities:
				if e.id==FOX:e.authored_walk_state.leg=99
			assert(not w.restore_meadow_profile(bad) and w.entities.get_entity(FOX)==fox)
			bad=snapshot.duplicate(true)
			for e:Dictionary in bad.world.entities:
				if e.id==TURTLE:e.daily_schedule_state.route_leg=999
			assert(not w.restore_meadow_profile(bad) and w.entities.get_entity(TURTLE)==turtle)
			assert(Profile.load_scene(host,host.profile_path))
			host=current_scene
			w=host.world
			fox=w.entities.get_entity(FOX)
			turtle=w.entities.get_entity(TURTLE)
			assert(fox.position.distance_to(p)<.1 and is_equal_approx(fox.motion.elevation,h) and Route.state(fox)==patrol and Schedule.state(turtle)==daily,str([fox.position,p,fox.motion.elevation,h,Route.state(fox),patrol,Schedule.state(turtle),daily]))
			fox_last=fox.position
			turtle_last=turtle.position
			route_saved=true
		if visited_top and turtle.voluntary_rest and Route.arrived(turtle,TOP_TURTLE):break
	print("fox levels ",fox_levels," turtle levels ",turtle_levels," fox ",Route.at(fox)," turtle ",Route.at(turtle)," rest ",turtle.voluntary_rest," route saved ",route_saved)
	assert(route_saved and visited_top and Route.arrived(turtle,TOP_TURTLE) and turtle.voluntary_rest)
	assert(fox_levels.size()>=10 and turtle_levels.size()>=10)
	assert(Schedule.state(turtle).get("route_leg")==1 and Schedule.state(turtle).rest_owned)
	assert(w.world_clock.set_pace_scale(0.))
	var paused_patrol:Dictionary=Route.state(fox).duplicate(true)
	var paused_daily:Dictionary=Schedule.state(turtle).duplicate(true)
	var paused_fox:=Route.at(fox)
	var paused_turtle:=Route.at(turtle)
	await frames(.5)
	assert(Route.at(fox)==paused_fox and Route.at(turtle)==paused_turtle and Route.state(fox)==paused_patrol and Schedule.state(turtle)==paused_daily)
	assert(w.world_clock.set_pace_scale(1.))
	# At night/time changes, ordinary route resumes from position and height,
	# not from the original point. A real user-controlled body is not driven.
	assert(w.world_clock.set_time_of_day(835.))
	await frames(.2)
	assert(not turtle.voluntary_rest and not Schedule.state(turtle).rest_owned)
	assert(fox.set_parameter("control_source","PLAYER"))
	await frames(.2)
	assert(not fox.has_meta(Route.DRIVE))
	assert(fox.set_parameter("control_source","NONE"))
	# Foreign location has no authored walking lease; no home teleport.
	var old_leg:int=Route.state(fox).leg
	assert(Travel.move_to_address(w,fox,w.LevelID,"from_template"))
	await frames(.3)
	assert(fox.location_id==w.LevelID and not fox.has_meta(Route.DRIVE) and Route.state(fox).leg==old_leg)
	# Restore the real route after returning to its registered birth region.
	assert(Travel.move_to_address(w,fox,"QA_SPATIAL_TEMPLATE","entry"))
	await frames(.3)
	assert(fox.has_meta(Route.DRIVE))
	# Ordinary history services include saved patrol and daily cursors;
	# operate the actual time button for an hour and rewind the same body.
	assert(w.world_clock.set_time_of_day(800.))
	await frames(1.05)
	var history=w.world_history
	var choice:Dictionary=history.selection(.05)
	assert(not choice.is_empty())
	var before:Dictionary={}
	for e:Dictionary in choice.state.world.entities:
		if e.id==FOX:before=e
	assert(before.has("authored_walk_state"))
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		e.pressed=down
		w._input(e)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	assert(not history.selection().is_empty())
	var from_history:Dictionary={}
	for e:Dictionary in history.selection().state.world.entities:
		if e.id==FOX:from_history=e
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(.3)
	w=current_scene.world
	fox=w.entities.get_entity(FOX)
	assert(fox!=null and Route.state(fox).leg==from_history.authored_walk_state.leg)
	assert(fox.location_id=="QA_SPATIAL_TEMPLATE")
	assert(fox.position.distance_to(Vector2(from_history.position[0],from_history.position[1]))<30.)
	print("PASS F6 autonomous height routes ",hz," Hz; both species, exact saved cursor, real FORWARD/REWIND")
	quit()
