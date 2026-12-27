extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Third:="QA_SPATIAL_TEMPLATE"
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_stair_low_catalog.json"
	host.profile_path="user://stairs_low_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	var w=host.world
	var a=w.actor
	assert(Travel.move_to_address(w,a,Third,"entry"))
	a.position=Vector2(4975,550)
	a.motion.reset_on_surface(a.position,0.)
	a._sync_projection()
	w.reset_player_travel_trace()
	await frames(3)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*4:
		await physics_frame
		assert(a.fits_walls_at(a.position,a.motion.elevation,a.foot_radius()),str(a.position," h ",a.motion.elevation))
		assert(a.motion.grounded)
	w.set_test_input(Vector2.ZERO)
	print("normal blocked: ",a.position," h ",a.motion.elevation)
	assert(a.position.x<5200 and a.position.x>5000 and a.motion.elevation<28.)
	var top:=Vector2(5300,550)
	var target:Vector2=w.get_viewport().get_canvas_transform()*(top-Vector2(0,28.))
	assert(not w.click_walk.begin(target,a),"height-aware click cannot send normal body through ceiling")
	assert(a.set_parameter("size",.5))
	assert(w.click_walk.begin(target,a) and w.click_walk._stair_path)
	for i in hz*7:
		await physics_frame
		assert(a.fits_walls_at(a.position,a.motion.elevation,a.foot_radius()))
		assert(a.motion.grounded)
		if not w.click_walk.active:break
	w.set_test_input(Vector2.ZERO)
	print("small ascends: ",a.position," h ",a.motion.elevation)
	assert(a.position.distance_to(top)<6. and is_equal_approx(a.motion.elevation,28.))
	var path:String=host.profile_path
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS STAIRS LOW CEILING OK ",hz," same geometry blocks normal head, allows small body")
	quit(0)
