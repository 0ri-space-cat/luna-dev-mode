extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Nav=preload("res://scripts/meadows/meadow_volume_navigation.gd")
const Drive=preload("res://scripts/meadows/meadow_volume_drive.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const FOX="LEVEL_SWIM_FOX"
const TURTLE="LEVEL_SWIM_TURTLE"
const Basin:=Rect2(5190,420,260,180)
var hz:=60
var host:Node
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func press(code:Key):
	key(code,true);key(code,false)
func mouse(point:Vector2,button:MouseButton,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
func place(body:Body,p:Vector2):
	assert(Travel._place(w,body,p,0.,Third))
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func grant(token:String,body:Body=null):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	if body!=null:
		assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
		assert(body.can_swim())
func behavior(body:Body,mode:String):
	assert(body.set_parameter("behavior_mode",mode) and body.set_parameter("target_group","LUNA") and body.set_parameter("sense_range",6.) and body.set_parameter("follow_distance",1.0) and body.set_parameter("ai_enabled",true))
func within(body:Body)->bool:
	return Basin.has_point(body.position) and body.fits_motion_walls_at(body.position,body.motion.elevation) and body.motion.elevation>=-62.01 and body.motion.elevation<=4.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://swim_routes_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	w._fox.set_parameter("ai_enabled",false)
	assert(Travel.move_to_address(w,w.actor,Third,"entry"))
	grant("QA_FOX_SWIM",fox)
	grant("QA_TURTLE_SWIM",turtle)
	grant("QA_PLAYER_SWIM")
	var stamp=w.utility_artifacts.reality_stamp
	assert(stamp.load_template("QA_PLAYER_SWIM"))
	assert(w.hud.activate_tool("stamp"))
	place(w.actor,Vector2(5145,505))
	place(fox,Vector2(5150,455))
	place(turtle,Vector2(5492,550))
	w.cam.position_smoothing_enabled=false
	await frames(.25)
	var point:Vector2=w._hack_pick_rect(w.actor).get_center()
	mouse(point,MOUSE_BUTTON_RIGHT,true)
	w._step_self_hack(3.21)
	mouse(point,MOUSE_BUTTON_RIGHT,false)
	assert(w.actor.can_swim())
	# Actual impulses enter from opposite banks, no direct submerged placement.
	assert(fox.apply_impulse(Vector2(170,0)*fox._total_mass()))
	assert(turtle.apply_impulse(Vector2(-170,0)*turtle._total_mass()))
	# The real player dives into the same basin under held normal controls.
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*7:
		await physics_frame
		if w.actor.position.x>5320. and w.actor.motion.grounded and w.actor.motion.elevation<-30.:break
	w.set_test_input(Vector2.ZERO)
	key(KEY_SHIFT,false)
	await frames(.5)
	print("SWIM setup Luna ",Route.at(w.actor)," fox ",Route.at(fox)," turtle ",Route.at(turtle))
	assert(within(w.actor) and within(fox) and within(turtle) and w.actor.motion.grounded)
	var n:=Nav.new()
	assert(n.setup(w,fox,"SWIM"))
	assert(n.clear_leg(Vector3(5260,460,-50),Vector3(5350,460,-50)))
	assert(not n.clear_leg(Vector3(5260,460,-50),Vector3(5480,460,-50)))
	assert(not n.clear_leg(Vector3(5260,460,-50),Vector3(5260,460,-70)))
	assert(not n.clear_leg(Vector3(5260,460,-50),Vector3(5260,460,12)))
	var f0:=Route.at(fox)
	var t0:=Route.at(turtle)
	behavior(fox,"CHASE")
	behavior(turtle,"FOLLOW")
	# Actual player rises and moves while the two swimmers follow at their
	# own speeds. Caches derive paths from the live target at each update.
	key(KEY_SPACE,true)
	for i in hz*3:
		await physics_frame
		if w.actor.motion.elevation>-22.:break
	key(KEY_SPACE,false)
	var peak_fox:float=-62.
	var peak_turtle:float=-62.
	var max_fox:=0.
	var max_turtle:=0.
	for i in hz*7:
		var f_prev:=Route.at(fox)
		var t_prev:=Route.at(turtle)
		await physics_frame
		assert(within(fox) and within(turtle),str([Route.at(fox),Route.at(turtle)]))
		assert(Route.at(fox).distance_to(f_prev)<20. and Route.at(turtle).distance_to(t_prev)<20.)
		peak_fox=maxf(peak_fox,fox.motion.elevation)
		peak_turtle=maxf(peak_turtle,turtle.motion.elevation)
		max_fox=maxf(max_fox,Route.at(fox).distance_to(f0))
		max_turtle=maxf(max_turtle,Route.at(turtle).distance_to(t0))
	print("SWIM movers ",f0," -> ",Route.at(fox)," / ",t0," -> ",Route.at(turtle)," peaks ",peak_fox," / ",peak_turtle," target ",Route.at(w.actor))
	assert(max_fox>28. and max_turtle>20. and peak_fox>-40. and peak_turtle>-40.)
	assert(fox.brain.last_target_id==w.actor.entity_id and turtle.brain.last_target_id==w.actor.entity_id)
	assert(fox.get_meta(Drive.CACHE,{}).get("medium")=="SWIM" and turtle.get_meta(Drive.CACHE,{}).get("medium")=="SWIM")
	# Freeze at actual positions; resume, then preserve profile and real
	# underwater state. No hidden air pocket or alternate scene.
	assert(w.world_clock.set_pace_scale(0.))
	var paused:=Route.at(fox)
	await frames(.35)
	assert(Route.at(fox)==paused)
	assert(w.world_clock.set_pace_scale(1.))
	var before:=Route.at(fox)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	fox=w.entities.get_entity(FOX)
	turtle=w.entities.get_entity(TURTLE)
	assert(Route.at(fox).distance_to(before)<.1 and fox.can_swim() and turtle.can_swim())
	await frames(.5)
	# Water module loss stops active strokes and returns to real bed.
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,fox.entity_id,"QA_FOX_SWIM",true))
	assert(not fox.can_swim())
	await frames(2.)
	assert(fox.motion.grounded and is_equal_approx(fox.motion.elevation,-62.) and fox.swim_intent==0. and not fox.has_meta(Drive.CACHE))
	# Water fear is also spatial, not grounded-only. Same contained volume
	# and ordinary collision remain authoritative.
	behavior(turtle,"FLEE")
	var flee_start:=Route.at(turtle)
	await frames(3.)
	assert(within(turtle) and Route.at(turtle).distance_to(flee_start)>20.)
	# Let Luna settle on the actual bed (no oxygen rule is invented).
	key(KEY_SHIFT,true)
	await frames(1.)
	key(KEY_SHIFT,false)
	assert(w.actor.motion.grounded and w.actor.motion.elevation==-62.)
	# Time Button remains ordinary F6, with a genuine swimming entity
	# sampled by the common history; no bespoke save fields for its route.
	behavior(turtle,"FOLLOW")
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.4)
	var clock_before:float=w.world_history.now
	var t_before:=Route.at(turtle)
	var toward:=turtle.position.direction_to(Basin.get_center())
	if toward.is_zero_approx():toward=Vector2.LEFT
	assert(turtle.apply_impulse(toward*140.*turtle._total_mass()))
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	w.utility_artifacts.time_direction="FORWARD"
	press(KEY_Q)
	assert(f.active())
	var moved:=false
	for i in 4000:
		await physics_frame
		if Route.at(turtle).distance_to(t_before)>10.:moved=true
		if not f.active():break
	print("SWIM FORWARD ",f.last_result," elapsed ",f.elapsed_world," delta ",w.world_history.now-clock_before," moved ",moved," start ",t_before," finish ",Route.at(turtle))
	assert(moved and f.last_result=="COMPLETED" and absf(w.world_history.now-clock_before-60.)<.1)
	var choice:Dictionary=w.world_history.selection()
	assert(not choice.is_empty())
	var snap:Dictionary={}
	for row:Dictionary in choice.state.world.entities:
		if row.id==TURTLE:snap=row
	assert(not snap.is_empty() and float(snap.motion.elevation)<0.)
	var expected:=Vector3(snap.position[0],snap.position[1],snap.motion.elevation)
	var branch:int=w.world_history.branch
	w.utility_artifacts.time_direction="REWIND"
	press(KEY_Q)
	for i in 12:
		if current_scene!=host:break
		await process_frame
	assert(current_scene!=host)
	host=current_scene
	w=host.world
	turtle=w.entities.get_entity(TURTLE)
	print("SWIM REWIND ",expected," got ",Route.at(turtle)," branch ",w.world_history.branch)
	assert(w.world_history.branch==branch+1 and Route.at(turtle).distance_to(expected)<4. and turtle.can_swim())
	print("PASS F6 SWIM ROUTES: two forms, real water thrust, changing target, fear, extraction, STOP, profile and FORWARD/REWIND ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
