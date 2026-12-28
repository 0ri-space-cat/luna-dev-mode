extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Nav=preload("res://scripts/meadows/meadow_volume_navigation.gd")
const Drive=preload("res://scripts/meadows/meadow_volume_drive.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Fixture="res://tests/fixtures/meadow_flight_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const FOX="LEVEL_FLIGHT_FOX"
const TURTLE="LEVEL_FLIGHT_TURTLE"
var hz:=60
var host:Node
var w:Node
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(body:Body,p:Vector2,h:=0.):
	assert(Travel._place(w,body,p,h,Third))
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.thrust_requested=false
	if body.has_meta(Drive.CACHE):body.remove_meta(Drive.CACHE)
func grant(body:Body,instance:String):
	assert(body.record.set_component("ABILITY_SET",{"instances":{instance:{"ability_id":"FLY","enabled":true,"protected":false}}}))
	assert(body.can_fly())
func behavior(body:Body,mode:String):
	assert(body.set_parameter("behavior_mode",mode))
	assert(body.set_parameter("target_group","LUNA"))
	assert(body.set_parameter("sense_range",12.))
	assert(body.set_parameter("follow_distance",1.0))
	assert(body.set_parameter("control_source","NONE"))
	assert(body.set_parameter("ai_enabled",true))
func press(key:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=key
		e.physical_keycode=key
		e.pressed=down
		w._input(e)
func verify_native(body:Body,prior:Vector3):
	var at:=Route.at(body)
	assert(at.distance_to(prior)<30.,"no teleport: "+str([prior,at]))
	assert(body.location_id==Third)
	assert(body.fits_motion_walls_at(body.position,body.motion.elevation),"physical overlap: "+str(at))
func flight_trace(body:Body,seconds:float,end:Callable)->Dictionary:
	var highest:=body.motion.elevation
	var from:=Route.at(body)
	var crossed:=false
	var min_distance:=INF
	for i in ceili(seconds*hz):
		var previous:=Route.at(body)
		await physics_frame
		verify_native(body,previous)
		highest=maxf(highest,body.motion.elevation)
		min_distance=minf(min_distance,body.position.distance_to(w.actor.position))
		if body.position.x>5290.:crossed=true
		if end.call():return {"ok":true,"highest":highest,"crossed":crossed,"from":from,"at":Route.at(body),"min_distance":min_distance}
	print("FLIGHT stalled ",body.entity_id," at ",Route.at(body)," max ",highest," cache ",body.get_meta(Drive.CACHE,{})," target ",body.brain.last_target_id," thrust ",body.thrust_requested)
	return {"ok":false,"highest":highest,"crossed":crossed,"from":from,"at":Route.at(body),"min_distance":min_distance}
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://flight_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var fox:Body=w.entities.get_entity(FOX)
	var turtle:Body=w.entities.get_entity(TURTLE)
	assert(is_instance_valid(fox) and is_instance_valid(turtle))
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	w._fox.set_parameter("ai_enabled",false)
	assert(Travel.move_to_address(w,w.actor,Third,"entry"))
	place(w.actor,Vector2(5440,555))
	place(fox,Vector2(5040,565))
	# Ordinary non-flyer cannot cross the thick terrace with no staircase.
	behavior(fox,"CHASE")
	await frames(1.7)
	assert(fox.motion.grounded and fox.position.x<5190.)
	# Real FLY from a test module grant; same physical ability already
	# routed through scanner, bank and stamp by the existing F6 tests.
	place(fox,Vector2(5040,565))
	grant(fox,"QA_FOX_WING")
	# A real gravity edit can make the existing lift insufficient; do
	# not invent motion from the navigation target to compensate for it.
	assert(fox.set_parameter("gravity_scale",2.))
	await frames(1.0)
	assert(fox.motion.grounded and not fox.thrust_requested and not fox.has_meta(Drive.CACHE))
	assert(fox.set_parameter("gravity_scale",1.))
	place(fox,Vector2(5040,565))
	var n:=Nav.new()
	assert(n.setup(w,fox))
	assert(not n.clear_leg(Vector3(5040,565,10),Vector3(5440,565,10)))
	assert(n.clear_leg(Vector3(5040,565,104),Vector3(5440,565,104)))
	# One-way platform permits ascent but intercepts descent. A route
	# to dry ground below it must round its real edge, not phase through.
	assert(n.clear_leg(Vector3(5680,410,10),Vector3(5680,410,92)))
	assert(not n.clear_leg(Vector3(5680,410,92),Vector3(5680,410,10)))
	var plan_start:=Time.get_ticks_usec()
	var behind:=n.plan(Vector3(5680,410,92),Vector3(5680,410,10))
	print("FLIGHT one-way descent ",behind," time ms ",(Time.get_ticks_usec()-plan_start)/1000.)
	assert(behind.size()>=3 and behind.any(func(v):return not Rect2(5630,365,130,100).has_point(Nav.xy(v))))
	assert(n.plan(Route.at(fox),Vector3(5220,530,50)).is_empty())
	assert(not n.clear_leg(Vector3(5510,580,10),Vector3(5680,580,10)))
	assert(n.clear_leg(Vector3(5510,580,29),Vector3(5680,580,29)))
	var p:=n.plan(Route.at(fox),Vector3(5400,565,10))
	print("FLIGHT basic graph ",p)
	assert(p.size()>=3 and p.any(func(v):return v.z>90.))
	var story:=await flight_trace(fox,14.,func():return fox.position.x>5330. and fox.position.distance_to(w.actor.position)<90. and fox.motion.elevation<30.)
	print("FLIGHT fox ",story)
	assert(story.ok and story.highest>90. and story.crossed)
	assert(fox.brain.last_target_id==w.actor.entity_id)
	await frames(.06)
	assert(w._visual_for_target(FOX).pose=="flight","stable existing airborne cel")
	for i in 12:
		await process_frame
		assert(w._visual_for_target(FOX).pose=="flight")
	await frames(1.5)
	var min_hover:=fox.motion.elevation
	var max_hover:=min_hover
	var hover_point:=fox.position
	for i in hz:
		await physics_frame
		min_hover=minf(min_hover,fox.motion.elevation)
		max_hover=maxf(max_hover,fox.motion.elevation)
	print("FLIGHT stable hover ",min_hover,"–",max_hover," drift ",fox.position.distance_to(hover_point))
	assert(min_hover>4. and max_hover-min_hover<4. and fox.position.distance_to(hover_point)<4.)
	# Live target relocation is not a stale route or a programmed teleport.
	place(w.actor,Vector2(5500,520))
	assert(fox.set_parameter("behavior_mode","WANDER"))
	fox.set_relation_cards({"LUNA":"HOSTILE"})
	assert((await flight_trace(fox,9.,func():return fox.position.distance_to(w.actor.position)<80.)).ok)
	assert(fox.brain.last_resolved_mode=="CHASE")
	fox.set_relation_cards({"LUNA":"NEUTRAL"})
	fox.set_parameter("ai_enabled",false)
	await frames(.8)
	assert(fox.motion.grounded and not fox.thrust_requested)
	# A second different body starts UNDER a real solid slab. It cannot
	# ascend through the ceiling to Luna directly on the roof. The shared
	# flight planner has to leave the slab footprint, gain height, return.
	place(w.actor,Vector2(5460,400),72.)
	place(turtle,Vector2(5470,405))
	grant(turtle,"QA_TURTLE_WING")
	var graph:=Nav.new()
	assert(graph.setup(w,turtle))
	assert(not graph.clear_leg(Vector3(5470,405,0),Vector3(5470,405,90)))
	plan_start=Time.get_ticks_usec()
	var route:=graph.plan(Route.at(turtle),Vector3(5420,400,82))
	print("FLIGHT pocket route ",route," expanded ",graph.expanded," time ms ",(Time.get_ticks_usec()-plan_start)/1000.)
	assert(route.size()>=3 and graph.expanded>0)
	behavior(turtle,"FOLLOW")
	var leave_slab:=false
	var reached_roof:=false
	var highest:=0.
	for i in hz*22:
		var previous:=Route.at(turtle)
		await physics_frame
		verify_native(turtle,previous)
		highest=maxf(highest,turtle.motion.elevation)
		if not Rect2(5370,350,170,120).grow(turtle.foot_radius()).has_point(turtle.position):leave_slab=true
		if turtle.motion.elevation>74. and turtle.position.distance_to(w.actor.position)<90.:
			reached_roof=true
			break
	print("FLIGHT turtle leave ",leave_slab," reached ",reached_roof," h ",highest," at ",Route.at(turtle)," cache ",turtle.get_meta(Drive.CACHE,{}))
	assert(leave_slab and reached_roof and highest>=74.)
	await frames(.06)
	assert(w._visual_for_target(TURTLE).pose=="flight")
	# Actual STOP and exact airborne profile keep lift and body identity.
	assert(w.world_clock.set_pace_scale(0.))
	var frozen:=Route.at(turtle)
	await frames(.4)
	assert(Route.at(turtle)==frozen)
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.05)
	assert(not turtle.motion.grounded)
	var at:=Route.at(turtle)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	turtle=w.entities.get_entity(TURTLE)
	fox=w.entities.get_entity(FOX)
	assert(Route.at(turtle).distance_to(at)<.1 and turtle.can_fly() and turtle.get_parameter("behavior_mode")=="FOLLOW")
	await frames(.7)
	assert(turtle.brain.last_target_id==w.actor.entity_id and turtle.motion.elevation>60.)
	# Removing the unique module cancels flight rather than preserving
	# artificial hover. With no FLY the normal falling solver lands it.
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{}}))
	assert(not turtle.can_fly())
	await frames(1.3)
	assert(not turtle.thrust_requested and turtle.motion.grounded)
	# Player possession must cancel derived autonomy without taking over
	# manually requested thrust or changing the current character.
	grant(turtle,"QA_TURTLE_WING")
	assert(turtle.set_parameter("ai_enabled",false))
	assert(turtle.set_parameter("control_source","PLAYER"))
	await frames(.4)
	assert(not turtle.thrust_requested and turtle.direction==Vector2.ZERO and not turtle.has_meta(Drive.CACHE))
	assert(turtle.set_parameter("control_source","NONE"))
	assert(turtle.set_parameter("ai_enabled",true))
	# Airborne fear is a real direction, not a return-to-ground requirement.
	place(turtle,Vector2(5480,400),72.)
	behavior(turtle,"FLEE")
	var initial:=Route.at(turtle).distance_to(Route.at(w.actor))
	var flee:=await flight_trace(turtle,10.,func():return Route.at(turtle).distance_to(Route.at(w.actor))>initial+95.)
	print("FLIGHT flee ",flee)
	assert(flee.ok)
	# Flight from a one-way deck to a target directly underneath cannot
	# dive through the deck. It must physically fly around the footprint.
	turtle.set_parameter("ai_enabled",false)
	place(w.actor,Vector2(5680,410))
	place(fox,Vector2(5680,410),54.)
	behavior(fox,"CHASE")
	var around:=false
	var below:=false
	for i in hz*15:
		var previous:=Route.at(fox)
		await physics_frame
		verify_native(fox,previous)
		if not Rect2(5630,365,130,100).has_point(fox.position):around=true
		if fox.motion.elevation<30. and fox.position.distance_to(w.actor.position)<70.:
			below=true
			break
	print("FLIGHT real deck descent ",around," / ",below," at ",Route.at(fox))
	assert(around and below)
	fox.set_parameter("ai_enabled",false)
	await frames(.8)
	# Actual history is the common profile, including airborne fauna,
	# module and its true position (no fabricated flight result).
	place(turtle,Vector2(5470,405))
	place(w.actor,Vector2(5460,400),72.)
	behavior(turtle,"FOLLOW")
	await frames(1.0)
	assert(not turtle.motion.grounded)
	assert(w.world_clock.set_pace_scale(4.))
	await frames(.3)
	var before:=Route.at(turtle)
	# A second physical flyer shares the same world planning budget.
	place(fox,Vector2(5040,565))
	behavior(fox,"CHASE")
	var fox_before:=Route.at(fox)
	var fox_moved:=false
	var clock_before:float=w.world_history.now
	assert(w.hud.activate_tool("time-button"))
	var f=w.utility_artifacts.time_forward
	f.qa_disable_episodes=true
	f._rng.seed=372
	w.utility_artifacts.time_direction="FORWARD"
	press(KEY_Q)
	assert(f.active())
	var moved:=false
	for i in 4000:
		await physics_frame
		if Route.at(turtle).distance_to(before)>20.:moved=true
		if Route.at(fox).distance_to(fox_before)>20.:fox_moved=true
		if not f.active():break
	print("FLIGHT FORWARD ",f.last_result," elapsed ",f.elapsed_world," moved ",moved," before ",before," after ",Route.at(turtle))
	assert(moved and fox_moved and f.last_result=="COMPLETED" and absf(w.world_history.now-clock_before-60.)<.1)
	var choice:Dictionary=w.world_history.selection()
	assert(not choice.is_empty())
	var snapshot:Dictionary={}
	for row:Dictionary in choice.state.world.entities:
		if row.id==TURTLE:snapshot=row
	assert(not snapshot.is_empty() and not snapshot.motion.grounded,"real checkpoint sampled airborne turtle")
	var saved_position:=Vector3(snapshot.position[0],snapshot.position[1],snapshot.motion.elevation)
	var branch:int=w.world_history.branch
	w.utility_artifacts.time_direction="REWIND"
	press(KEY_Q)
	for i in 12:
		if current_scene!=host:break
		await process_frame
	assert(current_scene!=host,"genuine historical branch")
	host=current_scene
	w=host.world
	turtle=w.entities.get_entity(TURTLE)
	print("FLIGHT REWIND expected ",saved_position," actual ",Route.at(turtle)," branch ",w.world_history.branch)
	assert(w.world_history.branch==branch+1 and turtle.can_fly() and turtle.get_parameter("behavior_mode")=="FOLLOW" and Route.at(turtle).distance_to(saved_position)<3. and not turtle.motion.grounded,"exact airborne checkpoint")
	print("PASS F6 VOLUME FLIGHT: two forms, obstruction, low roof, directed target, exact profile, STOP, ability and possession ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
