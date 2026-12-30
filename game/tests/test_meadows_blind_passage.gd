extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Fixture="res://tests/fixtures/meadow_blind_passage_catalog.json"
const Outside="QA_BLIND_OUT"
const Inside="QA_BLIND_IN"
const Reward="QA_BLIND_REWARD"
const Trial="QA_BLIND"
const EntryWall="QA_BLIND_ENTRY_WALL"
const ExitWall="QA_BLIND_EXIT_WALL"
var host:Node
var w:Node
var hz:=60
var results:Array=[]
var refused:Array=[]
var deaths:=0
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.pressed=down
	e.keycode=code
	e.physical_keycode=code
	w.get_viewport().push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func place(point:Vector2,region:String):
	assert(Travel._place(w,w.actor,point,0.,region),str([point,region]))
func solid(id:String)->bool:return w.observation_gates.is_solid(id)
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.blind_trials.duplicate(true)
	assert(stable.has(Trial))
	for kind in ["duplicate","missing_barrier","orphan","wrong_exit","wrong_entry","bad_finish","bad_height","bad_order","public_trial","autonomous","overlap_finish"]:
		var bad:Dictionary=data.duplicate(true)
		var trial:Dictionary=bad.blind_trials[0]
		match kind:
			"duplicate":bad.blind_trials.append(trial.duplicate(true))
			"missing_barrier":trial.exit_barrier="MISSING"
			"orphan":bad.blind_trials=[]
			"wrong_exit":trial.exit_door="QA_BLIND_ENTER"
			"wrong_entry":trial.return_entry="MISSING"
			"bad_finish":trial.finish=[100,100,30,30]
			"bad_height":trial.finish_height=100
			"bad_order":trial.finish=[7925,430,30,30]
			"public_trial":bad.locations[-2].spatial.rift_destination=true
			"autonomous":bad.locations[-3].spatial.gates[0].forward="PUBLIC"
			"overlap_finish":trial.finish=[7825,430,30,30]
		assert(router.import_catalog(bad),kind)
		assert(not space.import_catalog(bad,router) and stable==space.blind_trials,kind)
func capture(name:String):
	var folder:=OS.get_environment("LUNA_BLIND_CAPTURE")
	if folder.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder+"/"+name+".png")==OK)
func wake(passed:bool):
	await frames(.5)
	assert(w.actor.location_id==Outside,str(w.actor.location_id))
	assert(w.actor.position.distance_to(Vector2(6300,450))<64.,str(w.actor.position))
	assert(w.observer.luna_eyes_open and not w.blind_passages.busy() and not w._blindout.visible)
	assert(w.actor.is_physics_processing() and not w.hud.wheel_open and not w.hud.surveying)
	assert(w.blind_passages.completed(Trial)==passed)
	assert(results.back()==[Trial,passed],str(results))
func walk_to(point:Vector2):
	for i in hz*12:
		var delta:Vector2=point-w.actor.position
		if delta.length()<6.:break
		w.set_test_input(delta.normalized())
		await physics_frame
	w.set_test_input(Vector2.ZERO)
	await frames(.06)
	assert(w.actor.position.distance_to(point)<12.,str([point,w.actor.position]))
func enter():
	key(KEY_V,true)
	await frames(.45)
	assert(not w.observer.luna_eyes_open and not solid(EntryWall))
	await walk_to(Vector2(6469,450))
	tap(KEY_E)
	await frames(.2)
	assert(w.actor.location_id==Inside,str(w.actor.location_id))
	assert(w._blindout.visible and w.hud.blind_map_hidden and w.hud.map_visible)
	assert(w._eye_ui_filter.visible)
	await capture("02-blind")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://blind_passage_qa_%d_%d.json"%[hz,OS.get_process_id()]
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.4)
	w=host.world
	assert(w.blind_passages.definitions.has(Trial))
	w.blind_passages.returned.connect(func(id,passed):results.append([id,passed]))
	w.blind_passages.threshold_refused.connect(func(id,door):refused.append([id,door]))
	w.player_life.died.connect(func(_id):deaths+=1)
	place(Vector2(6395,450),Outside)
	assert(solid(EntryWall) and solid(ExitWall))
	await frames(.2)
	await capture("01-exterior")
	tap(KEY_E)
	assert(w.actor.location_id==Outside and refused.size()==1)
	place(Vector2(6300,450),Outside)
	await enter()
	w.hud.map_visible=false
	tap(KEY_M)
	await frames(.1)
	assert(not w.hud.map_large and not w.hud.map_visible,"No atlas shortcut or preference change inside the blind room")
	w.hud.map_visible=true
	tap(KEY_TAB)
	assert(w.hud.wheel_open)
	key(KEY_V,false)
	assert(w.blind_passages.busy() and not w._profile_quiet())
	var pending_return:Dictionary=w.blind_passages.pending.duplicate(true)
	tap(KEY_ESCAPE)
	await process_frame
	assert(paused and w._pause_menu.visible and not w.save_meadow_profile())
	for i in 4:await process_frame
	assert(w.blind_passages.pending==pending_return and w.actor.location_id==Inside)
	await capture("02b-pending-pause")
	tap(KEY_ESCAPE)
	# Resume may immediately perform the ordinary legal return. Never
	# change failure into success, or acquire a second pending return.
	assert(not paused)
	key(KEY_V,true) # cannot overwrite the latched failure
	key(KEY_V,false)
	await wake(false)
	await enter()
	var hp:int=w.actor.get_parameter("health")
	assert(w.player_life.fatal_contact(w.actor,"QA_HAZARD")=="DREAM_RETURN")
	await wake(false)
	assert(w.actor.get_parameter("health")==hp and deaths==0)
	key(KEY_V,false)
	await enter()
	# Walk across an actual open cliff, with the elevation body falling to
	# its native terminal threshold rather than calling a test-only reset.
	await walk_to(Vector2(7650,610))
	w.set_test_input(Vector2.DOWN)
	for i in hz*12:
		await physics_frame
		if w.blind_passages.busy() or w.actor.location_id==Outside:break
	w.set_test_input(Vector2.ZERO)
	await wake(false)
	assert(w.actor.get_parameter("health")==hp and deaths==0)
	key(KEY_V,false)
	await frames(2.2)
	var mark:Dictionary=w.world_history.selection(.2)
	assert(not mark.is_empty() and mark.state.blind_trials.is_empty() and mark.state.eyes)
	await enter()
	# Real physical approach: beyond the entrance, at the authored far floor.
	await walk_to(Vector2(7812,450))
	assert(w.hud.activate_tool("flute"))
	tap(KEY_E)
	assert(solid(ExitWall) and w.actor.location_id==Inside and refused.back()==[Trial,"QA_BLIND_EXIT_DOOR"],str(refused))
	assert(w.hud.activate_tool("wand"))
	var before:Dictionary=Profile.make(w)
	assert(not before.is_empty() and before.blind_trials.is_empty())
	key(KEY_V,false)
	assert(w.blind_passages.busy())
	await wake(true)
	assert(not solid(EntryWall) and not solid(ExitWall))
	var after:Dictionary=Profile.make(w)
	assert(after.blind_trials==[Trial] and Profile.valid_envelope(after))
	var malformed:=after.duplicate(true)
	malformed.blind_trials=[Trial,Trial]
	assert(not Profile.valid_envelope(malformed))
	malformed.blind_trials=["MISSING"]
	assert(not Profile.restore(w,malformed) and w.blind_passages.completed(Trial))
	place(Vector2(6469,450),Outside)
	tap(KEY_E)
	await frames(.2)
	assert(w.actor.location_id==Inside and not w._blindout.visible and not w.hud.blind_map_hidden and w.observer.luna_eyes_open)
	await frames(.4)
	await capture("03-revealed")
	place(Vector2(7889,450),Inside)
	tap(KEY_E)
	await frames(.2)
	assert(w.actor.location_id==Reward and w.blind_passages.completed(Trial))
	assert(Profile.restore(w,after))
	await frames(.35)
	assert(w.actor.location_id==Outside and w.blind_passages.completed(Trial) and not solid(EntryWall))
	assert(Profile.restore(w,before))
	await frames(.4)
	assert(w.actor.location_id==Inside and not w.blind_passages.completed(Trial) and solid(ExitWall) and not w.observer.luna_eyes_open)
	key(KEY_V,false)
	await wake(true)
	# Real one-hour rewind rebuilds the scene from the historical
	# passport, including both the remembered answer and physical phases.
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button") and w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	await frames(.5)
	assert(w.actor.location_id==Outside and w.observer.luna_eyes_open and not w.blind_passages.completed(Trial) and solid(EntryWall) and solid(ExitWall))
	# Solved save uses the real preflight and scene load, not only
	# acceptance of a dictionary by the serializer.
	assert(Profile.restore(w,after))
	await frames(.5)
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	await frames(.4)
	assert(w.blind_passages.completed(Trial) and not solid(EntryWall) and not solid(ExitWall))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".cfg"))
	print("PASS: native authored blind passage, physical conditional gates, hold continuity, dream-return, atlas blackout, final reveal, saved scene reload and REWIND @ ",hz," / ",root.size)
	quit()
