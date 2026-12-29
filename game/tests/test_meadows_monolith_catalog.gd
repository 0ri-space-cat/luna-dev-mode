extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Ecology=preload("res://scripts/meadows/meadow_antimemetic.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Runes=preload("res://scripts/runtime2d/latin_runes_2d.gd")
const Fixture="res://tests/fixtures/meadow_monolith_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const Hill="QA_EMOT_HILL"
const First="LEVEL_QA_MONOLITH_A"
const Second="LEVEL_QA_MONOLITH_B"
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
func resident(id:String)->Body:return w.entities.get_entity(id) as Body
func camera():
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.population.duplicate(true)
	assert(stable.size()==2 and stable[First].category=="prop" and stable[Second].height==36.)
	assert(stable[First].inscription==Ecology.ALPHABET_KEY and stable[Second].inscription==Ecology.COMMAND)
	for kind in ["missing","unknown","spawn","type","duplicate_alphabet","other_form","patrol","seat","dose","schedule","unknown_flag","crowded","water","outside","wrong_height","wide_footprint","reserved_id"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations[-2].entities[0]
		match kind:
			"missing":row.erase("inscription")
			"unknown":row.inscription="SET TIME MORNING"
			"spawn":row.inscription="SPAWN CAT"
			"type":row.inscription=1
			"duplicate_alphabet":bad.locations[-1].entities[0].inscription=Ecology.ALPHABET_KEY
			"other_form":row.form="fox"
			"patrol":row.patrol=[[5320,560,0]]
			"seat":row.seat={"height":10,"capacity":3,"protected":true}
			"dose":row.dose=[{"id":"RAINBOW"}]
			"schedule":row.daily_schedule=[]
			"unknown_flag":row.see_invisible=true
			"crowded":bad.locations[-2].entities.append({"id":"LEVEL_QA_NEAR_STONE","form":"fox","point":[5270,560]})
			"water":row.point=[5480,400]
			"outside":row.point=[4800,100]
			"wrong_height":row.height=52
			"wide_footprint":row.point=[5230,308]
			"reserved_id":row.id=Ecology.MONOLITH
		assert(router.import_catalog(bad),router.last_error)
		assert(not space.import_catalog(bad,router) and space.population==stable,kind)
	assert(router.import_catalog(data) and space.import_catalog(data,router) and space.population==stable)
func fixed_pair(a:Body,b:Body):
	assert(is_instance_valid(a) and is_instance_valid(b) and a!=b)
	for stone in [a,b]:
		assert(stone.record.category=="prop" and stone.has_meta(&"antimemetic_physical") and stone.has_meta(&"antimemetic_fixed"))
		assert(not stone.is_physics_processing() and not stone.get_parameter("pickable") and not stone.get_parameter("rideable") and not stone.get_parameter("ai_enabled"))
		assert(w._body_contacts._eligible(stone) and stone.get_parameter("material")=="STONE" and stone.motion.grounded)
		assert(is_equal_approx(float(stone.get_parameter("mass")),Ecology.MONOLITH_MASS))
		assert(w._visual_for_target(stone.entity_id).texture==Ecology.STONE_ART)
		assert(not w._inventory_bodies.has(stone.entity_id) and not w.duplication_lake._eligible_body(stone))
		assert(not w._hack_body_visible(stone))
	assert(a.location_id==Third and b.location_id==Hill and a.position==Vector2(5240,560) and b.position==Vector2(6835,580))
	assert(a.motion.elevation==0. and b.motion.elevation==36.)
	assert(is_equal_approx(a.body_size,Ecology.ALPHABET_SIZE) and is_equal_approx(b.body_size,Ecology.MONOLITH_SIZE))
	assert(a.get_meta(&"antimemetic_inscription").text==Ecology.ALPHABET_KEY and b.get_meta(&"antimemetic_inscription").text==Ecology.COMMAND)
	assert(Runes.encode(Runes.ALPHABET).length()==26)
	assert(is_equal_approx(b.get_meta(&"antimemetic_inscription").position.y,-141.))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://monolith_catalog.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var first:=resident(First)
	var second:=resident(Second)
	fixed_pair(first,second)
	var ids:Array=w.entities.list_ids()
	assert(not first.visible and not second.visible and not a.get_parameter("see_invisible"))
	# Enter through the actual bound E doorway; invisible geometry is
	# already solid, without a single discovery/quest trigger.
	place(a,Vector2(420,440),w.LevelID)
	tap(KEY_E)
	await frames(.15)
	assert(a.location_id==Third and not first.visible and not second.visible)
	place(a,Vector2(5168,560))
	w.set_test_input(Vector2.RIGHT)
	await frames(1.4)
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x<first.position.x and a.position.distance_to(first.position)>=a.foot_radius()+first.foot_radius()-1.0,str(a.position))
	assert(first.position==Vector2(5240,560))
	camera()
	assert(w.hud.activate_tool("prism"))
	await frames(.15)
	assert(not first.visible and not second.visible and not w.map_points().has(First))
	var before_minute:float=w.world_clock.precise_minute_of_day()
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	await frames(.15)
	assert(first.visible and not second.visible and absf(w.world_clock.precise_minute_of_day()-before_minute)<1.)
	var aim:Vector2=w._hack_pick_rect(first).get_center()
	assert(w.hud.activate_tool("wand") and w.target_schema(First).is_empty() and w._pick_ordinary_item(aim)==null)
	assert(not w.request_wand_parameter_edit(First,"size",1.0) and not Travel.available(w,first,true))
	assert(w.hud.activate_tool("tamagotchi") and w.utility_artifacts.capsule.aim(aim)==null)
	assert(w.hud.activate_tool("remote") and not w.remote._available(first,w._visual_for_target(First)))
	tap(KEY_F)
	assert(not a.has_passenger() and not first.is_attached())
	_eye_key(true)
	assert(not w._hack_body_visible(first) and w.world_hit(aim)!=First)
	await frames(.15)
	assert(not first.visible)
	_eye_key(false)
	await frames(.15)
	assert(first.visible)
	w._walls.append({"bounds":Rect2(a.position.x+9,540,12,44),"height":250.,"layer":1})
	await frames(.12)
	assert(not first.visible)
	w._walls.pop_back()
	await frames(.12)
	assert(first.visible)
	place(a,Vector2(5660,480))
	await frames(.12)
	assert(not first.visible)
	tap(KEY_E)
	await frames(.15)
	assert(a.location_id==Hill)
	var before_command:float=w.world_clock.precise_minute_of_day()
	place(a,Vector2(6795,580),Hill,36.)
	camera()
	await frames(.15)
	assert(second.visible and not first.visible and w.target_schema(Second).is_empty())
	assert(absf(w.world_clock.precise_minute_of_day()-before_command)<1.,"Reading a stone cannot execute its command")
	var saved:=Profile.make(w)
	for kind in ["category","material","point","height","movement","mass","pickable","ai","alive","stowed"]:
		var forged:=saved.duplicate(true)
		for row:Dictionary in forged.world.entities:
			if row.id!=Second:continue
			match kind:
				"category":row.category="fox"
				"material":row.material="FABRIC"
				"point":row.position[0]+=2
				"height":row.motion.elevation=0
				"movement":row.movement.size=.5
				"mass":row.dynamics.mass=1
				"pickable":row.attachment.pickable=true
				"ai":row.control.ai_enabled=true
				"alive":row.life.alive=true
				"stowed":row.stowed=true
		assert(not Profile._preflight(w,forged,w.profile_path),kind)
	assert(Profile._preflight(w,saved,w.profile_path),"unedited fixed portrait must survive staged load")
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	first=resident(First)
	second=resident(Second)
	await frames(.1)
	fixed_pair(first,second)
	assert(second.visible and not first.visible and w.entities.list_ids()==ids)
	# Geometry on the Underlayer is the contact footprint, never the
	# inscription or a replacement for awakened eyesight.
	assert(w.projection.drop_at(Vector2(6600,440),Hill))
	place(a,Vector2(7200,600),Hill)
	await frames(.75)
	assert(w._underside_view.phase>.9 and w._underside_view._hidden_footprints.has(Second))
	assert(not w._underside_view._figures.has(Second) and not second.visible)
	assert(w.projection.pick_up_from(Vector2(6600,440),36.,Hill))
	place(a,Vector2(6795,580),Hill,36.)
	await frames(.15)
	assert(second.visible)
	assert(w.world_history._records.size()>0)
	var mark:Dictionary=w.world_history._records.front()
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button") and w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_Q)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	first=resident(First)
	second=resident(Second)
	fixed_pair(first,second)
	assert(w.entities.list_ids()==ids)
	if OS.get_cmdline_user_args().has("--full-forward"):
		assert(w.hud.activate_tool("time-button"))
		w.utility_artifacts.time_direction="FORWARD"
		w.utility_artifacts.time_forward.qa_disable_episodes=true
		var forward=w.utility_artifacts.time_forward
		tap(KEY_Q)
		assert(forward.active() and not w.player_is_present())
		while forward.active():await physics_frame
		assert(forward.last_result=="COMPLETED" and w.player_is_present(),forward.last_result)
		await frames(.1)
		fixed_pair(first,second)
		assert(w.entities.list_ids()==ids and w.save_meadow_profile())
		print("PASS full-hour fixed physical monoliths")
	# No special migration or respawn for an absent authored record.
	var absent:=Profile.make(w)
	absent.world.entities=absent.world.entities.filter(func(row):return row.id!=Second)
	assert(w.restore_meadow_profile(absent))
	assert(not is_instance_valid(resident(Second)) and is_instance_valid(resident(First)) and is_instance_valid(resident(Ecology.MONOLITH)))
	print("PASS F6 MONOLITH CATALOG: fixed A–Z key and approved rune text, true collision before perception, separate channels, save and REWIND ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
