extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Spatial=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const Third:="QA_SPATIAL_TEMPLATE"
const Catalog:="res://tests/fixtures/meadow_hidden_bridges_catalog.json"
const A:=Vector2(5020,420)
const Bend:=Vector2(5250,420)
const B:=Vector2(5290,510)
const C:=Vector2(5490,510)
const H:=60.0
var host:Node
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(p:Vector2,h:=H):
	var a=w.actor
	a.position=p
	a.location_id=w._entity_location(p)
	a.motion.reset_on_surface(p,h)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._sync_projection()
	w.reset_player_travel_trace()
func key(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
func permanent()->bool:
	return w.observation_surfaces.active.has("QA_WINDING_BRIDGE") and w.observation_surfaces.active.has("QA_STRAIGHT_BRIDGE") and w.observation_surfaces.active.has("QA_JUMP_ISLET")
func bad_catalogs():
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalog))
	var r:=Router.new()
	var s:=Spatial.new()
	assert(r.import_catalog(original) and s.import_catalog(original,r),s.last_error)
	for kind in ["bowtie","duplicate","outside","bad_height","bad_path","too_long"]:
		var altered:Dictionary=original.duplicate(true)
		var data:Dictionary=altered.locations.back().spatial
		match kind:
			"bowtie":data.hidden_bridges[0].outline=[[5020,388],[5100,444],[5020,444],[5100,388]]
			"duplicate":data.hidden_bridges[1].id=data.hidden_bridges[0].id
			"outside":data.hidden_bridges[0].outline[0]=[9000,9000]
			"bad_height":data.hidden_bridges[0].height="60"
			"bad_path":data.forward_paths[0].points[-1]=[5150,420] # Not a real bank.
			"too_long":data.forward_paths[0].points=[[5020,420],[5850,420],[5250,420]]
		assert(r.import_catalog(altered))
		assert(not s.import_catalog(altered,r),"Expected invalid "+kind)
		assert(s.hidden_bridge_specs().size()==3,"Catalog import must be transactional")
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if hz==60 else Vector2i(1024,640)
	bad_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Catalog
	host.profile_path="user://hidden_bridges_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a=w.actor
	assert(permanent())
	assert(Travel.move_to_address(w,a,Third,"entry"))
	# Fresh save: the hidden floating support already exists. A random jump
	# elsewhere returns to the floor; jumping at the known spot lands on it.
	place(Vector2(5150,560),0.)
	await frames(3)
	key(KEY_SPACE)
	await frames(ceili(hz*1.25))
	assert(a.motion.grounded and is_zero_approx(a.motion.elevation))
	place(Vector2(5055,570),0.)
	await frames(3)
	key(KEY_SPACE)
	await frames(ceili(hz*1.25))
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,42.),str(a.motion.snapshot()))
	assert(permanent() and w.projection.carried and not w._underside_figure_active)
	place(A)
	await frames(3)
	var curved:Dictionary=w.observation_surfaces.definitions.QA_WINDING_BRIDGE.surface
	var straight:Dictionary=w.observation_surfaces.definitions.QA_STRAIGHT_BRIDGE.surface
	assert(curved.hidden_bridge and straight.hidden_bridge and curved.safe and straight.safe)
	assert(Motion.surface_contains(curved,Vector2(5130,420)) and not Motion.surface_contains(curved,Vector2(5180,420)))
	assert(Motion.surface_contains(straight,Vector2(5390,510)))
	assert(not w._underside_figure_active and w.observer.luna_eyes_open and w.projection.carried)
	# Toggle eyes and sync; ordinary bridges stay exactly the same.
	w.set_luna_eyes(false)
	await frames(3)
	assert(permanent())
	w.set_luna_eyes(true)
	await frames(3)
	# The actual separate underside viewport draws the same already-active
	# shape when outside the field. Bringing the wand back hides only the view.
	var ground:=Vector2(5790,400)
	place(ground,0.)
	assert(w.wand_pair.drop_held(ground,Third))
	w._restore_ground_wand(ground,0.0)
	place(A)
	await frames(ceili(hz*.65))
	assert(w._underside_figure_active and permanent())
	var projected:=PackedVector2Array()
	for p:Vector2 in curved.outline:projected.append(p-Vector2(0,H))
	assert(w._underside_view._polygons.has(projected),"Underlying rendering uses exact collision polygon")
	place(ground,0.)
	await frames(4)
	assert(w.duplication_lake.exchange_nearby() and w.projection.carried)
	place(A)
	await frames(6)
	assert(not w._underside_figure_active and permanent())
	var target_screen:Vector2=w.get_viewport().get_canvas_transform()*(Bend-Vector2(0,H))
	assert(not w.click_walk.begin(target_screen,a),"Automatic pathfinding cannot solve the hidden turns in normal view")
	# Walking straight where the winding bridge turns really loses support.
	w.world_clock.set_mode("NORMAL")
	w.world_clock.affects_luna=true
	w.set_test_input(Vector2.RIGHT)
	var lost:=false
	for i in hz*8:
		await physics_frame
		if not a.motion.grounded or a.motion.elevation<H-.1:
			lost=true
			break
	w.set_test_input(Vector2.ZERO)
	assert(lost and permanent(),"Walking across empty interior must fall")
	await frames(hz)
	# The straight bridge has the same physical law and is walkable without
	# any knowledge or view-mode flag.
	place(B)
	await frames(3)
	var straight_screen:Vector2=w.get_viewport().get_canvas_transform()*(C-Vector2(0,H))
	assert(w.click_walk.begin(straight_screen,a),"Direct deliberate pointing across the straight support still works")
	w.click_walk.cancel()
	w.set_test_input(Vector2.RIGHT)
	for i in hz*5:
		await physics_frame
		assert(a.motion.grounded and is_equal_approx(a.motion.elevation,H),"Straight support lost at "+str(a.position))
		if a.position.x>=C.x-8:break
	w.set_test_input(Vector2.ZERO)
	assert(a.position.distance_to(C)<18.,str(a.position))
	# Player's own directional knowledge can traverse the bends even with
	# the wand carried and no underside discovery.
	place(A)
	await frames(3)
	for point:Vector2 in [Vector2(5130,420),Vector2(5130,335),Vector2(5250,335),Bend]:
		for i in hz*5:
			var offset:Vector2=point-a.position
			if offset.length()<5.0:break
			w.set_test_input(Vector2(offset.x,offset.y/.72).normalized()*minf(1.0,offset.length()/18.0))
			await physics_frame
			assert(a.motion.grounded and is_equal_approx(a.motion.elevation,H),"Turn fell at "+str(a.position))
		w.set_test_input(Vector2.ZERO)
		assert(a.position.distance_to(point)<9.,str(a.position))
	assert(permanent() and not w._underside_figure_active)
	# Same real hidden route used by the full hour episode. No coordinate
	# teleport, no artificial bridge activation, no player knowledge flag.
	var straight_run:=OS.get_environment("LUNA_BRIDGE_ROUTE")=="straight"
	var destination:=C if straight_run else Bend
	place(B if straight_run else A)
	await frames(3)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.world_clock.set_pace_scale(2.)
	var f=w.utility_artifacts.time_forward
	f._rng.seed=31
	var ids:Array=w.entities.list_ids()
	key(KEY_Q)
	assert(f.active())
	var saw_bend:=false
	var last:Vector2=a.position
	var travel:=0.0
	while f.active():
		await physics_frame
		var distance:=last.distance_to(a.position)
		assert(distance<22.0,"Not a teleport")
		travel+=distance
		last=a.position
		saw_bend=saw_bend or a.position.y<350.0
	assert(f.last_result=="COMPLETED" and f.episodes.outcome=="FAR_BANK",str(f.episodes.outcome))
	assert((not saw_bend if straight_run else saw_bend) and travel>(150.0 if straight_run else 250.0) and a.position.distance_to(destination)<32.0 and a.motion.grounded and a.motion.elevation==H)
	assert(w.entities.list_ids()==ids and permanent())
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(Profile.valid_envelope(data) and data.forward_episodes.recent.front()=="FAR_BANK" and data.observation_surfaces.is_empty())
	assert(w.save_meadow_profile())
	assert(w.restore_meadow_profile(data))
	assert(permanent() and w.actor.motion.elevation==H and w.actor.position.distance_to(destination)<32.)
	var path:String=w.profile_path
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS HIDDEN BRIDGES OK ",hz," walked ",travel," route ", "straight" if straight_run else "curved")
	quit(0)
