extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Nav=preload("res://scripts/meadows/meadow_multilevel_navigation.gd")
const Fixture:="res://tests/fixtures/meadow_multilevel_catalog.json"
const Third:="QA_SPATIAL_TEMPLATE"
const START:=Vector2(4975,550)
const TOP:=Vector2(5350,240)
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
func walk(target:Vector2,height:float)->Array:
	var a:Body=w.actor
	var screen:Vector2=w.get_viewport().get_canvas_transform()*(target-Vector2(0,height))
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=screen
		e.pressed=down
		w._input(e)
	assert(w.click_walk.active and w.click_walk._stair_path)
	var route:Array=w.click_walk._waypoints.duplicate()
	assert(route.size()>=6,"a real turn, detour and two separate landings")
	assert(route.any(func(p):return is_equal_approx(p.z,28.) and p.y>=580.),"routing goes around a real solid on the middle terrace")
	assert(Vector2(route[-1].x,route[-1].y).distance_to(target)<.1 and is_equal_approx(route[-1].z,height))
	var levels:Array=[]
	var last:=a.position
	for i in hz*22:
		await physics_frame
		assert(a.motion.grounded,"ordinary click routing doesn't jump/fall")
		assert(last.distance_to(a.position)<15.,"no teleport")
		last=a.position
		if levels.is_empty() or not is_equal_approx(levels[-1],a.motion.elevation):levels.append(a.motion.elevation)
		if not w.click_walk.active:break
	print("multilevel route=",route," levels=",levels," final=",a.position," h=",a.motion.elevation)
	assert(not w.click_walk.active and a.position.distance_to(target)<6. and is_equal_approx(a.motion.elevation,height))
	assert(levels.size()>=9)
	return levels
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://multilevel_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Body=w.actor
	assert(w.spatial.regions[Third].stair_runs.size()==2)
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(a,START)
	await frames(4)
	assert(w.hud.activate_tool("remote")) # no wand/cast competition
	await walk(TOP,52.)
	await walk(START,0.)
	# Another real registered species calls the exact same navigation service.
	var fox:Body=w._fox
	assert(Travel.move_to_address(w,fox,Third,"entry"))
	place(fox,Vector2(4975,520))
	place(a,Vector2(5100,465))
	await frames(3)
	var nav:=Nav.new()
	assert(nav.setup(w,fox,Third))
	var route:=nav.plan(Vector3(fox.position.x,fox.position.y,0.),Vector3(TOP.x,TOP.y,52.))
	assert(route.size()>=4 and route[-1].z==52.)
	# Moving the actor onto a middle tread starts from the actual current
	# height; a partial stair is not a teleport to a pre-defined landing.
	assert(Travel.move_to_address(w,a,Third,"mid_stair"))
	fox.set_stowed(true)
	var mid:=a.position
	nav=Nav.new()
	assert(nav.setup(w,a,Third))
	var start_partial:=Vector3(mid.x,mid.y,a.motion.elevation)
	var partial:=nav.plan(start_partial,Vector3(TOP.x,TOP.y,52.))
	assert(not partial.is_empty() and partial[-1].z==52., "partial "+str(mid)+" h="+str(a.motion.elevation)+" run="+str(nav._run_of(Vector3(mid.x,mid.y,a.motion.elevation)))+" safe="+str(nav._safe(mid,a.motion.elevation)))
	# Hidden surfaces are never navigational graph nodes.
	var secret:Dictionary={"bounds":Rect2(5560,500,40,40),"height":64.0,"safe":true,"hidden_bridge":true}
	a.surfaces.append(secret)
	nav=Nav.new()
	assert(nav.setup(w,a,Third))
	assert(nav.projected_candidates(Vector2(5580,520-64)).all(func(p):return p.z!=64.))
	a.surfaces.erase(secret)
	print("MEADOWS MULTILEVEL NAVIGATION OK: two physical stairs, exact projected goal, shared fox graph, partial tread and hidden exclusion")
	quit(0)
