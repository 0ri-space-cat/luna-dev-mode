extends "res://tests/test_meadows_cursor_drag.gd"
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Flow=preload("res://scripts/meadows/meadow_flow_transit.gd")
const Fixture="res://tests/fixtures/meadow_airflow_catalog.json"
const SOURCE="QA_SPATIAL_TEMPLATE"
const DEST="QA_FLOW_OUTLET"
const INLET:=Vector2(5290,400)
const OUTLET:=Vector2(6600,540)
var p:Node

func at(body:Node,point:Vector2):
	place(body,point)
	body.location_id=w._entity_location(point)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	p.forget_traveler(body)
	w.sync_location_recovery(body)
	if body==w.actor:
		w._update_camera()
		w.cam.force_update_scroll()

func fire_portal(point:Vector2,slot:int):
	var local:Vector2=w.get_viewport().get_canvas_transform()*point
	var outer:Vector2=s.frame.position+local*s.frame.size/Vector2(s.game_viewport.size)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=outer
		e.button_index=MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT
		e.pressed=down
		root.push_input(e,true)

func invalid_catalogs():
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(d) and space.import_catalog(d,router),space.last_error)
	assert(space.air_fields.size()==5 and space.flow_links.size()==1)
	for kind in ["force","duplicate","height","edge","link","dry"]:
		var bad:Dictionary=d.duplicate(true)
		var region:Dictionary
		for row:Dictionary in bad.locations:
			if row.id==SOURCE:region=row.spatial
		match kind:
			"force":region.air_fields[0].force=[1200,1200,0]
			"duplicate":region.air_fields[1].id=region.air_fields[0].id
			"height":region.air_fields[0].top=-1
			"edge":region.air_fields[0].bounds=[4880,285,30,30]
			"link":region.air_links[0].field="UNKNOWN"
			"dry":region.air_links[0].bounds=[5500,500,40,40]
		assert(router.import_catalog(bad) and not space.import_catalog(bad,router),kind)
		assert(space.air_fields.size()==5 and space.flow_links.size()==1)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	s.location_catalog_path=Fixture
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	p=w.utility_artifacts.portals
	var a=w.actor
	var fox=w._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE"))
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	w.cam.position_smoothing_enabled=false
	# True field samples respect walls, height, water and address.
	assert(w.airflow.sample_at(Vector3(6650,400,12),DEST).x>0.)
	assert(w.airflow.sample_at(Vector3(6735,400,12),DEST)==Vector3.ZERO)
	assert(w.airflow.sample_at(Vector3(6735,400,60),DEST).x>0.)
	assert(w.airflow.sample_at(Vector3(5470,390,2),SOURCE)==Vector3.ZERO)
	assert(w.airflow.sample_at(Vector3(5470,390,20),SOURCE).x>0.)
	assert(w.airflow.sample_at(Vector3(5470,390,20),DEST)==Vector3.ZERO)
	# Different mass, one physics law. Real uplift of light item and
	# grounded heavy fox, not a decorative particle animation.
	var light=w.create_meadow_consumable("QA_AIR_LIGHT","DONUT",Vector2(5590,520),0.)
	assert(is_instance_valid(light) and light.set_parameter("mass",.7))
	at(a,Vector2(5500,500))
	assert(Travel.move_to_address(w,fox,SOURCE,"entry"))
	at(fox,Vector2(5620,555))
	assert(fox.set_parameter("mass",3.))
	at(a,Vector2(5500,500))
	await seconds(.28)
	print("LIFT ",light.motion.elevation," ",fox.motion.elevation," ",light.environmental_wind," ",fox.environmental_wind)
	assert(light.motion.elevation>5. and fox.motion.elevation==0. and light.environmental_wind.z>0. and fox.environmental_wind.z>0.)
	# An item carried by a real horizontal field reaches an authored
	# outlet. Same ID/body through travel, STOP, and actual profile reload.
	var parcel=w.create_meadow_consumable("QA_AIR_PARCEL","RAINBOW_DONUT",Vector2(5225,535),0.)
	assert(is_instance_valid(parcel) and parcel.set_parameter("mass",1.))
	for i in range(hz*5):
		await physics_frame
		if not Flow.state(parcel).is_empty():break
	assert(not Flow.state(parcel).is_empty() and parcel.stowed,str([parcel.position,parcel._impulse_velocity]))
	var remain:float=Flow.state(parcel).remaining
	assert(w.world_clock.set_pace_scale(0.))
	await seconds(.4)
	assert(is_equal_approx(Flow.state(parcel).remaining,remain))
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(s,s.profile_path))
	await frames(6)
	s=current_scene
	w=s.world
	p=w.utility_artifacts.portals
	a=w.actor
	fox=w._fox
	parcel=w.entities.get_entity("QA_AIR_PARCEL")
	assert(parcel.stowed and is_equal_approx(Flow.state(parcel).remaining,remain))
	assert(w.world_clock.set_pace_scale(1.))
	await seconds(3.3)
	assert(not parcel.stowed and parcel.location_id==DEST and Flow.state(parcel).is_empty() and w.entities.list_ids().count("QA_AIR_PARCEL")==1)
	at(parcel,Vector2(6550,600))
	# Real dry downward flow enters a real floor portal, emerges upward at
	# the other address, with no synthetic source on the receiving side.
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	at(a,INLET+Vector2(-55,0))
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	fire_portal(INLET,0)
	assert(p.pair_mask()==1)
	assert(w.airflow.jets.is_empty())
	assert(Travel.move_to_address(w,a,DEST,"entry"))
	at(a,OUTLET+Vector2(-65,30))
	await frames(3)
	fire_portal(OUTLET,1)
	assert(p.pair_mask()==3)
	await frames(3)
	print("JET ",w.airflow.jets)
	assert(w.airflow.jets.has(0) and not w.airflow.jets.has(1) and w.airflow.jets[0].force>800.)
	var carried=w.create_meadow_consumable("QA_JET_LIGHT","DONUT",OUTLET+Vector2(4,0),0.)
	assert(is_instance_valid(carried) and carried.set_parameter("mass",.6))
	p.forget_traveler(carried)
	await seconds(.25)
	assert(carried.location_id==DEST and carried.motion.elevation>5. and carried.environmental_wind.z>0.,str([carried.location_id,carried.motion.elevation,carried.environmental_wind]))
	assert(not carried.is_alchemically_wet())
	var stopped_height:float=carried.motion.elevation
	var stopped_position:Vector2=carried.position
	assert(w.world_clock.set_pace_scale(0.))
	await seconds(.35)
	assert(is_equal_approx(carried.motion.elevation,stopped_height) and carried.position.is_equal_approx(stopped_position) and w.airflow.jets.has(0))
	assert(w.world_clock.set_pace_scale(1.))
	# Cut the source direction without moving either portal. No feedback
	# from the new outgoing jet and no lingering derived force.
	var spec:Dictionary=w.spatial.air_fields.QA_DOWNDRAFT
	var old:Vector3=spec.force
	spec.force=-old
	await frames(3)
	assert(w.airflow.jets.is_empty() and carried.environmental_wind==Vector3.ZERO)
	spec.force=old
	await frames(3)
	assert(w.airflow.jets.has(0))
	assert(w.save_meadow_profile())
	var snapshot:Dictionary=Profile.make(w)
	press(KEY_X)
	await frames(3)
	assert(p.pair_mask()==0 and w.airflow.jets.is_empty())
	assert(w.restore_meadow_profile(snapshot))
	assert(p.pair_mask()==3 and w.airflow.jets.has(0))
	assert(Profile.load_scene(s,s.profile_path))
	await frames(6)
	s=current_scene
	w=s.world
	p=w.utility_artifacts.portals
	assert(p.pair_mask()==3 and w.airflow.jets.has(0) and not w.airflow.jets.has(1))
	assert(w.entities.get_entity("QA_JET_LIGHT")!=null)
	# A second physical exit under a ceiling truncates the vertical jet,
	# while the same inlet and the previously saved world remain intact.
	a=w.actor
	w.cam.position_smoothing_enabled=false
	at(a,Vector2(6655,560))
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	fire_portal(Vector2(6720,560),1)
	await frames(3)
	assert(p.pair_mask()==3 and w.airflow.jets.has(0),str(p._points))
	assert(w.airflow.jets[0].end.z>=78. and w.airflow.jets[0].end.z<80.,str(w.airflow.jets[0]))
	assert(w.airflow._jet_force(Vector3(6720,560,100),DEST)==Vector3.ZERO)
	assert(w.restore_meadow_profile(snapshot))
	assert(w.airflow.jets[0].end.z>140.)
	# Leave an actual tool on the horizontal field before moving away.
	# Its inertia is part of the same hour, not a local visual effect.
	assert(Travel.move_to_address(w,w.actor,SOURCE,"entry"))
	at(w.actor,Vector2(5170,460))
	await frames(3)
	assert(w._place_showcase_tool("camera",Vector2(5230,518),0.))
	await seconds(.8)
	# The same live field survives actual absent-player hour + real rewind
	# from another screen, away from the aperture itself.
	assert(Travel.move_to_address(w,w.actor,w.LevelID,"entry"))
	at(w.actor,Vector2(650,500))
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	await seconds(1.1)
	var history=w.world_history
	var tool_before:Vector2=w._showcase_ground.camera.point
	press(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	for i in 4000:
		await physics_frame
		if not w.utility_artifacts.time_forward.active():break
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED",w.utility_artifacts.time_forward.last_result)
	assert(not history.selection().is_empty() and w.airflow.jets.has(0))
	assert(w._showcase_ground.camera.point.x>tool_before.x+10.)
	var historic_tool:Vector2=Profile.point(history.selection().state.ground.camera.point)
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(9)
	s=current_scene
	w=s.world
	assert(w.airflow.jets.has(0) and w.entities.list_ids().count("QA_AIR_PARCEL")==1)
	# The historical tool continues to move on the restored wind, so allow
	# only the few native ticks elapsed since the true replacement world.
	assert(not w.tool_is_carried("camera") and w._showcase_ground.camera.point.distance_to(historic_tool)<27.)
	print("PASS F6 AIRFLOW: physical field, mass, occlusion, dry transit, portal, profile, FORWARD and REWIND with loose tool ",hz," ",root.size)
	s.queue_free()
	await process_frame
	quit()
