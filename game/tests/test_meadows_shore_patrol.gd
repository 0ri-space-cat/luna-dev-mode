extends SceneTree
# Explicit XYZ patrol, same physical mixed route, no automatic module.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Shore=preload("res://scripts/meadows/meadow_shore_drive.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Fixture="res://tests/fixtures/meadow_amphibious_patrol_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const ID="LEVEL_SWIM_FOX"
const First:=Rect2(5190,420,260,180)
const Second:=Rect2(5498,332,136,112)
var hz:=60
var host:Node
var w:Node

func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func at(body:Body)->Vector3:return Vector3(body.position.x,body.position.y,body.motion.elevation)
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
func verify(body:Body,old:Vector3):
	assert(at(body).distance_to(old)<35.,str([old,at(body)]))
	assert(body.location_id==Third and body.fits_motion_walls_at(body.position,body.motion.elevation))
	if body.motion.elevation<-.02:assert(First.has_point(body.position) or Second.has_point(body.position))
func basin(body:Body,rect:Rect2)->bool:
	return rect.has_point(body.position) and body.motion.elevation<-4. and body._current_water()!=null
func authoring():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	assert(space.population[ID].swim_route.size()==4 and space.population[ID].walk_route.is_empty())
	var base:=space.regions.duplicate(true)
	for kind in ["under_dry_floor","below_bed","outside","dry_only","conflict","duplicate"]:
		var corrupt:Dictionary=data.duplicate(true)
		var d:Dictionary=corrupt.locations.back().entities[0]
		match kind:
			"under_dry_floor":d.swim_patrol[0]=[5145,490,-35]
			"below_bed":d.swim_patrol[0]=[5300,520,-79]
			"outside":d.swim_patrol[0]=[1000,100,-25]
			"dry_only":d.swim_patrol=[[5145,490,0],[5500,480,0]]
			"conflict":d.patrol=[[5145,490,0]]
			"duplicate":d.swim_patrol[1]=d.swim_patrol[0]
		assert(router.import_catalog(corrupt),kind)
		assert(not space.import_catalog(corrupt,router) and space.regions==base,kind)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	authoring()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://shore_patrol_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var fox:Body=w.entities.get_entity(ID)
	assert(is_instance_valid(fox),w.spatial.last_error)
	assert(not fox.can_swim() and Route.state(fox).is_empty())
	var turtle:Body=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	assert(turtle.set_parameter("ai_enabled",false))
	# A route does not create its own ability; only real bank transfer
	# makes this resident able to follow its authored path.
	assert(fox.set_parameter("ai_enabled",false))
	assert(Travel._place(w,fox,Vector2(5105,535),0.,Third))
	assert(fox.set_parameter("speed",1.3))
	grant("QA_PATROL_SWIM",fox)
	assert(fox.set_parameter("behavior_mode","WANDER") and fox.set_parameter("luna_relation","NEUTRAL") and fox.set_parameter("ai_enabled",true))
	var first:=false
	for i in hz*12:
		var old:=at(fox)
		await physics_frame
		verify(fox,old)
		if basin(fox,First) and fox.motion.elevation<-28.:
			first=true
			break
	print("PATROL first ",at(fox)," state ",Route.state(fox)," path ",fox.get_meta(Shore.CACHE,{}).get("path",[]))
	assert(first and Route.state(fox).leg==1)
	# Exact real depth and the leg/rest must survive restoration. The
	# path is deliberately NOT part of the save, so it is rebuilt.
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.save_meadow_profile())
	assert(w.restore_meadow_profile(saved))
	fox=w.entities.get_entity(ID)
	assert(fox.can_swim() and Route.state(fox).leg==int(row(ID,saved).authored_walk_state.leg))
	assert(at(fox).distance_to(Vector3(row(ID,saved).position[0],row(ID,saved).position[1],row(ID,saved).motion.elevation))<.1)
	# Interruption by removing the module while the resident is in the
	# first basin, then real re-embedding resumes its same saved leg.
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_PATROL_SWIM",true))
	await frames(.6)
	assert(not fox.can_swim() and First.has_point(fox.position) and not fox.has_meta(Shore.CACHE) and not fox.has_meta(Shore.EXACT))
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_PATROL_SWIM",false))
	# Actual full FORWARD on the ordinary world clock, with the player
	# absent on a different screen. The resident must leave the first
	# basin, walk on a real intermediate bank and reach the second.
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.4)
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	f._rng.seed=372
	w.utility_artifacts.time_direction="FORWARD"
	tap(KEY_Q)
	assert(f.active())
	var saw_dry:=false
	var saw_second:=false
	var departed:=false
	for i in 4000:
		await physics_frame
		if fox.motion.grounded and fox._current_water()==null and not First.has_point(fox.position) and not Second.has_point(fox.position):saw_dry=true
		if not basin(fox,First):departed=true
		if basin(fox,Second):saw_second=true
		if not f.active():break
	print("SHORE planner before rewind max usec ",w.volume_drive.shore.max_plan_usec," from ",w.volume_drive.shore.max_plan_from," to ",w.volume_drive.shore.max_plan_goal," plans ",w.volume_drive.shore.plan_count)
	print("PATROL FORWARD ",f.last_result," dry ",saw_dry," second ",saw_second," state ",Route.state(fox)," at ",at(fox))
	assert(not f.active() and f.last_result=="COMPLETED" and departed and saw_dry and saw_second)
	var history=w.world_history
	var choice:Dictionary=history.selection()
	assert(not choice.is_empty())
	var prior:Dictionary=row(ID,choice.state)
	w.utility_artifacts.time_direction="REWIND"
	var old_scene:=current_scene
	assert(w.request_history_jump())
	for i in 12:
		await process_frame
		if current_scene!=old_scene:break
	assert(current_scene!=old_scene)
	w=current_scene.world
	fox=w.entities.get_entity(ID)
	print("PATROL REWIND expected ",prior.position," ",prior.motion.elevation," leg ",prior.authored_walk_state," got ",at(fox)," ",Route.state(fox))
	assert(fox.can_swim() and not Route.state(fox).is_empty())
	# Inspect the actual committed replacement immediately, before the
	# restored 4x world has time to walk several dozen more units.
	assert(at(fox).distance_to(Vector3(prior.position[0],prior.position[1],prior.motion.elevation))<8.)
	assert(Route.state(fox).leg==int(prior.authored_walk_state.leg))
	assert(w.world_clock.set_pace_scale(1.))
	for i in hz*12:
		await physics_frame
		if fox._current_water()!=null and float(Route.state(fox).get("rest",0.))>0.:break
	assert(fox._current_water()!=null and float(Route.state(fox).get("rest",0.))>0.)
	bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_PATROL_SWIM",true))
	await frames(.15)
	assert(not fox.has_meta(Shore.EXACT) and not fox.has_meta(Shore.CACHE) and is_zero_approx(fox.swim_intent) and not fox.thrust_requested)
	print("SHORE planner max usec ",w.volume_drive.shore.max_plan_usec," from ",w.volume_drive.shore.max_plan_from," to ",w.volume_drive.shore.max_plan_goal," plans ",w.volume_drive.shore.plan_count)
	print("PASS F6 authored amphibious patrol: no free SWIM, save/restore, removal, real FORWARD and REWIND ",hz," ",root.size)
	quit()
