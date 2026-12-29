extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Schedule=preload("res://scripts/meadows/meadow_daily_schedule.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Fixture="res://tests/fixtures/meadow_emot_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const Hill="QA_EMOT_HILL"
const First="LEVEL_QA_EMOT_A"
const Second="LEVEL_QA_EMOT_B"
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
func place(body:Body,point:Vector2,region:=Third,height:=0.):
	assert(Travel._place(w,body,point,height,region),str([body.entity_id,point]))
func reload_world():
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
func resident(id:String)->Body:return w.entities.get_entity(id) as Body
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.population.duplicate(true)
	assert(stable.size()==2 and stable[First].category=="emot" and stable[Second].height==36.)
	var visit:=data.duplicate(true)
	visit.locations[-1].spatial.phenomena=[{"id":"QA_EMOT_VISIT","start":100,"end":200}]
	var visitor:Dictionary=visit.locations[-1].entities[0]
	visitor.erase("daily_schedule")
	visitor.natural_visit={"event":"QA_EMOT_VISIT","path":[[6920,580,36]]}
	assert(router.import_catalog(visit) and space.import_catalog(visit,router),space.last_error)
	var schedule:Array=space.population[Second].daily_schedule
	assert(schedule.size()==2 and schedule[0].at==100 and schedule[0].action=="WAIT" and schedule[1].at==200 and schedule[1].action=="WANDER")
	assert(router.import_catalog(data) and space.import_catalog(data,router) and space.population==stable)
	for kind in ["giant","hidden_flag","wrong_id","reserved_id","duplicate","crowded","water","outside","wrong_height","planar_patrol","air","seat","dose","schedule","unknown_event"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations[-2].entities[0]
		match kind:
			"giant":row.form="emot_giant"
			"hidden_flag":row.see_invisible=true
			"wrong_id":row.id="Bad_Emot"
			"reserved_id":row.id="MEADOWS_AM_EMOT"
			"duplicate":bad.locations[-1].entities[0].id=row.id
			"crowded":
				var other:Dictionary=row.duplicate(true)
				other.id="LEVEL_CROWDED_EMOT"
				other.point=[5268,560] # wider than generic spacing, narrower than two actual Emots
				bad.locations[-2].entities.append(other)
			"water":row.point=[5480,400]
			"outside":row.point=[4800,100]
			"wrong_height":row.height=52
			"planar_patrol":row.patrol=[[5320,560]]
			"air":
				row.erase("patrol")
				row.air_patrol=[[5320,560,40],[5360,560,0]]
			"seat":row.seat={"height":10,"capacity":3,"protected":true}
			"dose":row.dose=[{"id":"RAINBOW"}]
			"schedule":row.daily_schedule=[{"at":0,"action":"UNKNOWN"}]
			"unknown_event":row.natural_visit={"event":"UNKNOWN","path":[[5320,560,0]]}
		if not router.import_catalog(bad):
			assert(kind=="duplicate" or kind=="wrong_id" or kind=="reserved_id",kind)
			assert(space.population==stable)
			continue
		assert(not space.import_catalog(bad,router) and space.population==stable,kind)
func camera():
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
func click(point:Vector2):
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.position=point
		e.button_index=MOUSE_BUTTON_LEFT
		root.push_input(e,true)
	await process_frame
func idle(body:Body):
	assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
func visible_pair(a:Body,b:Body):
	assert(is_instance_valid(a) and is_instance_valid(b) and a!=b)
	assert(a.record.category=="emot" and b.record.category=="emot" and a.get_parameter("alive") and b.get_parameter("alive"))
	assert(a.has_meta(&"antimemetic_physical") and b.has_meta(&"antimemetic_physical"))
	assert(w._visual_for_target(a.entity_id).texture==w._visual_for_target(b.entity_id).texture)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://emot_catalog.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(is_instance_valid(resident(First)) and is_instance_valid(resident(Second)),"Both real authored Emots mounted")
	var a:Body=w.actor
	var first:=resident(First)
	var second:=resident(Second)
	visible_pair(first,second)
	assert(first.location_id==Third and second.location_id==Hill and second.motion.elevation==36.)
	assert(is_equal_approx(first.body_size,1.3) and is_equal_approx(second.body_size,1.3))
	assert(not first.visible and not second.visible and not a.get_parameter("see_invisible"))
	assert(w._body_contacts._eligible(first) and w._body_contacts._eligible(second))
	var start1:=first.position
	var start2:=second.position
	await frames(2.4)
	assert(first.position.distance_to(start1)>1. and second.position.distance_to(start2)>1.,str([first.position,start1,second.position,start2]))
	assert(not first.visible and not second.visible and not Route.state(first).is_empty() and not Schedule.state(second).is_empty())
	var ids:Array=w.entities.list_ids()
	# Ordinary E enters a new region; hidden creatures are already there.
	place(a,Vector2(420,440),w.LevelID)
	tap(KEY_E)
	await frames(.15)
	assert(a.location_id==Third and not first.visible and not second.visible and not w.map_points().has(First))
	idle(first)
	assert(first.set_parameter("pickable",true) and first.set_parameter("mass",1.) and first.set_parameter("size",.6))
	place(first,Vector2(5240,560))
	place(a,Vector2(5217,560))
	w.moon.direction=&"east"
	camera()
	await frames(.12)
	assert(not w._hack_body_visible(first))
	tap(KEY_F)
	assert(not a.has_passenger())
	assert(w.hud.activate_tool("tamagotchi"))
	var aim:Vector2=w._hack_pick_rect(first).get_center()
	assert(w.utility_artifacts.capsule.aim(aim)==null)
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	await frames(.12)
	assert(first.visible and not second.visible and w.map_points().has(First) and not w.map_points().has(Second))
	assert(w.hud.activate_tool("wand"))
	assert(w._ordinary_item_spec(first).portrait==w._visual_for_target(First).texture)
	_eye_key(true)
	assert(not w._hack_body_visible(first) and w.world_hit(w._hack_pick_rect(first).get_center())!=First,"Input must not exploit the previous rendered frame")
	await frames(.15)
	assert(not first.visible and not w.map_points().has(First))
	_eye_key(false)
	await frames(.15)
	tap(KEY_F)
	await frames(.4)
	assert(first.is_carried_by(a) and first.visible and first.entity_id==First)
	_eye_key(true)
	await frames(.12)
	assert(first.is_carried_by(a) and not first.visible)
	assert(w.save_meadow_profile())
	reload_world()
	a=w.actor
	first=resident(First)
	second=resident(Second)
	visible_pair(first,second)
	assert(first.is_carried_by(a) and not first.visible and not w.observer.luna_eyes_open and w.entities.list_ids()==ids)
	tap(KEY_F)
	for i in 120:
		if first.motion.grounded:break
		await physics_frame
	await frames(.1)
	assert(not first.is_attached() and first.motion.grounded and not first.visible)
	_eye_key(false)
	await frames(.15)
	# Real capsule click captures the same resident. Its hidden nature is
	# not removed in storage, on reload or after relocating to another level.
	place(first,Vector2(5280,560))
	place(a,Vector2(5217,560))
	camera()
	await frames(.12)
	assert(w.hud.activate_tool("tamagotchi"))
	aim=w._hack_pick_rect(first).get_center()
	assert(w.utility_artifacts.capsule.aim(aim)==first)
	await click(aim)
	await frames(2.)
	assert(w.utility_artifacts.capsule.body==first and first.stowed and not first.visible)
	var saved:=Profile.make(w)
	assert(saved.capsule==First)
	var forged:=saved.duplicate(true)
	for row:Dictionary in forged.world.entities:
		if row.id==First:row.category="fox"
	assert(not Profile._preflight(w,forged,w.profile_path))
	assert(w.save_meadow_profile())
	reload_world()
	a=w.actor
	first=resident(First)
	second=resident(Second)
	assert(w.utility_artifacts.capsule.body==first and first.stowed and w.entities.list_ids()==ids)
	await frames(.1)
	assert(not w.world_history._records.is_empty())
	var mark:Dictionary=w.world_history._records.front()
	place(a,Vector2(5660,480))
	await frames(.12)
	tap(KEY_E)
	await frames(.15)
	assert(a.location_id==Hill and first.stowed)
	# The second Emot is a genuinely separate resident on raised support.
	place(a,Vector2(6820,580),Hill,36.)
	camera()
	await frames(.12)
	assert(second.visible and not first.visible and w.map_points().has(Second))
	# Restore first with the eyes closed. Close only the actual perception,
	# not the physical body or its separate permanently authored neighbor.
	place(a,Vector2(6600,480),Hill)
	camera()
	assert(a.set_parameter("see_invisible",false))
	await frames(.12)
	assert(not second.visible)
	var landing:=Vector2(6645,440)
	assert(w.utility_artifacts.capsule._safe(first,landing,0.))
	var release_screen:Vector2=w.get_viewport().get_canvas_transform()*landing
	assert(w.hud.activate_tool("tamagotchi"))
	await click(release_screen)
	assert(w.utility_artifacts.capsule.busy())
	await frames(2.)
	assert(not w.utility_artifacts.capsule.occupied() and not first.stowed and not first.visible and first.location_id==Hill and first.position.distance_to(landing)<3.,str([first.position,first.location_id]))
	assert(w.entities.list_ids()==ids and not w.map_points().has(First))
	assert(a.set_parameter("see_invisible",true))
	await frames(.15)
	assert(first.visible and w.map_points().has(First))
	# Moving the resident does not teleport it back to its home path;
	# save and time history use its current physical location/ID.
	assert(first.set_parameter("ai_enabled",true) and first.set_parameter("behavior_mode","WANDER"))
	await frames(.85)
	assert(first.location_id==Hill)
	assert(w.save_meadow_profile())
	# Do not reload before REWIND: samples refer to the real earlier
	# occupied capsule in Third, with the other Emot always alive on Hill.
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
	first=resident(First)
	second=resident(Second)
	visible_pair(first,second)
	assert(a.location_id==Third and w.utility_artifacts.capsule.body==first and first.stowed and second.location_id==Hill and not second.visible and w.entities.list_ids()==ids)
	assert(w.utility_artifacts.antimemetic.sight_awakened and a.get_parameter("see_invisible"))
	if OS.get_cmdline_user_args().has("--full-forward"):
		# Normal full hour changes the far resident's actual timetable
		# and route cursor without making it visible or creating a copy.
		assert(w.world_clock.set_time_of_day(810.))
		await frames(.3)
		assert(Schedule.state(second).phase==0)
		assert(w.hud.activate_tool("time-button"))
		w.utility_artifacts.time_direction="FORWARD"
		w.utility_artifacts.time_forward.qa_disable_episodes=true
		var forward=w.utility_artifacts.time_forward
		tap(KEY_E)
		assert(forward.active() and not w.player_is_present())
		while forward.active():await physics_frame
		assert(forward.last_result=="COMPLETED" and w.player_is_present(),forward.last_result)
		await frames(.1)
		assert(Schedule.state(second).phase==1 and not second.visible and second.location_id==Hill and w.entities.list_ids()==ids)
		assert(w.save_meadow_profile())
		print("PASS normal full-hour invisible resident schedule")
	# An intentional absence from a modern profile is not migration of
	# the fixed legacy meadow creature; no catalogue respawn on reload.
	var absent:=Profile.make(w)
	absent.world.entities=absent.world.entities.filter(func(row):return row.id!=Second)
	assert(w.restore_meadow_profile(absent))
	assert(not is_instance_valid(resident(Second)) and is_instance_valid(resident(First)) and is_instance_valid(resident(w.utility_artifacts.antimemetic.EMOT)))
	print("PASS F6 EMOT CATALOG: validated data, two real hidden bodies, offscreen routes, perception, carry, capsule, travel, save and REWIND ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
