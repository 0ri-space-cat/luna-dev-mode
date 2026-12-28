extends "res://tests/test_meadows_airflow.gd"
const FountainFixture="res://tests/fixtures/meadow_fountain_catalog.json"
const A="LEVEL_FOUNTAIN_A"
const B="LEVEL_FOUNTAIN_B"
const WATER_A=Vector2(5450,400)
const WATER_B=Vector2(6740,430)
const STATIC=Vector2(5680,430)
func wet(point:Vector2,scope:String)->bool:
	return w.ice_support.water_at(point,scope).is_finite()
func resident(id:String)->Node:
	return w.entities.get_entity(id)
func invalid_catalogs():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FountainFixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router),space.last_error)
	for kind in ["missing","wrong_form","wrong_region","too_far","deep","overlap","duplicate","shape"]:
		var corrupt:Dictionary=original.duplicate(true)
		var row:Dictionary=corrupt.locations[3]
		match kind:
			"missing":row.spatial.water[0].supply.entity="LEVEL_MISSING"
			"wrong_form":row.entities[0].form="fox"
			"wrong_region":row.spatial.water[0].supply.entity=B
			"too_far":row.entities[0].point=[5200,400]
			"deep":row.spatial.water[0].bottom=-35
			"overlap":row.spatial.water[1].bounds=[5455,380,70,50]
			"duplicate":row.spatial.water[1]=row.spatial.water[0].duplicate(true)
			"shape":row.spatial.water[0].supply.fake=true
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),kind)
		assert(space.regions[SOURCE].water[0].supply.entity==A)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	s.location_catalog_path=FountainFixture
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	p=w.utility_artifacts.portals
	assert(w.world_clock.set_time_of_day(800.))
	await frames(6)
	print("WET ",wet(WATER_A,SOURCE)," ",wet(WATER_B,DEST)," ",wet(STATIC,SOURCE)," ",resident(A).get_parameter("behavior_mode")," ",resident(A).position," ",resident(A).location_id)
	assert(wet(WATER_A,SOURCE) and wet(WATER_B,DEST) and wet(STATIC,SOURCE))
	assert(w.ice_support.freeze(Vector3(WATER_A.x,WATER_A.y,5),SOURCE))
	assert(w.ice_support.freeze(Vector3(STATIC.x,STATIC.y,5),SOURCE))
	var active:Dictionary=Profile.make(w)
	assert(resident(A).set_parameter("ai_enabled",false))
	await frames(3)
	assert(not wet(WATER_A,SOURCE) and wet(WATER_B,DEST) and wet(STATIC,SOURCE))
	assert(not w.ice_support.frozen_at(WATER_A) and w.ice_support.frozen_at(STATIC))
	var dormant:Dictionary=Profile.make(w)
	assert(w.restore_meadow_profile(active))
	await frames(3)
	assert(wet(WATER_A,SOURCE) and w.ice_support.frozen_at(WATER_A))
	assert(w.restore_meadow_profile(dormant))
	await frames(3)
	assert(not wet(WATER_A,SOURCE) and not w.ice_support.frozen_at(WATER_A) and w.ice_support.frozen_at(STATIC))
	assert(resident(A).set_parameter("ai_enabled",true))
	await frames(3)
	assert(wet(WATER_A,SOURCE) and not w.ice_support.frozen_at(WATER_A))
	assert(resident(A).set_parameter("ai_enabled",false))
	await frames(3)
	var dry=w.create_meadow_consumable("QA_DRY","DONUT",Vector2(5440,400),0.)
	assert(is_instance_valid(dry) and dry.set_parameter("mass",.25))
	await seconds(.6)
	assert(Flow.state(dry).is_empty() and dry.position.distance_to(Vector2(5440,400))<4.)
	assert(resident(A).set_parameter("ai_enabled",true))
	for i in range(hz*5):
		await physics_frame
		if not Flow.state(dry).is_empty():break
	assert(not Flow.state(dry).is_empty(),"real supplied water carries parcel "+str(dry.position))
	await seconds(4.)
	assert(not dry.stowed and dry.location_id=="ET_MEADOWS_ART_TEST")
	assert(w.world_clock.set_time_of_day(800.))
	w.world_history.reset()
	await frames(4)
	assert(w.world_history._records.size()>=1)
	var mark:Dictionary=w.world_history._records.front()
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	press(KEY_Q)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	assert(not wet(WATER_A,SOURCE) and wet(WATER_B,DEST))
	assert(w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(9)
	s=current_scene
	w=s.world
	assert(wet(WATER_A,SOURCE) and wet(WATER_B,DEST))
	assert(w.entities.list_ids().count(A)==1 and w.entities.list_ids().count(B)==1)
	print("PASS F6 FOUNTAIN: authored sources, real water, freeze/support, profile, outlet and full FORWARD/REWIND ",hz," ",root.size)
	quit()
