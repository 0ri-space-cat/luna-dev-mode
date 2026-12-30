extends SceneTree
# Author's 30.12 real input audit: both keyboard layouts, held eyes, flute focus,
# and faster sprint without changing the editable MOVE_SPEED value.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Music=preload("res://scripts/runtime2d/flute_2d.gd")
const NOTES={"U":KEY_UP,"D":KEY_DOWN,"L":KEY_LEFT,"R":KEY_RIGHT}
var w:Node
var host:Node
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
func place(p:Vector2):
	var a:Node=w.actor
	a.position=p
	a.motion.reset_on_surface(p,0.)
	a.velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a._sync_projection()
	w._gait=0.
func shot(name:String):
	var dir:=OS.get_environment("LUNA_AUDIT_MOVEMENT_PROOF")
	if dir.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir.path_join(name+".png"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://audit_movement_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	var a:Node=w.actor
	var start:=Vector2(560,440)
	place(start)
	w.cam.position_smoothing_enabled=false
	await frames(3)
	var speed_before:Variant=a.get_parameter("speed")
	key(KEY_D,true)
	await frames(roundi(.4*hz))
	var walk_dist:float=a.position.x-start.x
	await shot("01_walk")
	key(KEY_D,false)
	place(start)
	await frames(3)
	key(KEY_Z,true)
	key(KEY_Z,false)
	key(KEY_RIGHT,true)
	await frames(roundi(.4*hz))
	var run_dist:float=a.position.x-start.x
	assert(a.sprinting and run_dist>walk_dist*1.6 and a.get_parameter("speed")==speed_before, str([walk_dist,run_dist]))
	await shot("02_run")
	key(KEY_RIGHT,false)
	key(KEY_Z,true)
	key(KEY_Z,false)
	place(start)
	await frames(3)
	key(KEY_V,true)
	key(KEY_RIGHT,true)
	await frames(roundi(.28*hz))
	assert(not w.observer.luna_eyes_open and a.position.x>start.x+10.)
	await shot("03_eyes_arrow")
	key(KEY_RIGHT,false)
	key(KEY_V,false)
	place(start)
	await frames(3)
	assert(w.hud.activate_tool("flute"))
	key(KEY_E,true)
	await frames(3)
	assert(w.flute.playing)
	var origin:Vector2=a.position
	for n:String in Music.PHRASES["M02"]:
		key(NOTES[n],true)
		key(NOTES[n],false)
		await frames(1)
	assert(w.flute.playing and w.flute.attraction.remaining>0. and w.flute.last_melody=="M02")
	assert(a.position.distance_to(origin)<2.)
	await shot("04_flute")
	key(KEY_E,false)
	await frames(3)
	assert(not w.flute.playing)
	print("PASS AUTHOR AUDIT: actual WASD/arrow keys, V+arrow, sprint ",walk_dist," -> ",run_dist,", immediate flute match; ",hz," ",root.size)
	quit()
