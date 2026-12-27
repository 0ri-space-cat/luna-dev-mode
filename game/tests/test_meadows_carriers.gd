extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fixture="res://tests/fixtures/meadow_carrier_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const ID="QA_EMOT_LIFT"
const SECOND="QA_EMOT_LIFT_TWO"
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func height(id:=ID)->float:return w.observation_surfaces.definitions[id].surface.height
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
func check_authoring():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router),space.last_error)
	assert(space.carrier_specs().size()==2)
	for error in ["bad_range","water","duplicate","negative_capacity","overlap","bad_rate"]:
		var corrupt:Dictionary=original.duplicate(true)
		var spatial:Dictionary=corrupt.locations.back().spatial
		var c:Dictionary=spatial.carriers[0]
		match error:
			"bad_range":c.minimum=44
			"water":c.bounds=[5430,350,90,90]
			"duplicate":c.id=SECOND
			"negative_capacity":c.capacity=-1
			"overlap":c.bounds=spatial.carriers[1].bounds
			"bad_rate":c.speed=0
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),error)
		assert(space.carrier_specs().size()==2)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	check_authoring()
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://carrier_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.2)
	w=host.world
	var fox:Body=w._fox
	assert(Travel.move_to_address(w,fox,Third,"entry"))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(fox.set_parameter("mass",1.5))
	var donut:Body=w.create_meadow_consumable("QA_CARRIER_DONUT","RAINBOW_DONUT",Vector2(5350,560),0.)
	assert(donut!=null and donut.set_parameter("mass",3.0))
	# Floor occupants don't weigh down a platform above them.
	place(donut,Vector2(5350,560))
	await frames(.3)
	assert(height()==44. and height(SECOND)==52.)
	# Drop a real animal onto the deck. It can rest there below capacity.
	place(fox,Vector2(5250,550),70.)
	await frames(.8)
	assert(fox.motion.grounded and fox.motion.elevation==44. and height()==44.)
	place(donut,Vector2(5340,570),70.)
	for i in hz*2:
		await physics_frame
		if height()<38.:break
	assert(height()<38. and height()>12. and fox.motion.grounded and donut.motion.grounded)
	assert(is_equal_approx(fox.motion.elevation,height()) and is_equal_approx(donut.motion.elevation,height()))
	# Same physical law whether or not Luna has learned to see the carrier.
	assert(w.actor.set_parameter("see_invisible",true))
	var before:=height()
	await frames(.2)
	assert(height()<before and height(SECOND)==52.)
	assert(w.world_clock.set_pace_scale(0.))
	before=height()
	await frames(.5)
	assert(height()==before)
	assert(w.world_clock.set_pace_scale(1.))
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.save_meadow_profile())
	for error in ["unknown","out_of_range","wrong_type","wrong_height"]:
		var corrupt:Dictionary=snapshot.duplicate(true)
		match error:
			"unknown":corrupt.carrier_heights.UNKNOWN=20.
			"out_of_range":corrupt.carrier_heights[ID]=999.
			"wrong_type":corrupt.carrier_heights[ID]="12"
			"wrong_height":corrupt.carrier_heights[ID]=44.
		assert(not w.restore_meadow_profile(corrupt),error)
		assert(is_equal_approx(height(),before))
	await frames(2.)
	assert(height()==12. and is_equal_approx(fox.motion.elevation,12.) and is_equal_approx(donut.motion.elevation,12.))
	assert(w.restore_meadow_profile(snapshot))
	fox=w._fox
	donut=w.entities.get_entity("QA_CARRIER_DONUT")
	assert(is_equal_approx(height(),before) and is_equal_approx(fox.motion.elevation,before) and is_equal_approx(donut.motion.elevation,before))
	# Changing real item mass makes both occupants rise together, with no
	# teleport or scripted creature path; the second platform stays put.
	assert(donut.set_parameter("mass",.25))
	await frames(2.5)
	assert(height()==44. and fox.motion.grounded and donut.motion.grounded)
	assert(is_equal_approx(fox.motion.elevation,44.) and is_equal_approx(donut.motion.elevation,44.))
	assert(fox.motion._safe_elevation==0. and donut.motion._safe_elevation==0.)
	# Two different supports, a remote simulation, and actual history.
	place(donut,Vector2(5600,550),75.)
	assert(donut.set_parameter("mass",9.0))
	for i in hz*2:
		await physics_frame
		if height(SECOND)<48.:break
	assert(height()==44. and height(SECOND)<48. and height(SECOND)>20.)
	await frames(1.05)
	var history=w.world_history
	var choice:Dictionary=history.selection(.05)
	assert(not choice.is_empty())
	var saved_height:float=choice.state.carrier_heights[SECOND]
	assert(saved_height>20. and saved_height<52.)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_Q
		event.physical_keycode=KEY_Q
		event.pressed=down
		w._input(event)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(not w.utility_artifacts.time_forward.active() and height(SECOND)==20.,str([w.utility_artifacts.time_forward.active(),height(SECOND),donut.position,donut.motion.snapshot(),donut.get_parameter("mass"),w.world_history.now]))
	w.utility_artifacts.time_direction="REWIND"
	assert(not history.selection().is_empty())
	assert(w.request_history_jump())
	await frames(.3)
	w=current_scene.world
	assert(height(SECOND)>20. and height(SECOND)<52.)
	assert(is_equal_approx(w.entities.get_entity("QA_CARRIER_DONUT").motion.elevation,height(SECOND)))
	# Luna herself can carry a payload: count it once and carry both
	# members of the attachment graph at the same physical increment.
	fox=w._fox
	donut=w.entities.get_entity("QA_CARRIER_DONUT")
	place(fox,Vector2(5100,560))
	var actor:Body=w.actor
	assert(Travel.move_to_address(w,actor,Third,"entry"))
	assert(actor.set_parameter("mass",1.0) and donut.set_parameter("mass",2.0))
	place(actor,Vector2(5270,550),70.)
	w.reset_player_travel_trace()
	place(donut,Vector2(5296,550),70.)
	for i in hz*2:
		await physics_frame
		if actor.motion.grounded and donut.motion.grounded:break
	assert(actor.motion.grounded and donut.motion.grounded,str([actor.position,actor.motion.snapshot(),donut.position,donut.motion.snapshot(),height(),actor.location_id]))
	assert(actor.try_pick_up(donut),str([actor.position,donut.position,actor.motion.elevation,donut.motion.elevation]))
	var offset:float=donut.motion.elevation-actor.motion.elevation
	var previous:=height()
	await frames(.3)
	assert(height()<previous and donut.is_carried_by(actor))
	assert(is_equal_approx(donut.motion.elevation-actor.motion.elevation,offset))
	await frames(2.)
	assert(is_equal_approx(height(),28.) and is_equal_approx(actor.motion.elevation,28.))
	var held:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(held))
	actor=w.actor
	donut=w.entities.get_entity("QA_CARRIER_DONUT")
	assert(donut.is_carried_by(actor) and is_equal_approx(height(),28.),str([donut.attachment_snapshot(),held.world.entities.filter(func(e):return e.id=="QA_CARRIER_DONUT")[0].attachment,height(),actor.motion.snapshot(),donut.motion.snapshot()]))
	assert(actor.try_drop())
	donut.set_stowed(true)
	await frames(1.5)
	assert(height()==44. and actor.motion.grounded and is_equal_approx(actor.motion.elevation,44.))
	print("PASS F6 physical carrier mass/restore/history ",hz)
	quit()
