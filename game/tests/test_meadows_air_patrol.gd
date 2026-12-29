extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Drive=preload("res://scripts/meadows/meadow_volume_drive.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Fixture="res://tests/fixtures/meadow_air_patrol_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const FOX="LEVEL_FLIGHT_FOX"
const TURTLE="LEVEL_FLIGHT_TURTLE"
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
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"FLY","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
func verify(body:Body,old:Vector3):
	assert(at(body).distance_to(old)<35.,str([old,at(body)]))
	assert(body.location_id==Third and body.fits_motion_walls_at(body.position,body.motion.elevation),str(at(body)))
func authoring():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	assert(space.population[FOX].air_route.size()==3 and space.population[FOX].walk_route.is_empty())
	var base:=space.regions.duplicate(true)
	for kind in ["under_floor","inside_wall","outside","dry_only","water","conflict","duplicate"]:
		var corrupt:Dictionary=data.duplicate(true)
		var d:Dictionary=corrupt.locations.back().entities[0]
		match kind:
			"under_floor":d.air_patrol[0]=[5040,565,-25]
			"inside_wall":d.air_patrol[0]=[5240,565,35]
			"outside":d.air_patrol[0]=[1000,100,100]
			"dry_only":d.air_patrol=[[5040,600,0],[5100,600,0]]
			"water":d.air_patrol[0]=[5590,580,6]
			"conflict":d.swim_patrol=[[5040,565,-10],[5440,565,0]]
			"duplicate":d.air_patrol[1]=d.air_patrol[0]
		assert(router.import_catalog(corrupt),kind)
		assert(not space.import_catalog(corrupt,router) and space.regions==base,kind)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	authoring()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://air_patrol_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	assert(is_instance_valid(fox) and is_instance_valid(turtle),w.spatial.last_error)
	assert(not fox.can_fly() and not turtle.can_fly() and Route.state(fox).is_empty() and Route.state(turtle).is_empty())
	assert(fox.set_parameter("ai_enabled",false) and turtle.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("speed",1.3) and turtle.set_parameter("speed",1.3))
	grant("QA_PATROL_FOX_WING",fox)
	grant("QA_PATROL_TURTLE_WING",turtle)
	for body:Body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","WANDER") and body.set_parameter("luna_relation","NEUTRAL") and body.set_parameter("ai_enabled",true))
	var first:=false
	var turtle_top:=false
	for i in hz*20:
		var old:=at(fox)
		var old_t:=at(turtle)
		await physics_frame
		verify(fox,old)
		verify(turtle,old_t)
		if fox.position.x>5220. and fox.motion.elevation>92.:first=true
		if turtle.motion.elevation>90. and turtle.position.distance_to(Vector2(5460,400))<12.:turtle_top=true
		if first and turtle_top:break
	print("AIR first ",first," ",at(fox)," ",Route.state(fox)," ",fox.get_meta(Drive.CACHE,{})," turtle ",turtle_top," ",at(turtle)," ",Route.state(turtle)," ",turtle.get_meta(Drive.CACHE,{}))
	assert(first and turtle_top)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.save_meadow_profile())
	var bad:Dictionary=saved.duplicate(true)
	row(FOX,bad).authored_walk_state.leg=99
	assert(not w.restore_meadow_profile(bad))
	assert(w.restore_meadow_profile(saved))
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	for body:Body in [fox,turtle]:
		var old:Dictionary=row(body.entity_id,saved)
		assert(body.can_fly() and Route.state(body).leg==int(old.authored_walk_state.leg))
		assert(at(body).distance_to(Vector3(old.position[0],old.position[1],old.motion.elevation))<.1)
	# Pausing the actual world freezes height and the durable leg/rest.
	var before_pause:Array=[at(fox),at(turtle),Route.state(fox).duplicate(true),Route.state(turtle).duplicate(true)]
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.35)
	assert(before_pause==[at(fox),at(turtle),Route.state(fox),Route.state(turtle)])
	assert(w.world_clock.set_pace_scale(1.))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_PATROL_FOX_WING",true))
	await frames(.8)
	assert(not fox.can_fly() and not fox.has_meta(Route.AIR_EXACT) and not fox.has_meta(Drive.CACHE) and not fox.thrust_requested)
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_PATROL_FOX_WING",false))
	# A lawful but too-heavy gravity edit prevents real wing lift;
	# it cannot be bypassed by the authored destination.
	assert(fox.set_parameter("gravity_scale",2.))
	await frames(.25)
	assert(not fox.has_meta(Route.AIR_EXACT) and not fox.has_meta(Drive.CACHE) and not fox.thrust_requested)
	assert(fox.set_parameter("gravity_scale",1.))
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.4)
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	f._rng.seed=372
	w.utility_artifacts.time_direction="FORWARD"
	tap(KEY_E)
	assert(f.active())
	var fox_landing:=false
	var turtle_landing:=false
	var fox_return:=false
	for i in 4000:
		await physics_frame
		if fox.motion.grounded and fox.position.distance_to(Vector2(5440,565))<8. and absf(fox.motion.elevation)<.1:fox_landing=true
		if turtle.motion.grounded and turtle.position.distance_to(Vector2(5580,470))<8. and absf(turtle.motion.elevation)<.1:turtle_landing=true
		if fox_landing and fox.motion.grounded and fox.position.distance_to(Vector2(5040,565))<8.:fox_return=true
		if not f.active():break
	print("AIR FORWARD ",f.last_result," landings ",fox_landing," ",turtle_landing," return ",fox_return," fox ",at(fox)," ",Route.state(fox)," ",fox.get_meta(Drive.CACHE,{})," turtle ",at(turtle)," ",Route.state(turtle))
	assert(not f.active() and f.last_result=="COMPLETED" and fox_landing and turtle_landing and fox_return)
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
		var body:Body=w.entities.get_entity(id)
		var prior:Dictionary=row(id,choice.state)
		assert(body.can_fly() and at(body).distance_to(Vector3(prior.position[0],prior.position[1],prior.motion.elevation))<8.)
		assert(Route.state(body).leg==int(prior.authored_walk_state.leg))
	# Ordinary player control takes priority over authoring. No hidden
	# movement or grant after the controller leaves WANDER.
	fox=w.entities.get_entity(FOX)
	var leg:int=Route.state(fox).leg
	assert(fox.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("control_source","PLAYER"))
	await frames(.25)
	assert(not fox.has_meta(Route.AIR_EXACT) and not fox.has_meta(Drive.CACHE) and not fox.thrust_requested and Route.state(fox).leg==leg)
	assert(fox.set_parameter("control_source","NONE") and fox.set_parameter("ai_enabled",true))
	await frames(.2)
	assert(fox.has_meta(Route.AIR_EXACT) and Route.state(fox).leg==leg)
	print("PASS F6 authored air patrol: two bodies, physical altitude, landing, module removal, save and full time travel ",hz," ",root.size)
	quit()
