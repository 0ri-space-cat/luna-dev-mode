extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const FIXTURE:="res://tests/fixtures/meadow_elevated_routes_catalog.json"
const THIRD:="QA_SPATIAL_TEMPLATE"
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func wait(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func place(p:Vector2,h:float):
	w.actor.position=p
	w.actor.motion.reset_on_surface(p,h)
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor.direction=Vector2.ZERO
	w.actor._sync_projection()
	w.reset_player_travel_trace()
func q():
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_Q
		e.physical_keycode=KEY_Q
		e.pressed=down
		w.get_viewport().push_input(e,true)
func forward(seed_value:int,expected:String,expected_height:float):
	var a=w.actor
	var start:Vector2=a.position
	var old:String=a.location_id
	w.utility_artifacts.time_forward._rng.seed=seed_value
	q()
	assert(not w.player_is_present())
	var crossed:=false
	for i in ceili(6.3*hz):
		await physics_frame
		if a.location_id!=old and not crossed:
			crossed=true
			assert(a.location_id==expected and is_equal_approx(a.motion.elevation,expected_height))
			assert(not w.player_is_present())
		if w.player_is_present():break
	print("authored absence route ",old," -> ",a.location_id," from ",start," at ",a.position," elevation ",a.motion.elevation)
	assert(a.location_id==expected and w.player_is_present())
	assert(crossed==(old!=expected))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=FIXTURE
	host.profile_path="user://absence_route_%d.json"%OS.get_process_id()
	host.display_path="user://absence_route_display_%d.cfg"%OS.get_process_id()
	root.add_child(host)
	current_scene=host
	await wait(.3)
	w=host.world
	var a=w.actor
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_short_interval=true
	w.world_clock.set_mode("NORMAL")
	place(Vector2(450,440),0.)
	await wait(.08)
	await forward(31,THIRD,52.0)
	# Third-region authored upper return, with no name or position in controller.
	place(Vector2(5625,555),52.)
	await wait(.08)
	await forward(31,w.LevelID,0.0)
	# Same region but isolated platform: a gate across a gap is not reachable.
	assert(Travel.move_to_address(w,a,THIRD,"entry"))
	place(Vector2(5250,550),28.)
	await wait(.08)
	await forward(31,THIRD,28.0)
	assert(a.motion.elevation==28.0 and w.actor==a)
	host.queue_free()
	await process_frame
	print("MEADOWS ABSENCE ROUTES OK ",hz," ",root.size)
	quit(0)
