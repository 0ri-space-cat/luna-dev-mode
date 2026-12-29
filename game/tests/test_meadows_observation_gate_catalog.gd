extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fixture="res://tests/fixtures/meadow_observation_gate_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const Eye="QA_EYE_GATE"
const Shy="QA_SHY_HOUSE"
const Low="QA_LOW_EYE"
const Open="QA_OPEN_EYE"
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		w.get_viewport().push_input(e,true)
func place(body:Body,point:Vector2,region:=Third):
	assert(Travel._place(w,body,point,0.,region),str([body.entity_id,point]))
func solid(id:String)->bool:return w.observation_gates.is_solid(id)
func reload_world():
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.regions.duplicate(true)
	assert(space.observation_gate_specs().size()==4 and space.natural_barrier_specs().is_empty())
	for kind in ["underside","calendar","bad_rule","missing_rule","legacy","bad_height","invalid_bounds","outside","support_id","gate_duplicate","gate_overlap","entry","threshold","water","natural_id","natural_overlap","unknown_key","too_many","resident","rift","height_budget"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		var gates:Array=row.spatial.observation_gates
		var gate:Dictionary=gates[0]
		match kind:
			"underside":gate.open_when="UNDERSIDE"
			"calendar":gate.open_when="DAILY_WINDOW"
			"bad_rule":gate.open_when="CAMERA_UNOBSERVED"
			"missing_rule":gate.erase("open_when")
			"legacy":bad.locations[0].spatial.observation_gates=[gate]
			"bad_height":gate.height=181
			"invalid_bounds":gate.bounds=[5203,430,0,68]
			"outside":gate.bounds[0]=4805
			"support_id":gate.id="QA_SHY_BRIDGE"
			"gate_duplicate":gates[1].id=gate.id
			"gate_overlap":gates[1].bounds=gate.bounds
			"entry":gate.bounds=[5730,530,20,20]
			"threshold":gate.bounds=[5175,430,20,68]
			"water":gate.bounds=[5450,380,20,68]
			"natural_id":row.spatial.phenomena=[{"id":"QA_CALENDAR","start":100,"end":200,"barriers":[{"id":gate.id,"bounds":[5370,350,20,60],"height":70}]}]
			"natural_overlap":row.spatial.phenomena=[{"id":"QA_CALENDAR","start":100,"end":200,"barriers":[{"id":"CAL_BARRIER","bounds":gate.bounds,"height":70}]}]
			"unknown_key":gate.switch=true
			"too_many":
				for i in 17:gates.append(gate.duplicate(true))
			"resident":row.entities=[{"id":"LEVEL_BAD_FOX","form":"fox","point":[5212,465]}]
			"height_budget":
				for i in 9:
					gates.append({"id":"BUDGET_%d"%i,"bounds":[5000+45*i,305,16,16],"height":10+i,"open_when":"EYES_CLOSED"})
			"rift":row.spatial.rifts=[{"id":"BAD_RIFT","point":[5245,465],"width":80,"bottom":0,"top":70,"depth":16}]
		assert(router.import_catalog(bad),kind)
		assert(not space.import_catalog(bad,router) and space.regions==stable,kind)
		if kind=="height_budget":assert(space.last_error=="Conditional barrier budget exceeded",space.last_error)
func move(dir:Vector2,t:float):
	w.set_test_input(dir)
	await frames(t)
	w.set_test_input(Vector2.ZERO)
	await frames(.04)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://observation_gate_catalog.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.observation_gates.entries.has(Eye) and w.observation_gates.entries.has(Shy) and w.observation_gates.entries.has(Low) and w.observation_gates.entries.has(Open),"Ordinary catalog must mount actual conditional doors")
	var a:Body=w.actor
	var fox:Body=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	var eye:Dictionary=w.observation_gates.entries[Eye]
	var shy:Dictionary=w.observation_gates.entries[Shy]
	var low:Dictionary=w.observation_gates.entries[Low]
	assert(solid(Eye) and solid(Shy) and solid(Low) and solid(Open) and eye.wall.layer==shy.wall.layer and eye.wall.layer!=low.wall.layer)
	assert(eye.collider.collision_layer==eye.wall.layer and w._walls.has(eye.wall))
	# Closed physical door sits between Luna and the ordinary E threshold.
	# E cannot shortcut through the wall, nor can ordinary walking.
	place(a,Vector2(5240,465))
	await frames(.1)
	tap(KEY_E)
	await frames(.1)
	assert(a.location_id==Third)
	await move(Vector2.LEFT,.25)
	assert(a.position.x>=5223+a.foot_radius()-.5,str(a.position))
	w.moon.direction=&"east"
	await frames(.3)
	assert(solid(Eye) and solid(Shy) and not solid(Open))
	_eye_key(true)
	await frames(.38)
	assert(not solid(Eye) and solid(Shy) and not solid(Low) and solid(Open) and eye.collider.collision_layer==0)
	tap(KEY_E)
	await frames(.2)
	assert(a.location_id==w.LevelID,"The actual opening must now allow the ordinary E entrance")
	# Opening for Luna is local, not global. Bring her back, place a real
	# resident in the throat, then keep the closed-eyes door open by occupancy.
	place(a,Vector2(5240,465))
	await frames(.4)
	assert(not solid(Eye))
	place(fox,Vector2(5213,465))
	_eye_key(false)
	await frames(.4)
	assert(not solid(Eye) and solid(Shy) and solid(Low) and not solid(Open))
	var saved:=Profile.make(w)
	assert(saved.observation_gates[Eye].solid==false)
	assert(w.save_meadow_profile())
	reload_world()
	a=w.actor
	fox=w._fox
	assert(not solid(Eye) and solid(Shy) and not solid(Open) and fox.position.distance_to(Vector2(5213,465))<1.)
	await frames(.08)
	assert(not w.world_history._records.is_empty())
	var mark:Dictionary=w.world_history._records.front()
	place(fox,Vector2(5150,395))
	await frames(.5)
	assert(solid(Eye))
	# Same external-player-absence rule for the shy house, not an
	# eyes/camera effect. Actual Q opens it even if Luna is elsewhere.
	place(a,Vector2(560,450),w.LevelID)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_forward.qa_short_interval=true
	w.utility_artifacts.time_direction="FORWARD"
	tap(KEY_E)
	assert(not w.player_is_present() and not w.save_meadow_profile())
	await frames(.4)
	assert(not solid(Shy) and solid(Eye) and solid(Low) and solid(Open))
	place(fox,Vector2(5300,400))
	tap(KEY_ESCAPE)
	assert(w.player_is_present())
	w._resume_meadows()
	await frames(.5)
	assert(not solid(Shy),"Offscreen resident must hold the shy house open")
	var data:=Profile.make(w)
	assert(data.observation_gates[Shy].solid==false)
	assert(w.save_meadow_profile())
	# Move the resident away and verify actual closure. Rewind will
	# restore the previous occupied eye door and original region.
	place(fox,Vector2(5335,400))
	await frames(.5)
	assert(solid(Shy))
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
	a=w.actor
	fox=w._fox
	assert(a.location_id==Third and not solid(Eye) and solid(Shy) and not solid(Open) and fox.position.distance_to(Vector2(5213,465))<1.)
	# Real floor item and its recovery point hold a low door open even
	# when eyes reopen and Luna steps away. Save and reload together.
	place(a,Vector2(5605,385))
	_eye_key(true)
	await frames(.38)
	assert(not solid(Low))
	assert(w._place_showcase_tool("remote",Vector2(5560,385),0.))
	await frames(.8)
	_eye_key(false)
	await frames(.45)
	assert(not solid(Low) and solid(Shy))
	var loose_save:=Profile.make(w)
	var illegal:=loose_save.duplicate(true)
	illegal.observation_gates[Low]={"solid":true,"openness":0.0}
	assert(not Profile._preflight(w,illegal,w.profile_path))
	assert(w.save_meadow_profile())
	reload_world()
	assert(not solid(Low) and w._showcase_ground.remote.point.distance_to(Vector2(5560,385))<1.)
	assert(w._pick_showcase_tool("remote"))
	await frames(.45)
	assert(solid(Low))
	if OS.get_cmdline_user_args().has("--full-forward"):
		# On the normal full-hour path the remote gate opens for the exact
		# absence, not the debug interval. Observe its physical state, then
		# let the existing shared clock complete instead of cancelling.
		place(w.actor,Vector2(5270,400))
		await frames(.1)
		tap(KEY_E)
		await frames(.1)
		assert(w.actor.location_id==Third,"Shy house also blocks ordinary E while player is present")
		assert(w.hud.activate_tool("time-button"))
		w.utility_artifacts.time_direction="FORWARD"
		w.utility_artifacts.time_forward.qa_disable_episodes=true
		var forward=w.utility_artifacts.time_forward
		forward._rng.seed=31
		tap(KEY_E)
		assert(forward.active() and not w.player_is_present())
		await frames(.35)
		assert(not solid(Shy) and forward.active())
		var crossed:=false
		while forward.active():
			await physics_frame
			if w.actor.location_id==w.LevelID:
				crossed=true
				assert(not solid(Shy))
		assert(crossed,"Autonomous Luna must take the actual authored exit")
		assert(forward.last_result=="COMPLETED" and w.player_is_present(),forward.last_result)
		await frames(.5)
		assert(solid(Shy) and w.save_meadow_profile())
		print("PASS normal full-hour absence and actual authored shy-house exit")
	print("PASS F6 OBSERVATION GATE CATALOG: validated data, real E threshold, eyes, absence, offscreen physical occupancy, floor tool, save and REWIND, ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
