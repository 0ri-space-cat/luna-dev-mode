extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Fixture:="res://tests/fixtures/meadow_stair_catalog.json"
const Third:="QA_SPATIAL_TEMPLATE"
var hz:=30
var host:Node
var w:Node
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(a:Body,p:Vector2,h:=0.):
	a.position=p
	a.location_id=Third
	a.motion.reset_on_surface(p,h)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._sync_projection()
	if a==w.actor:w.reset_player_travel_trace()
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	var baseline:Dictionary=space.regions.duplicate(true)
	for kind in ["wrong_direction","high_riser","too_short","no_landing","overlap","bad_floor"]:
		var bad:Dictionary=data.duplicate(true)
		var row:Dictionary=bad.locations.back()
		var run:Dictionary=row.spatial.stairs[0]
		match kind:
			"wrong_direction":run.direction="DIAGONAL"
			"high_riser":run.steps=3
			"too_short":run.bounds=[5000,500,100,100]
			"no_landing":row.spatial.terraces=[]
			"overlap":row.spatial.stairs.append(run.duplicate())
			"bad_floor":row.spatial.entry_heights.mid_stair=0.
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router) and space.regions==baseline,kind)
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://stairs_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	assert(w.spatial.regions[Third].stair_steps.size()==5 and a.stair_colliders.size()==5)
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(a,Vector2(4975,550))
	await frames(3)
	var levels:Array=[]
	w.set_test_input(Vector2.RIGHT)
	for i in hz*7:
		await physics_frame
		assert(a.motion.grounded,"Normal stair climb must not jump/fall")
		if levels.is_empty() or not is_equal_approx(levels[-1],a.motion.elevation):levels.append(a.motion.elevation)
		if a.position.x>5300:break
	w.set_test_input(Vector2.ZERO)
	print("stair ascent ",a.position," levels ",levels)
	assert(a.position.x>5300 and is_equal_approx(a.motion.elevation,28.) and levels.size()>=5)
	w.set_test_input(Vector2.LEFT)
	var descent:Array=[]
	for i in hz*7:
		await physics_frame
		assert(a.motion.grounded,str("Ordinary stair descent follows treads: ",a.position," h ",a.motion.elevation," previous ",descent))
		if descent.is_empty() or not is_equal_approx(descent[-1],a.motion.elevation):descent.append(a.motion.elevation)
		if a.position.x<4978:break
	w.set_test_input(Vector2.ZERO)
	print("stair descent ",a.position," levels ",descent)
	assert(a.position.x<4978 and is_zero_approx(a.motion.elevation) and descent.size()>=5)
	# Direct picture-space click resolves the visible landing's actual
	# height; the same locomotion input walks across every tread.
	var top:=Vector2(5300,550)
	var top_screen:Vector2=w.get_viewport().get_canvas_transform()*(top-Vector2(0,28.))
	assert(w.click_walk.begin(top_screen,a) and w.click_walk._stair_path)
	for i in hz*7:
		await physics_frame
		assert(a.motion.grounded)
		if not w.click_walk.active:break
	assert(a.position.distance_to(top)<6. and is_equal_approx(a.motion.elevation,28.))
	var bottom:=Vector2(4975,550)
	var bottom_screen:Vector2=w.get_viewport().get_canvas_transform()*bottom
	assert(w.click_walk.begin(bottom_screen,a) and w.click_walk._stair_path)
	for i in hz*7:
		await physics_frame
		assert(a.motion.grounded)
		if not w.click_walk.active:break
	assert(a.position.distance_to(bottom)<6. and is_zero_approx(a.motion.elevation))
	# Side of a high tread is actual solid volume; no walking inside.
	place(a,Vector2(5225,467))
	await frames(3)
	w.set_test_input(Vector2.DOWN)
	await frames(hz)
	w.set_test_input(Vector2.ZERO)
	assert(a.position.y<499. and is_zero_approx(a.motion.elevation))
	# Exact authored entry and complete world profile are physical height.
	assert(Travel.move_to_address(w,a,Third,"mid_stair"))
	assert(is_equal_approx(a.motion.elevation,16.8))
	assert(w.save_meadow_profile())
	var snap:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(w.restore_meadow_profile(snap))
	a=w.actor
	fox=w._fox
	assert(a.motion.grounded and is_equal_approx(a.motion.elevation,16.8))
	assert(Travel.move_to_address(w,a,Third,"landing"))
	assert(Travel.move_to_address(w,fox,Third,"entry"))
	place(a,Vector2(5390,550),28.)
	place(fox,Vector2(4975,550))
	fox.set_parameter("control_source","PLAYER")
	w.set_test_input(Vector2.RIGHT)
	for i in hz*15:
		await physics_frame
		assert(fox.motion.grounded)
		if fox.position.x>5300:break
	w.set_test_input(Vector2.ZERO)
	print("fox ascent ",fox.position," h ",fox.motion.elevation)
	assert(fox.position.x>5300 and is_equal_approx(fox.motion.elevation,28.))
	var path:String=host.profile_path
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS STAIRS OK ",hz," real ascending and descending, side solidity, address, profile and shared fox locomotion")
	quit(0)
