extends "res://tests/test_meadows_airflow.gd"
const BreathFixture="res://tests/fixtures/meadow_breath_field_catalog.json"
const Breath=preload("res://scripts/meadows/meadow_breath_field.gd")
const Schedule=preload("res://scripts/meadows/meadow_daily_schedule.gd")
const A="LEVEL_BREATH_A"
const B="LEVEL_BREATH_B"
const C="LEVEL_BREATH_C"
const D="LEVEL_BREATH_D"
const AP:=Vector3(5250,540,12)
const CP:=Vector3(6650,400,12)
const DP:=Vector3(5630,520,12)
func resident(id:String)->Node:return w.entities.get_entity(id)
func field(at3:Vector3,region:String)->Vector3:return w.airflow.sample_at(at3,region)
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(BreathFixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.air_fields.duplicate(true)
	assert(stable.size()==5 and stable.QA_GUST.breath.entity==A and stable.QA_WIND_SHADOW.breath.entity==C)
	for kind in ["string","missing","period","period_fraction","period_zero","offset","bad_key","wrong_type","wrong_form","missing_entity","remote_entity","far_entity","duplicate_source","bad_inlet"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations[3]
		var winds:Array=row.spatial.air_fields
		var breath:Dictionary=winds[0].breath
		match kind:
			"string":winds[0].breath="wind"
			"missing":breath.erase("entity")
			"period":breath.period_minutes=7
			"period_fraction":breath.period_minutes=2.5
			"period_zero":breath.period_minutes=0
			"offset":breath.offset_minutes=4
			"bad_key":breath.visible=true
			"wrong_type":breath.entity=4
			"wrong_form":row.entities[0].form="fox"
			"missing_entity":breath.entity="LEVEL_MISSING"
			"remote_entity":breath.entity=C
			"far_entity":row.entities[0].point=[5400,620]
			"duplicate_source":
				var extra:Dictionary=winds[0].duplicate(true)
				extra.id="QA_DUPLICATE_SOURCE"
				winds.append(extra)
			"bad_inlet":winds[0].force=[-380,0,0]
		assert(router.import_catalog(bad),router.last_error)
		assert(not space.import_catalog(bad,router) and space.air_fields==stable,kind)
	assert(router.import_catalog(data) and space.import_catalog(data,router) and space.air_fields==stable)
func sleepers():
	for id:String in [A,B,C,D]:
		var b:Node=resident(id)
		assert(is_instance_valid(b) and b.record.category=="emot" and b.get_parameter("asleep") and b.motion.grounded)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	s.location_catalog_path=BreathFixture
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	p=w.utility_artifacts.portals
	var a=w.actor
	var ids:Array=w.entities.list_ids()
	sleepers()
	for id:String in [A,B,C,D]:assert(not resident(id).visible)
	# Exact world clock phase; half cycle is a real lull, including
	# midnight continuity. No observation or separate breathing clock.
	assert(w.world_clock.set_time_of_day(721.))
	assert(is_equal_approx(field(AP,SOURCE).x,380.) and is_equal_approx(field(CP,DEST).x,140.) and is_equal_approx(field(DP,SOURCE).z,1000.))
	assert(field(Vector3(6735,400,12),DEST)==Vector3.ZERO)
	assert(field(Vector3(6735,400,60),DEST).x>0.)
	assert(field(Vector3(5470,390,2),SOURCE)==Vector3.ZERO and field(Vector3(5470,390,20),SOURCE).x>0.)
	assert(field(AP,DEST)==Vector3.ZERO)
	assert(w.airflow.force_for(resident(D))==Vector3.ZERO)
	assert(w.world_clock.set_time_of_day(720.5) and is_equal_approx(field(AP,SOURCE).x,190.) and is_equal_approx(field(CP,DEST).x,280.))
	assert(w.world_clock.set_time_of_day(722.) and field(AP,SOURCE)==Vector3.ZERO and field(CP,DEST)==Vector3.ZERO)
	assert(w.world_clock.set_time_of_day(1439.999) and field(AP,SOURCE)==Vector3.ZERO)
	assert(w.world_clock.set_time_of_day(1.) and is_equal_approx(field(AP,SOURCE).x,380.))
	assert(w.world_clock.set_time_of_day(721.))
	# Both the path of breath to its inlet and the original wind shadow
	# are real geometry. The hidden resident's presentation is irrelevant.
	w._walls.append({"bounds":Rect2(5192,515,5,50),"height":100.,"layer":1})
	assert(field(AP,SOURCE)==Vector3.ZERO and field(CP,DEST).x>0.)
	w._walls.pop_back()
	assert(is_equal_approx(field(AP,SOURCE).x,380.))
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	at(a,Vector2(5220,475))
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	assert(w.utility_artifacts.antimemetic.can_perceive(resident(A)))
	assert(is_equal_approx(field(AP,SOURCE).x,380.))
	_eye_key(true)
	assert(not w.utility_artifacts.antimemetic.can_perceive(resident(A)))
	assert(is_equal_approx(field(AP,SOURCE).x,380.))
	_eye_key(false)
	if OS.get_cmdline_user_args().has("--capture-source"):
		# A real pocket capsule stores the identical ecological body and
		# suspends its environmental work until a safe physical release.
		at(a,Vector2(5145,540))
		await frames(3)
		var source_body:=resident(A)
		var source_home:Vector2=source_body.position
		assert(w.hud.activate_tool("tamagotchi"))
		var aim:Vector2=w._hack_pick_rect(source_body).get_center()
		assert(w.utility_artifacts.capsule.aim(aim)==source_body)
		click(s.frame.position+aim*s.frame.size/Vector2(s.game_viewport.size))
		await seconds(2.)
		assert(w.utility_artifacts.capsule.body==source_body and source_body.stowed)
		assert(w.world_clock.set_time_of_day(721.) and field(AP,SOURCE)==Vector3.ZERO)
		var drop:Vector2=w.get_viewport().get_canvas_transform()*source_home
		click(s.frame.position+drop*s.frame.size/Vector2(s.game_viewport.size))
		await seconds(2.)
		assert(not source_body.stowed and not w.utility_artifacts.capsule.occupied() and source_body.position.distance_to(source_home)<3.)
		for i in ceili(10.*hz):
			if source_body.get_parameter("asleep"):break
			await physics_frame
		assert(source_body.get_parameter("asleep"))
		assert(w.world_clock.set_time_of_day(721.) and field(AP,SOURCE).x>0.)
		assert(w.hud.activate_tool("wand"))
		print("PASS breath source real capsule capture, shared identity and resume after release")
	# Actual lift, same force on two masses. The breathing animal does
	# not fly up on its own exhale and keeps its actual physical sleep.
	var light=w.create_meadow_consumable("QA_BREATH_LIGHT","DONUT",Vector2(5630,520),0.)
	assert(is_instance_valid(light) and light.set_parameter("mass",.6))
	var fox=w._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("mass",3.))
	assert(Travel.move_to_address(w,fox,SOURCE,"entry"))
	at(fox,Vector2(5635,560))
	assert(w.world_clock.set_time_of_day(721.))
	await seconds(.25)
	assert(light.motion.elevation>5. and fox.motion.elevation==0. and light.environmental_wind.z>0. and fox.environmental_wind.z>0.)
	assert(resident(D).motion.elevation==0. and resident(D).get_parameter("asleep"))
	# At an exact frozen phase, neither force nor the actual body changes.
	assert(w.world_clock.set_pace_scale(0.))
	var stop_force:=field(DP,SOURCE)
	var stop_height:float=light.motion.elevation
	await seconds(.45)
	assert(is_equal_approx(light.motion.elevation,stop_height) and field(DP,SOURCE).is_equal_approx(stop_force))
	assert(w.world_clock.set_pace_scale(1.))
	# Actual waking at one site cannot affect a different sleeping source.
	var far:=resident(C)
	assert(far.wake_voluntary_rest())
	assert(field(CP,DEST)==Vector3.ZERO and field(DP,SOURCE).z>0.)
	assert(far.set_parameter("ai_enabled",false))
	await seconds(.2)
	assert(not far.get_parameter("asleep"))
	assert(w.world_clock.set_time_of_day(721.))
	assert(field(AP,SOURCE).x>0.)
	# Moving the source physically away from its own inlet cuts the
	# breath, even with an imposed sleep. No automatic remote generator.
	var source:=resident(A)
	var home:Vector2=source.position
	at(source,Vector2(5120,610))
	assert(source.get_parameter("asleep") and field(AP,SOURCE)==Vector3.ZERO)
	at(source,home)
	assert(field(AP,SOURCE).x>0.)
	# Re-enable the remote body; it must eventually genuinely fall asleep
	# again, not be flagged 'sleeping' by sight or an air-volume timer.
	assert(far.set_parameter("ai_enabled",true))
	for i in ceili(12.*hz):
		if far.get_parameter("asleep"):break
		await physics_frame
	assert(far.get_parameter("asleep") and not far.visible)
	# Actual floor portal pair captures the same bounded breathing field.
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	at(a,INLET+Vector2(-55,18))
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	fire_portal(INLET,0)
	assert(p.pair_mask()==1)
	assert(Travel.move_to_address(w,a,DEST,"entry"))
	at(a,OUTLET+Vector2(-65,30))
	await frames(3)
	fire_portal(OUTLET,1)
	assert(p.pair_mask()==3)
	assert(w.world_clock.set_time_of_day(721.))
	await frames(3)
	assert(w.airflow.jets.has(0) and w.airflow.jets[0].force>800.)
	var jet_light=w.create_meadow_consumable("QA_BREATH_JET","DONUT",OUTLET+Vector2(4,0),0.)
	assert(is_instance_valid(jet_light) and jet_light.set_parameter("mass",.6))
	p.forget_traveler(jet_light)
	await seconds(.20)
	assert(jet_light.location_id==DEST and jet_light.motion.elevation>4.)
	var down:=resident(B)
	assert(down.set_parameter("ai_enabled",false))
	await frames(3)
	assert(not down.get_parameter("asleep") and w.airflow.jets.is_empty())
	assert(w.world_clock.set_time_of_day(721.))
	assert(field(AP,SOURCE).x>0. and field(CP,DEST).x>0.)
	assert(down.set_parameter("ai_enabled",true))
	for i in ceili(12.*hz):
		if down.get_parameter("asleep"):break
		await physics_frame
	assert(down.get_parameter("asleep"))
	assert(w.world_clock.set_time_of_day(721.))
	await frames(3)
	assert(w.airflow.jets.has(0))
	# Existing outlet consumes the actual air-driven motion of this item.
	assert(Travel.move_to_address(w,a,SOURCE,"entry"))
	at(a,Vector2(5170,460))
	var parcel=w.create_meadow_consumable("QA_BREATH_PARCEL","RAINBOW_DONUT",Vector2(5225,535),0.)
	assert(is_instance_valid(parcel) and parcel.set_parameter("mass",.7))
	for i in ceili(16.*hz):
		await physics_frame
		if not Flow.state(parcel).is_empty():break
	assert(parcel.stowed and not Flow.state(parcel).is_empty(),str([parcel.position,parcel._impulse_velocity]))
	await seconds(3.3)
	assert(not parcel.stowed and parcel.location_id==DEST and Flow.state(parcel).is_empty())
	# Actual loose tool also sees the pulse in the same world.
	assert(w._place_showcase_tool("camera",Vector2(5230,518),0.))
	assert(w.world_clock.set_time_of_day(721.))
	var tool_before:Vector2=w._showcase_ground.camera.point
	await seconds(.8)
	assert(w._showcase_ground.camera.point.x>tool_before.x+10.)
	# Exact phase and sleep survive the real profile with the pair in
	# place. The authored source is not respawned into any other region.
	assert(w.world_clock.set_time_of_day(721.))
	assert(w.world_clock.set_pace_scale(0.))
	assert(w.save_meadow_profile())
	var sampled:Vector3=field(AP,SOURCE)
	assert(Profile.load_scene(s,s.profile_path))
	await frames(6)
	s=current_scene
	w=s.world
	p=w.utility_artifacts.portals
	sleepers()
	assert(w.world_clock.scale()==0. and field(AP,SOURCE).is_equal_approx(sampled) and w.airflow.jets.has(0))
	assert(w.entities.list_ids().count("QA_BREATH_PARCEL")==1 and w.entities.list_ids().count(A)==1)
	# Explicit absent-player hour crosses the scheduled wake. Actual wind
	# dies, then the regular rewind restores physical sleep and its pulse.
	assert(w.world_clock.set_pace_scale(1.))
	await frames(4)
	assert(Travel.move_to_address(w,w.actor,w.LevelID,"entry"))
	assert(w.world_clock.set_time_of_day(897.))
	w.world_history.reset()
	await frames(4)
	assert(w.world_history._records.size()>=1)
	var mark:Dictionary=w.world_history._records.front()
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	press(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	for id:String in [A,B,C,D]:assert(not resident(id).get_parameter("asleep"))
	assert(field(AP,SOURCE)==Vector3.ZERO and w.airflow.jets.is_empty())
	var selected:Dictionary=w.world_history.selection()
	assert(selected.stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(9)
	s=current_scene
	w=s.world
	sleepers()
	assert(field(AP,SOURCE).x>0. and w.airflow.jets.has(0))
	assert(w.entities.list_ids().count("QA_BREATH_PARCEL")==1 and w.entities.list_ids().count(A)==1)
	var absent:=Profile.make(w)
	assert(Profile._preflight(w,absent,w.profile_path),"baseline restored snapshot")
	absent.world.entities=absent.world.entities.filter(func(row):return row.id!=A)
	absent.health_seen.erase(A)
	assert(Profile._preflight(w,absent,w.profile_path),"staged absent source")
	# Production load uses a fresh session; never overwrite a live
	# physics graph in the middle of the rewind presentation.
	var absent_path:="user://breath_absent.json"
	assert(Profile.Store.new().write_snapshot(absent,absent_path))
	assert(Profile.load_scene(s,absent_path))
	await frames(6)
	s=current_scene
	w=s.world
	assert(not is_instance_valid(resident(A)) and field(AP,SOURCE)==Vector3.ZERO)
	print("PASS F6 BREATH FIELD: hidden natural sleep, real cyclic mass forces, two regions, walls, STOP, wake, outlet, portal, loose tool, profile and full FORWARD/REWIND ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
