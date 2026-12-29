extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Void=preload("res://scripts/meadows/meadow_black_void.gd")
const Seam=preload("res://scripts/meadows/meadow_montage_seams.gd")
const Fixture="res://tests/fixtures/meadow_montage_seam_catalog.json"
const Site="QA_CUT_STREET"
const First="QA_HOUSE_CUT"
const Second="QA_FOREST_CUT"
var host:Node
var w:Node
var hz:=60
var entered:Array[String]=[]
var failures:=false
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool,echo:=false):
	var e:=InputEventKey.new()
	e.pressed=down
	e.keycode=code
	e.physical_keycode=code
	e.echo=echo
	w.get_viewport().push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func aim(point:Vector2):
	var event:=InputEventMouseMotion.new()
	event.position=w.get_viewport().get_canvas_transform()*(point-Vector2(0,24))
	w.get_viewport().push_input(event,true)
func place(point:Vector2):
	assert(Travel._place(w,w.actor,point,0.,Site),str(point))
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Dictionary=space.montage_seams.duplicate(true)
	assert(stable.size()==2)
	for kind in ["duplicate","missing","outside","bad_normal","bad_height","landing_overlap","exit_overlap","landing_outside","close_seams","unknown","noise"]:
		var bad:Dictionary=data.duplicate(true)
		var seam:Dictionary=bad.montage_seams[1]
		match kind:
			"duplicate":seam.id=First
			"missing":seam.location="MISSING"
			"outside":seam.point=[6001,500]
			"bad_normal":seam.normal=[2,0]
			"bad_height":seam.height=90
			"landing_overlap":seam.landing=bad.montage_seams[0].landing
			"exit_overlap":seam.landing=[Void.EXIT.x,Void.EXIT.y]
			"landing_outside":seam.landing=[-9999,5000]
			"close_seams":seam.point=[5300,450]
			"unknown":seam.fake=true
			"noise":bad.locations[-1].spatial.rifts=[{"id":"QA_NOISY","point":[5650,450],"width":80,"bottom":0,"top":70,"depth":16}]
		assert(router.import_catalog(bad),kind)
		assert(not space.import_catalog(bad,router) and stable==space.montage_seams,kind)
func begin(id:String):
	var spec:Dictionary=w.spatial.montage_seams[id]
	place(spec.point-spec.normal*24.)
	w.set_test_input(Vector2.ZERO)
	aim(spec.point)
	key(KEY_E,true)
	assert(w.montage_seams.held==id and w._self_hold<0.,"Real E selects the seam, not hidden self-hack")
func drift_to_arch():
	var keys:Dictionary={}
	for i in hz*18:
		await physics_frame
		if w.black_void.can_return():break
		var delta:Vector2=Void.EXIT-w.actor.position
		var desired:Dictionary={}
		if delta.x>55.:desired[KEY_D]=true
		elif delta.x< -55.:desired[KEY_A]=true
		if delta.y>55.:desired[KEY_S]=true
		elif delta.y< -55.:desired[KEY_W]=true
		for code:Key in keys:
			if not desired.has(code):key(code,false)
		for code:Key in desired:
			if not keys.has(code):key(code,true)
		keys=desired
	for code:Key in keys:key(code,false)
	if not w.black_void.can_return():failures=true
	assert(w.black_void.can_return(),str(w.actor.position))
	key(KEY_SPACE,true)
	await frames(.08)
	key(KEY_SPACE,false)
	assert(w.black_void.can_return())
func full_visit(id:String):
	begin(id)
	var home:Vector2=w.actor.position
	var size:float=w.actor.body_size
	var identity:String=w.actor.entity_id
	var ids:Array=w.entities.list_ids()
	var clock:float=w.world_clock.precise_minute_of_day()
	await frames(2.4)
	assert(w.montage_seams.busy() and not w.black_void.active and not w._profile_quiet() and not w.save_meadow_profile())
	# Keyboard repeats do not count as extra holds.
	key(KEY_E,true,true)
	await frames(.55)
	key(KEY_E,false)
	assert(w.black_void.active and w.actor.location_id==Void.ID and not w.montage_seams.busy(),str(w.actor.position))
	assert(w.actor.position.distance_to(w.spatial.montage_seams[id].landing)<2.)
	assert(w.actor.body_size==size and w.actor.entity_id==identity and entered.back()==id and not w.save_meadow_profile())
	assert(w.route.title_for(Void.ID).mode=="NONE")
	tap(KEY_E)
	assert(w.black_void.active,"No global exit from landing")
	await drift_to_arch()
	tap(KEY_E)
	await frames(.25)
	assert(not w.black_void.active and w.actor.location_id==Site and w.actor.position.distance_to(home)<2. and w.actor.body_size==size and w.entities.list_ids()==ids)
	assert(w.world_clock.precise_minute_of_day()>=clock and w._profile_quiet())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://seam_qa_%d_%d.json"%[hz,OS.get_process_id()]
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.4)
	w=host.world
	w.montage_seams.entered.connect(func(id):entered.append(id))
	assert(w.black_void._supports.size()==4 and not w.black_void.enter("MISSING"))
	place(Vector2(5050,450))
	aim(Vector2(5250,450))
	tap(KEY_E)
	assert(not w.montage_seams.busy() and not w.black_void.active)
	# Same nearby seam, but wrong side.
	place(Vector2(5290,450))
	aim(Vector2(5250,450))
	tap(KEY_E)
	assert(not w.montage_seams.busy())
	begin(First)
	await frames(.2)
	key(KEY_E,false)
	await frames(3.)
	assert(not w.black_void.active and not w.montage_seams.busy() and w._self_hold<0.)
	begin(First)
	await frames(.3)
	w.set_test_input(Vector2.LEFT)
	await frames(.1)
	w.set_test_input(Vector2.ZERO)
	assert(not w.montage_seams.busy())
	key(KEY_E,false)
	begin(First)
	await frames(.3)
	w._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(.2)
	assert(not w.montage_seams.busy())
	key(KEY_E,false)
	begin(First)
	await frames(.3)
	tap(KEY_M)
	assert(not w.montage_seams.busy() and w.hud.map_large)
	tap(KEY_M)
	key(KEY_E,false)
	assert(not w.hud.map_large)
	await full_visit(First)
	# The original physical wand is on the ground: the hidden hand gesture
	# needs no tool or magical access.
	place(Vector2(5626,450))
	assert(w.projection.drop_at(Vector2(5626,530),Site))
	assert(not w.projection.carried)
	assert(w.actor.set_parameter("size",w.actor.record.registry.get_spec("player","size").max))
	await frames(.2)
	await full_visit(Second)
	assert(entered==[First,Second] and not failures)
	# If a size effect changes the real footprint while away, do not
	# plant the giant on top of a now incompatible facade.
	assert(w.actor.set_parameter("size",1.0))
	await frames(.15)
	begin(First)
	var old_home:Vector2=w.actor.position
	await frames(Seam.HOLD_SECONDS+.15)
	key(KEY_E,false)
	assert(w.black_void.active)
	assert(w.actor.set_parameter("size",w.actor.record.registry.get_spec("player","size").max))
	await frames(.2)
	await drift_to_arch()
	tap(KEY_E)
	await frames(.2)
	assert(not w.black_void.active and w.actor.location_id==Site and w.actor.position.distance_to(old_home)>3.,str([old_home,w.actor.position]))
	assert(w.actor.motion.grounded and w.actor.fits_walls_at(w.actor.position,w.actor.motion.elevation,w.actor.foot_radius()))
	assert(entered==[First,Second,First] and not failures)
	assert(Profile.valid_envelope(Profile.make(w)))
	print("PASS: real held E seams, release/move/focus/map interruption, shared void two landings, physical drift, safe ordinary returns @",hz," ",root.size)
	quit()
