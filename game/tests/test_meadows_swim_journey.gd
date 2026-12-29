extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Volume=preload("res://scripts/meadows/meadow_volume_navigation.gd")
const Shore=preload("res://scripts/meadows/meadow_shore_drive.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Fixture="res://tests/fixtures/meadow_swim_journey_catalog.json"
const A="QA_SPATIAL_TEMPLATE"
const B="QA_SWIM_TUNNEL_EXIT"
const FOX="LEVEL_SWIM_FOX"
const TURTLE="LEVEL_SWIM_TURTLE"
var hz:=60
var host:Node
var w:Node

func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func at(body:Body)->Vector3:return Route.at(body)
func row(id:String,data:Dictionary)->Dictionary:return data.world.entities.filter(func(e):return e.id==id)[0]
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w._input(e)
func grant(token:String,body:Body):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
func verify(body:Body,old:Vector3,location:String):
	assert(body.location_id in [A,B] and body.fits_motion_walls_at(body.position,body.motion.elevation),str(at(body)))
	if body.location_id==location:assert(at(body).distance_to(old)<35.,str([old,at(body)]))
	else:
		assert(absf(at(body).z-old.z)<4. and body.can_swim() and body._current_water()!=null)
		assert(absf(body.position.x-old.x-(1200. if location==A else -1200.))<20.)
func authoring():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	assert(space.population[FOX].journey_route.size()==10 and space.population[TURTLE].journey_route.size()==9)
	var base:=space.regions.duplicate(true)
	for kind in ["unknown","too_shallow","below_bed","not_return","wrong_address","no_foreign_goal","conflict"]:
		var corrupt:Dictionary=data.duplicate(true)
		var d:Dictionary=corrupt.locations[-2].entities[0]
		match kind:
			"unknown":d.swim_journey[1].passage="NO_PASSAGE"
			"too_shallow":d.swim_journey[1].depth=-5
			"below_bed":d.swim_journey[1].depth=-75
			"not_return":d.swim_journey.pop_back()
			"wrong_address":d.swim_journey[2]=[5300,493,-48]
			"no_foreign_goal":d.swim_journey=[[5300,493,-52],d.swim_journey[1],d.swim_journey[4]]
			"conflict":d.patrol=[[5100,530,0]]
		assert(router.import_catalog(corrupt),kind)
		assert(not space.import_catalog(corrupt,router) and space.regions==base,kind)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	authoring()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://swim_journey_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	assert(is_instance_valid(fox) and is_instance_valid(turtle),w.spatial.last_error)
	assert(not fox.can_swim() and not turtle.can_swim() and Route.state(fox).is_empty() and Route.state(turtle).is_empty())
	var water=w.volume_drive.shore.water_at(fox,Vector3(5410,493,-40))
	var ordinary:=Volume.new()
	var known:=Volume.new()
	assert(ordinary.setup(w,fox,"SWIM",water) and known.setup(w,fox,"SWIM",water,A,"QA_DEEP_TUNNEL"))
	assert(not ordinary.clear_leg(Vector3(5410,493,-40),Vector3(5428,493,-40)))
	assert(known.clear_leg(Vector3(5410,493,-40),Vector3(5428,493,-40)))
	for b:Body in [fox,turtle]:
		assert(b.set_parameter("ai_enabled",false) and b.set_parameter("speed",1.3))
	# Real same-depth obstruction on the opposite side: an itinerary
	# cannot remotely relocate the blocker or advance its own leg.
	assert(Travel._place(w,turtle,Vector2(6895,493),0.,B))
	assert(turtle.set_parameter("size",1.8))
	assert(turtle.apply_impulse(Vector2(-440,0)*turtle._total_mass()))
	for i in hz*15:
		await physics_frame
		if turtle.motion.grounded and turtle.motion.elevation<-60. and turtle.position.x<6616.:break
	assert(turtle.location_id==B and turtle.motion.elevation<-60. and turtle.position.x<6616.)
	grant("QA_JOURNEY_FOX",fox)
	assert(fox.set_parameter("behavior_mode","WANDER") and fox.set_parameter("luna_relation","NEUTRAL") and fox.set_parameter("ai_enabled",true))
	var original_location:String=w.actor.location_id
	for i in hz*20:
		var old:=at(fox)
		var loc:=fox.location_id
		await physics_frame
		verify(fox,old,loc)
		assert(fox.location_id==A)
		if fox.position.x>5419.8:break
	assert(fox.position.x>5419. and fox.position.x<=5420. and Route.state(fox).leg==3)
	await frames(.5)
	assert(fox.location_id==A and Route.state(fox).leg==3)
	var waiting:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(waiting))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	await frames(.35)
	assert(fox.location_id==A and turtle.location_id==B and Route.state(fox).leg==3)
	assert(Travel._place(w,turtle,Vector2(5495,555),0.,A))
	assert(turtle.set_parameter("size",.8))
	for i in hz*5:
		await physics_frame
		if fox.location_id==B:break
	print("JOURNEY first ",fox.location_id," ",at(fox)," ",Route.state(fox)," ",fox.get_meta(Shore.CACHE,{}))
	assert(fox.location_id==B and int(Route.state(fox).leg)==4 and fox.motion.elevation<-30. and w.actor.location_id==original_location)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.save_meadow_profile() and w.restore_meadow_profile(saved))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	assert(fox.location_id==B and fox.can_swim() and Route.state(fox).leg==int(row(FOX,saved).authored_walk_state.leg))
	assert(at(fox).distance_to(Vector3(row(FOX,saved).position[0],row(FOX,saved).position[1],row(FOX,saved).motion.elevation))<.1)
	var before_pause:=at(fox)
	var pause_state:=Route.state(fox).duplicate(true)
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.35)
	assert(at(fox)==before_pause and Route.state(fox)==pause_state)
	assert(w.world_clock.set_pace_scale(1.))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_JOURNEY_FOX",true))
	await frames(.55)
	assert(not fox.can_swim() and not fox.has_meta(Shore.EXACT) and not fox.has_meta(Shore.CACHE) and fox.location_id==B)
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_JOURNEY_FOX",false))
	# The other body is enlarged on real dry ground before it swims.
	# Its feet can reach the mouth but its actual height exceeds the
	# authored opening at the itinerary's selected depth.
	assert(turtle.set_parameter("size",1.4) and turtle.group_height()>30.)
	grant("QA_JOURNEY_TURTLE",turtle)
	assert(turtle.set_parameter("behavior_mode","WANDER") and turtle.set_parameter("luna_relation","NEUTRAL") and turtle.set_parameter("ai_enabled",true))
	for i in hz*20:
		await physics_frame
		assert(turtle.location_id==A)
		if int(Route.state(turtle).get("leg",-1))==3:break
	print("JOURNEY oversized ",at(turtle)," ",Route.state(turtle)," ",turtle.group_height())
	assert(Route.state(turtle).leg==3)
	await frames(.5)
	assert(turtle.location_id==A and Route.state(turtle).leg==3)
	assert(turtle.set_parameter("size",.8))
	# Player is on a different region throughout the real hour.
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.4)
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	f._rng.seed=372
	w.utility_artifacts.time_direction="FORWARD"
	tap(KEY_E)
	assert(f.active())
	var fox_dry:=false
	var fox_return:=false
	var turtle_out:=false
	var turtle_return:=false
	var last_fox:=fox.location_id
	var last_turtle:=turtle.location_id
	for i in 4000:
		await physics_frame
		if fox.location_id!=last_fox:
			print("JOURNEY fox crossing ",last_fox," -> ",fox.location_id," ",at(fox)," ",Route.state(fox))
			assert(Route.journey_step(fox,w.spatial.population[FOX]).location==fox.location_id)
			last_fox=fox.location_id
		if turtle.location_id!=last_turtle:
			print("JOURNEY turtle crossing ",last_turtle," -> ",turtle.location_id," ",at(turtle)," ",Route.state(turtle))
			assert(Route.journey_step(turtle,w.spatial.population[TURTLE]).location==turtle.location_id)
			last_turtle=turtle.location_id
		if fox.location_id==B and fox.motion.grounded and fox._current_water()==null and fox.position.x>6860.:fox_dry=true
		if fox.location_id==A:fox_return=true
		if turtle.location_id==B:turtle_out=true
		if turtle_out and turtle.location_id==A:turtle_return=true
		if not f.active():break
	print("JOURNEY FORWARD ",f.last_result," dry ",fox_dry," return ",fox_return," turtle ",turtle_out," ",turtle_return," fox ",at(fox)," ",Route.state(fox)," ",fox.get_meta(Shore.CACHE,{})," turtle ",at(turtle)," ",Route.state(turtle)," ",turtle.get_meta(Shore.CACHE,{}))
	assert(not f.active() and f.last_result=="COMPLETED" and fox_dry and fox_return and turtle_out and turtle_return)
	assert(w.actor.location_id==original_location)
	var choice:Dictionary=w.world_history.selection()
	assert(not choice.is_empty())
	w.utility_artifacts.time_direction="REWIND"
	var old_scene:=current_scene
	assert(w.request_history_jump())
	for i in 12:
		await process_frame
		if current_scene!=old_scene:break
	assert(current_scene!=old_scene)
	w=current_scene.world
	for id:String in [FOX,TURTLE]:
		var b:Body=w.entities.get_entity(id)
		var prior:Dictionary=row(id,choice.state)
		assert(b.can_swim() and b.location_id==prior.location_id and at(b).distance_to(Vector3(prior.position[0],prior.position[1],prior.motion.elevation))<8.)
		assert(Route.state(b).leg==int(prior.authored_walk_state.leg))
	print("PASS F6 authored submerged itinerary, two physical bodies, both directions, save, pause, real FORWARD and REWIND ",hz," ",root.size)
	quit()
