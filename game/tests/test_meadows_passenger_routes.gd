extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Fixture="res://tests/fixtures/meadow_passenger_route_catalog.json"
const Buffer="QA_RIDE_BUFFER"
const Fall="QA_RIDE_FALL"
const Edge="QA_RIDE_EDGE"
const Ride="QA_SKY_RIDE"
var host:Node
var w:Node
var hz:=60
var arrivals:Array=[]
var breaks:Array=[]
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w.get_viewport().push_input(e,true)
func held(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func proof(label:String):
	var path:=OS.get_environment("LUNA_PASSENGER_PROOF")
	if path.is_empty():return
	assert(DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(path)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK)
	print("CAPTURE ",label)
func place(point:Vector2,region:String):
	assert(Travel._place(w,w.actor,point,0.,region),str([point,region]))
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.passenger_routes.duplicate(true)
	assert(stable.has(Ride))
	for kind in ["duplicate","missing_station","missing_entry","public_buffer","bad_frame","same_fall","public_edge","short_ride","ordinary_gate","no_return"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.passenger_routes[0]
		match kind:
			"duplicate":bad.passenger_routes.append(row.duplicate(true))
			"missing_station":row.station="MISSING"
			"missing_entry":row.fall_entry="MISSING"
			"public_buffer":bad.locations[-3].spatial.rift_destination=true
			"bad_frame":row.frame=[4900,200,770,220]
			"same_fall":row.fall=row.buffer
			"public_edge":bad.locations[-1].spatial.rift_destination=true
			"short_ride":row.duration=1
			"ordinary_gate":bad.doors[-1].destination=Buffer
			"no_return":bad.locations[-1].spatial.gates=[]
		assert(router.import_catalog(bad),kind)
		assert(not space.import_catalog(bad,router) and space.passenger_routes==stable,kind)
func board():
	place(Vector2(240,440),w.LevelID)
	tap(KEY_R)
	assert(w.passenger_routes.active() and w.passenger_routes.phase=="RUN",str(w.passenger_routes.phase))
	assert(w.actor.location_id==Buffer and not w._profile_quiet() and not w.hud.visible)
func wait_arrival(escaped:bool):
	for i in hz*16:
		await physics_frame
		if not w.passenger_routes.active():break
	await process_frame
	assert(not w.passenger_routes.active() and w.hud.visible,str([w.passenger_routes.phase,w.actor.position,w.actor.motion.elevation]))
	assert(arrivals.back()==[Ride,escaped],str(arrivals))
	assert(w.actor.location_id==(Edge if escaped else "ET_DUPLICATION_LAKE_TEST"),str(w.actor.location_id))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://passenger_qa_%d_%d.json"%[hz,OS.get_process_id()]
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.35)
	w=host.world
	w.passenger_routes.arrived.connect(func(id,escaped):arrivals.append([id,escaped]))
	w.passenger_routes.frame_broken.connect(func(id):breaks.append(id))
	var identity:String=w.actor.entity_id
	var count:int=w.entities.list_ids().size()
	var start:float=w.world_clock.precise_minute_of_day()
	place(Vector2(365,440),w.LevelID)
	tap(KEY_R)
	assert(not w.passenger_routes.active())
	assert(not Travel.move_to_address(w,w.actor,Buffer) and not w.luna_door.addresses.known_address(Buffer))
	board()
	await frames(.6)
	assert(w.actor.position.x>5385. and w.passenger_routes.frame_art.visible)
	await proof("ride-running")
	assert(not w.save_meadow_profile() and not FileAccess.file_exists(host.profile_path))
	assert(not Profile.restore(w,Profile.make(w)))
	tap(KEY_ESCAPE)
	assert(paused and w._pause_menu.visible)
	var elapsed:float=w.passenger_routes.elapsed
	await frames(.3)
	assert(is_equal_approx(elapsed,w.passenger_routes.elapsed))
	tap(KEY_ESCAPE)
	assert(not paused)
	tap(KEY_M)
	assert(not w.hud.map_large)
	tap(KEY_E)
	assert(w.passenger_routes.active())
	# Holding travel direction cannot break the frame.
	held(KEY_D,true)
	await wait_arrival(false)
	held(KEY_D,false)
	await proof("arrival-normal")
	assert(breaks.is_empty() and w.actor.entity_id==identity and w.entities.list_ids().size()==count)
	assert(w.world_clock.precise_minute_of_day()>start)
	# A brief vertical input stays a harmless loading animation.
	place(Vector2(240,440),w.LevelID)
	tap(KEY_E)
	assert(w.passenger_routes.active())
	held(KEY_W,true)
	await frames(.15)
	held(KEY_W,false)
	await wait_arrival(false)
	assert(breaks.is_empty())
	# Actual continuous movement across the visible frame, then native
	# vertical fall in a separate location, followed by the secret shore.
	board()
	held(KEY_W,true)
	var saw_fall:=false
	var captured_crack:=false
	for i in hz*14:
		await physics_frame
		if w.passenger_routes.phase=="CRACK" and not captured_crack:
			captured_crack=true
			await proof("frame-crack")
		if w.actor.location_id==Fall:
			if not saw_fall:await proof("real-fall")
			saw_fall=true
			assert(w.actor.motion.elevation>0. or w.actor.motion.grounded)
		if not w.passenger_routes.active():break
	held(KEY_W,false)
	await wait_arrival(true)
	await proof("arrival-secret")
	assert(saw_fall and breaks==[Ride] and w.actor.entity_id==identity)
	place(Vector2(8100,450),Edge)
	tap(KEY_E)
	await frames(.4)
	assert(w.actor.location_id==w.LevelID,"Ordinary safe exit from secret edge")
	assert(w._profile_quiet() and Profile.valid_envelope(Profile.make(w)))
	board()
	assert(w.player_life.fatal_contact(w.actor,"QA_PRIOR_DAMAGE")=="DEATH")
	assert(not w.passenger_routes.active() and w.actor.location_id==w.LevelID and w.hud.visible)
	await frames(1.)
	assert(w.actor.location_id==w.LevelID and w.actor.get_parameter("alive"))
	print("PASS: native passenger routes, safe normal ride, resisted frame, real fall, independent secret return @",hz," ",root.size)
	quit()
