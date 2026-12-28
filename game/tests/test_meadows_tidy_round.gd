extends "res://tests/test_meadows_lamp_round.gd"
const TidyFixture="res://tests/fixtures/meadow_tidy_round_catalog.json"
const A="LEVEL_TIDY_A"
const B="LEVEL_TIDY_B"
const STONE="LEVEL_TIDY_STONE"
const LOG="LEVEL_TIDY_LOG"
const OTHER="LEVEL_TIDY_FREE"
const REMOTE="LEVEL_TIDY_REMOTE"
const LAMP="LEVEL_TIDY_LAMP"
const DEST="QA_PROP_SECOND"
const HOME_STONE=Vector2(5360,490)
const HOME_LOG=Vector2(5540,565)
const HOME_REMOTE=Vector2(6860,490)
const SCATTER_STONE=Vector2(5450,545)
const SCATTER_LOG=Vector2(5500,630)
func invalid_catalogs():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(TidyFixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(original) and space.import_catalog(original,router),space.last_error)
	var stable:Dictionary=space.population.duplicate(true)
	for kind in ["unassigned","remote","fixed","wrong_form","duplicate","shared","wrong_height","malformed","schedule","too_far"]:
		var corrupt:Dictionary=original.duplicate(true)
		var rows:Array=corrupt.locations[3].entities
		match kind:
			"unassigned":rows[0].tidy_targets=[OTHER,"LEVEL_MISSING"]
			"remote":rows[0].tidy_targets=[REMOTE]
			"fixed":rows[0].tidy_targets=[LAMP]
			"wrong_form":rows[0].form="fox"
			"duplicate":rows[0].tidy_targets=[STONE,STONE]
			"shared":rows.append({"id":"LEVEL_DUPLICATE_TIDY","form":"emot","point":[5500,485],"tidy_targets":[STONE]})
			"wrong_height":rows[1].height=40
			"malformed":rows[0].tidy_targets="LEVEL_TIDY_STONE"
			"schedule":rows[0].daily_schedule=[{"at":0,"action":"WANDER"}]
			"too_far":rows[0].point=[5100,590]
		assert(router.import_catalog(corrupt) and not space.import_catalog(corrupt,router),kind)
		assert(space.population==stable,kind)

func at_home(id:String,home:Vector2)->bool:
	var prop:=resident(id)
	return is_instance_valid(prop) and not prop.is_attached() and prop.motion.grounded and prop.position.distance_to(home)<3.
func wait_home(id:String,home:Vector2,limit:=15.):
	for i in ceili(limit*hz):
		if at_home(id,home):break
		await physics_frame
	assert(at_home(id,home),str([id,resident(id).position,resident(id).is_attached(),resident(A).position,resident(B).position]))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=TidyFixture
	host.profile_path="user://tidy_round.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(at_home(STONE,HOME_STONE) and at_home(LOG,HOME_LOG) and at_home(REMOTE,HOME_REMOTE))
	var worker:=resident(A)
	var stone:=resident(STONE)
	var log_body:=resident(LOG)
	assert(worker.has_meta(&"antimemetic_physical") and worker.set_parameter("ai_enabled",false))
	place(stone,SCATTER_STONE)
	place(log_body,SCATTER_LOG)
	place(resident(OTHER),Vector2(5240,650))
	place(resident(REMOTE),Vector2(6900,560),DEST)
	await wait_home(REMOTE,HOME_REMOTE)
	assert(stone.position.distance_to(SCATTER_STONE)<2. and log_body.position.distance_to(SCATTER_LOG)<2.)
	assert(resident(OTHER).position.distance_to(Vector2(5240,650))<2.)
	# Real carry graph, not a despawn or teleport; save while the worker is in motion.
	assert(Travel.move_to_address(w,w.actor,Third,"entry"))
	place(w.actor,Vector2(5450,470))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	assert(worker.set_parameter("ai_enabled",true))
	var first:Body
	for i in hz*12:
		await physics_frame
		if stone.is_carried_by(worker):first=stone;break
		if log_body.is_carried_by(worker):first=log_body;break
	assert(is_instance_valid(first),str([worker.position,stone.position,log_body.position,worker.autonomous_destination]))
	var identity:=first.entity_id
	assert(not worker.visible and first.visible and not w.actor.get_parameter("see_invisible"))
	# Revealing a real carrier never changes the attached object's identity.
	assert(w.actor.set_parameter("see_invisible",true))
	await frames(.08)
	assert(worker.visible and first.is_carried_by(worker))
	assert(w.actor.set_parameter("see_invisible",false))
	await frames(.05)
	assert(not worker.visible and first.is_carried_by(worker))
	assert(Travel.move_to_address(w,w.actor,w.LevelID,"entry"))
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.12)
	host=current_scene
	w=host.world
	worker=resident(A)
	assert(resident(identity).is_carried_by(worker))
	await wait_home(STONE,HOME_STONE)
	await wait_home(LOG,HOME_LOG)
	assert(w.entities.list_ids().count(STONE)==1 and w.entities.list_ids().count(LOG)==1)
	# Protected/hacked oversize prop and unrelated litter are left alone.
	stone=resident(STONE)
	place(stone,SCATTER_STONE)
	assert(stone.set_parameter("mass",6.))
	await frames(2.)
	assert(not stone.is_attached() and stone.position.distance_to(SCATTER_STONE)<2.)
	assert(stone.set_parameter("mass",1.))
	# STOP is a real time control, not a separate worker timer.
	assert(w.world_clock.set_pace_scale(0.))
	var still:=worker.position
	await frames(.6)
	assert(worker.position.distance_to(still)<.1 and stone.position.distance_to(SCATTER_STONE)<2.)
	assert(w.world_clock.set_pace_scale(1.))
	await wait_home(STONE,HOME_STONE)
	# A player-carried authored object is never taken out of Luna's hands,
	# even when the worker is right next to her. Ordinary release makes
	# it eligible again; the same original object survives.
	assert(worker.set_parameter("ai_enabled",false))
	assert(Travel.move_to_address(w,w.actor,Third,"entry"))
	place(stone,SCATTER_STONE)
	place(w.actor,SCATTER_STONE+Vector2(-24.,0.))
	assert(w.actor.try_pick_up(stone))
	assert(worker.set_parameter("ai_enabled",true))
	await frames(1.0)
	assert(stone.is_carried_by(w.actor))
	assert(w.actor.try_drop())
	assert(Travel.move_to_address(w,w.actor,w.LevelID,"entry"))
	await wait_home(STONE,HOME_STONE)
	# Temporarily animated objects aren't tidied like inert litter.
	assert(worker.set_parameter("ai_enabled",false))
	place(stone,SCATTER_STONE)
	assert(stone.set_parameter("alive",true))
	assert(worker.set_parameter("ai_enabled",true))
	await frames(.5)
	assert(not stone.is_carried_by(worker))
	assert(stone.set_parameter("alive",false))
	await wait_home(STONE,HOME_STONE)
	# A person standing on the return point blocks placement. The
	# worker has to wait, not embed the prop or erase it.
	assert(worker.set_parameter("ai_enabled",false))
	place(stone,SCATTER_STONE)
	assert(Travel.move_to_address(w,w.actor,Third,"entry"))
	place(w.actor,HOME_STONE)
	assert(worker.set_parameter("ai_enabled",true))
	for i in hz*12:
		await physics_frame
		if stone.is_carried_by(worker):break
	assert(stone.is_carried_by(worker))
	await frames(2.)
	assert(stone.is_carried_by(worker) and not at_home(STONE,HOME_STONE))
	assert(Travel.move_to_address(w,w.actor,w.LevelID,"entry"))
	await wait_home(STONE,HOME_STONE)
	# Undo real cleaning using the same snapshot used by the game time button.
	place(stone,SCATTER_STONE)
	place(resident(LOG),SCATTER_LOG)
	assert(w.world_clock.set_time_of_day(800.))
	w.world_history.reset()
	await frames(.07)
	var mark:Dictionary=w.world_history._records.front()
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	tap(KEY_Q)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	assert(at_home(STONE,HOME_STONE) and at_home(LOG,HOME_LOG))
	assert(w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	assert(w.request_history_jump())
	await frames(.18)
	host=current_scene
	w=host.world
	assert(resident(STONE).position.distance_to(SCATTER_STONE)<3. and resident(LOG).position.distance_to(SCATTER_LOG)<3.)
	assert(w.entities.list_ids().count(A)==1 and w.entities.list_ids().count(B)==1)
	print("PASS F6 TIDY ROUND: two regions, portable props, real pickup and return, independent possessions, mass, STOP, profile, FORWARD/REWIND ",hz," ",root.size)
	quit()
