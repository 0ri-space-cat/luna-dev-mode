extends SceneTree
# Actual F6 scene, moving bodies through one shared height graph.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Directed=preload("res://scripts/meadows/meadow_directed_route.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const FOX="LEVEL_QA_WALK_FOX"
const TURTLE="LEVEL_QA_WALK_TURTLE"
var hz:=60
var host:Node
var w:Node

func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(body:Body,point:Vector2,height:float):
	body.position=point
	body.motion.reset_on_surface(point,height)
	body.location_id=w._entity_location(point)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
	w.sync_location_recovery(body)
func setup_behavior(body:Body,mode:String):
	assert(body.set_parameter("behavior_mode",mode))
	assert(body.set_parameter("target_group","LUNA"))
	assert(body.set_parameter("sense_range",12.))
	assert(body.set_parameter("follow_distance",1.0))
func climb(body:Body,seconds:float,top:float)->bool:
	var last:=body.position
	var levels:Array=[]
	for i in ceili(seconds*hz):
		await physics_frame
		assert(body.motion.grounded,"directed route must stay grounded")
		assert(last.distance_to(body.position)<15.,"no teleport")
		last=body.position
		if levels.is_empty() or not is_equal_approx(levels.back(),body.motion.elevation):levels.append(body.motion.elevation)
		if absf(body.motion.elevation-top)<.1:
			print(body.entity_id," traversed ",levels," to ",Route.at(body))
			return true
	print(body.entity_id," stalled ",Route.at(body)," levels ",levels," target ",body.brain.last_target_id," cache ",body.get_meta(Directed.CACHE,{}))
	return false
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_autonomous_route_catalog.json"
	host.profile_path="user://directed_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.2)
	w=host.world
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	assert(fox!=null and turtle!=null)
	assert(w.world_clock.set_time_of_day(700.))
	assert(Travel.move_to_address(w,w.actor,"QA_SPATIAL_TEMPLATE","summit"))
	place(fox,Vector2(4975,550),0.)
	setup_behavior(fox,"CHASE")
	# The real target changes position on the final floor during pursuit.
	await frames(2.0)
	place(w.actor,Vector2(5370,215),52.)
	assert(await climb(fox,25.,52.))
	assert(fox.brain.last_target_id==w.actor.entity_id and fox.is_pursuing(w.actor.entity_id))
	await frames(2.)
	assert(fox.position.distance_to(w.actor.position)<110.)
	# Real depth and collision restored without serializing an ephemeral path.
	assert(w.save_meadow_profile())
	var p:=Route.at(fox)
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	assert(Route.at(fox).distance_to(p)<.1 and fox.get_parameter("behavior_mode")=="CHASE")
	# A disconnected elevated roof is not magically reachable.
	place(w.actor,Vector2(5312,535),76.)
	await frames(.5)
	var waiting:=Route.at(fox)
	await frames(2.)
	assert(Route.at(fox).distance_to(waiting)<3. and fox.motion.grounded)
	# Relationship-card hostility now uses the same staircase, including
	# opposite directions, even when the height difference exceeds 16.
	place(w.actor,Vector2(4975,550),0.)
	assert(fox.set_parameter("behavior_mode","WANDER"))
	fox.set_relation_cards({"LUNA":"HOSTILE","fox":"FRIEND"})
	assert(await climb(fox,30.,0.))
	assert(fox.brain.last_resolved_mode=="CHASE" and fox.brain.last_target_id==w.actor.entity_id)
	fox.set_relation_cards({"LUNA":"NEUTRAL","fox":"FRIEND"})
	place(turtle,Vector2(6475,550),0.)
	assert(Travel.move_to_address(w,w.actor,"QA_STAIR_SCHEDULE","summit"))
	setup_behavior(turtle,"FOLLOW")
	assert(turtle.set_parameter("follow_distance",2.0))
	assert(await climb(turtle,35.,52.))
	await frames(2.)
	assert(turtle.position.distance_to(w.actor.position)<170.)
	# STOP is a real world-time pause, not a path cancellation or teleport.
	assert(w.world_clock.set_pace_scale(0.))
	var stop:=Route.at(turtle)
	await frames(.5)
	assert(Route.at(turtle)==stop)
	assert(w.world_clock.set_pace_scale(1.))
	# A target on the top floor behind the turtle: the only safe escape is
	# around the summit via the same staircase. Never walk into empty space.
	place(w.actor,Vector2(6850,195),52.)
	place(turtle,Vector2(6850,270),52.)
	setup_behavior(turtle,"FLEE")
	assert(await climb(turtle,30.,28.))
	assert(turtle.brain.last_target_id==w.actor.entity_id)
	# Taking control cancels autonomous drive immediately.
	assert(turtle.set_parameter("ai_enabled",false))
	assert(turtle.set_parameter("control_source","PLAYER"))
	await frames(.3)
	var controlled:=Route.at(turtle)
	await frames(.5)
	assert(Route.at(turtle).distance_to(controlled)<1.)
	assert(turtle.set_parameter("control_source","NONE"))
	assert(turtle.set_parameter("ai_enabled",true))
	if OS.get_environment("LUNA_DIRECTED_HISTORY")=="1":
		# Use the actual time artifact and same validated profile history.
		await frames(1.05)
		assert(not w.world_history.selection(.05).is_empty())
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
		var boundary:Dictionary=w.world_history.selection()
		assert(not boundary.is_empty())
		var saved:Dictionary={}
		for e:Dictionary in boundary.state.world.entities:
			if e.id==TURTLE:saved=e
		assert(not saved.is_empty())
		w.utility_artifacts.time_direction="REWIND"
		assert(w.request_history_jump())
		await frames(.3)
		w=current_scene.world
		turtle=w.entities.get_entity(TURTLE)
		assert(turtle!=null and turtle.location_id=="QA_STAIR_SCHEDULE" and turtle.get_parameter("behavior_mode")=="FLEE")
		assert(turtle.position.distance_to(Vector2(saved.position[0],saved.position[1]))<30.)
		print("PASS F6 directed route real FORWARD/REWIND")
	print("PASS F6 directed height routes ",hz," Hz; moving target, chase, follow, flee, save reload, STOP and control")
	quit()
