extends "res://tests/test_meadows_lamp_round.gd"
const Ambient=preload("res://scripts/meadows/meadow_ambient_carrier.gd")
const AmbientFixture="res://tests/fixtures/meadow_ambient_carrier_catalog.json"
const MANTA="AM_BG_QA_LUMA"
const WALKER="AM_BG_QA_WALKER"
const DEST="QA_PROP_SECOND"
func invalid_catalogs():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(AmbientFixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router),space.last_error)
	var stable:Dictionary=space.regions.duplicate(true)
	for kind in ["unknown","bad_period","phase","duplicate","shared_period","shared_kind","sky_ground","route_out","asset","contact","lookout","stationary","same_art"]:
		var corrupt:Dictionary=original.duplicate(true)
		var rows:Array=corrupt.locations[3].spatial.ambient_carriers
		var second:Array=corrupt.locations[4].spatial.ambient_carriers
		match kind:
			"unknown":rows[0].kind="ATTACK"
			"bad_period":rows[0].period=91
			"phase":rows[0].phase=90
			"duplicate":rows.append(rows[0].duplicate(true))
			"shared_period":second[0].period=120
			"shared_kind":second[0].kind="WALKER";second[0].path.append([6870,140])
			"sky_ground":rows[0].sky_band=[4900,0,900,450]
			"route_out":rows[0].path=[[4900,140]]
			"asset":rows[0].bearer.texture="res://assets/missing.webp"
			"contact":rows[0].bearer.contact=[1.5,0]
			"lookout":rows[0].lookout=[5480,400,0]
			"stationary":rows[0].sway=[0,0]
			"same_art":rows[0].bearer.texture=rows[0].island.texture
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),kind)
		assert(space.regions==stable,kind)
func views(identity:String)->Array:
	return w.ambient_carrier_views[identity]
func checked_phase():
	var minute:float=w.world_clock.precise_minute_of_day()
	for row:Array in w.ambient_carrier_views.values():
		for assembly:Node2D in row:
			assert(is_equal_approx(assembly.phase,Ambient.phase_at(assembly.spec,minute)),str([assembly.phase,minute]))
			assert(assembly.position.is_equal_approx(Ambient.position_at(assembly.spec,assembly.phase)))
			assert(assembly.island.position==Vector2.ZERO and assembly.bearer.position==Vector2.ZERO)
			assert(assembly.island.visible and assembly.island.get_parent()==assembly and assembly.bearer.get_parent()==assembly)
	assert(is_equal_approx(views(MANTA)[0].phase,views(MANTA)[1].phase))
	assert((views(MANTA)[1].position-views(MANTA)[0].position).is_equal_approx(Vector2(1500,0)))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=AmbientFixture
	host.profile_path="user://ambient_carrier.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(w.ambient_carrier_views.size()==2 and views(MANTA).size()==2 and views(WALKER).size()==1)
	assert(w.entities.get_entity(MANTA)==null and w.entities.get_entity(WALKER)==null)
	var registry:Array=w.entities.list_ids()
	var surfaces:int=w._surfaces.size()
	var walls:int=w._walls.size()
	assert(Travel.move_to_address(w,w.actor,Third,"entry"))
	place(w.actor,Vector2(5280,385))
	await frames(.12)
	assert(w.world_clock.set_pace_scale(0.))
	assert(w.world_clock.set_time_of_day(799.))
	await frames(.05)
	checked_phase()
	var first:Node2D=views(MANTA)[0]
	var second:Node2D=views(MANTA)[1]
	var walker:Node2D=views(WALKER)[0]
	assert(not first.bearer.visible and not second.bearer.visible and not walker.bearer.visible)
	var before:=first.position
	var world_pos:Vector2=w.actor.position
	# Genuine sight awakening shows the same assembly, not another Entity.
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	await frames(.12)
	assert(first.bearer.visible and not second.bearer.visible and not walker.bearer.visible)
	assert(first.position==before and w.actor.position==world_pos)
	# The normal world hit / hack path has no target here, even when
	# the hidden art is visible; no collisions or map entries appear.
	var hit:String=w.world_hit(first.bearer.get_global_transform_with_canvas().origin)
	assert(hit not in [MANTA,WALKER] and not w.map_points().has(MANTA) and not w.map_points().has(WALKER))
	_eye_key(true)
	await frames(.12)
	assert(not first.bearer.visible and first.position==before)
	_eye_key(false)
	await frames(.12)
	assert(first.bearer.visible and first.position==before)
	assert(w.entities.list_ids()==registry and w._surfaces.size()==surfaces and w._walls.size()==walls)
	# Real shared time, not an unscaled looping animation; STOP is exact.
	await frames(.5)
	assert(first.position==before)
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.7)
	assert(first.position.distance_to(before)>.1)
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.08)
	checked_phase()
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.08)
	assert(Travel.move_to_address(w,w.actor,DEST,"entry"))
	assert(w.world_clock.set_pace_scale(0.))
	place(w.actor,Vector2(6780,385),DEST)
	await frames(.12)
	assert(not first.bearer.visible and second.bearer.visible and not walker.bearer.visible)
	place(w.actor,Vector2(7150,385),DEST)
	await frames(.12)
	assert(not first.bearer.visible and not second.bearer.visible and walker.bearer.visible)
	# Midnight is continuous in every view, the actual clock wraps.
	assert(w.world_clock.set_time_of_day(1439.999))
	await frames(.06)
	var near_midnight:=walker.position
	assert(w.world_clock.set_time_of_day(0.001))
	await frames(.06)
	assert(walker.position.distance_to(near_midnight)<.1)
	# Profile restores precisely the same true phase and sight at steady STOP.
	var snapshot_phase:float=walker.phase
	var snapshot_pos:Vector2=walker.position
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.15)
	host=current_scene
	w=host.world
	walker=views(WALKER)[0]
	assert(w.world_clock.scale()==0. and is_equal_approx(walker.phase,snapshot_phase) and walker.position.is_equal_approx(snapshot_pos) and walker.bearer.visible)
	checked_phase()
	assert(w.entities.list_ids()==registry and w._walls.size()==walls and w._surfaces.size()==surfaces)
	# The actual hour-forward action derives the changed phase from the
	# new world date. Rewind restores the same passive carrier, no clone.
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.08)
	assert(Travel.move_to_address(w,w.actor,w.LevelID,"entry"))
	assert(w.world_clock.set_time_of_day(800.))
	w.world_history.reset()
	await frames(.12)
	var mark:Dictionary=w.world_history._records.front()
	var old_phase:float=Ambient.phase_at(views(MANTA)[0].spec,800.)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	tap(KEY_Q)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	await frames(.08)
	checked_phase()
	assert(absf(views(MANTA)[0].phase-old_phase)>.2)
	assert(w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(.2)
	host=current_scene
	w=host.world
	checked_phase()
	assert(absf(views(MANTA)[0].phase-old_phase)<.02)
	assert(w.ambient_carrier_views.size()==2 and w.entities.get_entity(MANTA)==null)
	print("PASS F6 DISTANT CARRIERS: same identity across views, real perception and clock, no actor/collision, STOP, midnight, profile and full FORWARD/REWIND ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
