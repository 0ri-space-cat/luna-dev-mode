extends SceneTree
# Real hosted Session and actual physical input events: pause/resume during
# crossing, upside-down flight, disconnected limbo; fall's emergency return.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
var w:Node
var host:Node
var p:Node
var a:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(k:Key):
	key(k,true)
	key(k,false)
func click(at:Vector2,side:MouseButton):
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=pressed
		e.position=w.get_viewport().get_canvas_transform()*at
		e.button_index=side
		w.get_viewport().push_input(e,true)
func place(at:Vector2):
	a.position=at
	a.motion.reset_on_surface(at,0.)
	a.velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a._sync_projection()
	w.cam.force_update_scroll()
func pair_with(mouth:Vector2,exit:Vector2):
	place(mouth+Vector2(0,81))
	await frames(3)
	click(mouth,MOUSE_BUTTON_LEFT)
	place(exit+Vector2(0,-81 if exit.x>760 else 81))
	await frames(3)
	click(exit,MOUSE_BUTTON_RIGHT)
	assert(p.pair_mask()==3,str(p._points))
func approach(mouth:Vector2):
	place(mouth+Vector2(-42,0))
	p.reset_traveler_trace()
	await frames(3)
	key(KEY_D,true)
	for i in hz:
		await physics_frame
		if p.phase==Pair.Phase.CROSSING:break
	key(KEY_D,false)
	assert(p.phase==Pair.Phase.CROSSING and not a.visible)
func proof(name:String):
	var d:=OS.get_environment("LUNA_PORTAL_ESC_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(name+".png"))
func pause_resume(name:String):
	var before:int=p.phase
	var elapsed:float=p.elapsed
	var pos:Vector2=a.position
	var route:Dictionary=p._route.duplicate(true)
	tap(KEY_ESCAPE)
	await process_frame
	assert(paused and w._pause_menu.visible,str([before,paused]))
	await frames(4)
	assert(p.phase==before and p.elapsed==elapsed and a.position==pos and p._route==route)
	assert(not w.save_meadow_profile())
	await proof(name+"-pause")
	tap(KEY_ESCAPE)
	await process_frame
	assert(not paused and not w._pause_menu.visible)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://portal_escape_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(10)
	w=host.world
	a=w.actor
	p=w.utility_artifacts.portals
	w.cam.position_smoothing_enabled=false
	w._fox.position=Vector2(806,385)
	w._fox.motion.reset_on_surface(w._fox.position,0.)
	w._fox.set_parameter("behavior_mode","IDLE")
	assert(w.hud.activate_tool("portal-gun"))
	var mouth:=Vector2(536,456)
	var near:=Vector2(650,456)
	var far:=Vector2(875,455)
	await pair_with(mouth,near)
	await approach(mouth)
	await pause_resume("01-crossing")
	for i in hz*2:
		await physics_frame
		if p.phase==Pair.Phase.FLOOR_FLIGHT:break
	assert(p.phase==Pair.Phase.FLOOR_FLIGHT and a.visible)
	await pause_resume("02-flight")
	tap(KEY_X)
	assert(p.pair_mask()==0)
	for i in hz*3:
		await physics_frame
		if p.phase==Pair.Phase.READY:break
	assert(p.phase==Pair.Phase.READY and a.visible and a.is_physics_processing())
	await pair_with(mouth,far)
	await approach(mouth)
	tap(KEY_X)
	assert(p.phase==Pair.Phase.DISCONNECTED)
	await pause_resume("03-disconnected")
	for i in hz*7:
		await physics_frame
		if p.phase==Pair.Phase.FALL:break
	assert(p.phase==Pair.Phase.FALL and not w.hud.visible)
	tap(KEY_ESCAPE)
	assert(p.phase==Pair.Phase.READY and a.visible and w.hud.visible and not paused)
	await proof("04-return")
	assert(a.position.distance_to(mouth)<42.)
	print("PASS portal Escape real Session: crossing, floor flight, disconnect pause, fall return ",hz," ",root.size)
	quit()
