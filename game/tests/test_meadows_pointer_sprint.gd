extends SceneTree
# Real mouse/key routing with the actual player and auto route.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func click(p:Vector2,double:=false):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=down
		e.double_click=double and down
		w.get_viewport().push_input(e,true)
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var h=Session.instantiate()
	h.profile_path="user://pointer_sprint_%d.json"%OS.get_process_id()
	h.display_path=h.profile_path+".cfg"
	root.add_child(h)
	current_scene=h
	await frames(9)
	w=h.world
	w.cam.position_smoothing_enabled=false
	var a:Node=w.actor
	var start:=Vector2(560,440)
	var goal:=Vector2(735,440)
	place(a,start)
	place(w._fox,Vector2(765,520))
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w.hud.activate_tool("wand"))
	await frames(4)
	var p:Vector2=w.get_viewport().get_canvas_transform()*goal
	key(KEY_Z,true)
	key(KEY_Z,false)
	assert(w._run_toggled)
	click(p)
	assert(w.click_walk.active and not w.click_walk.running)
	await frames(roundi(.35*hz))
	var walk_dist:float=a.position.distance_to(start)
	var walk_stamina:float=w.stamina
	assert(walk_dist>5. and is_equal_approx(walk_stamina,100.))
	# User keys override immediately even before the next physics step.
	key(KEY_A,true)
	assert(not w.click_walk.active and not w.click_walk.running)
	key(KEY_A,false)
	place(a,start)
	await frames(3)
	w.stamina=100.
	p=w.get_viewport().get_canvas_transform()*goal
	click(p)
	click(p,true)
	assert(w.click_walk.active and w.click_walk.running)
	await frames(roundi(.35*hz))
	var run_dist:float=a.position.distance_to(start)
	assert(run_dist>walk_dist*1.6 and w.stamina<99.,"run must really be faster and consume stamina: %s"%str([walk_dist,run_dist,w.stamina]))
	key(KEY_UP,true)
	assert(not w.click_walk.active and not w.click_walk.running)
	key(KEY_UP,false)
	place(a,start)
	await frames(3)
	p=w.get_viewport().get_canvas_transform()*goal
	click(p)
	assert(w.click_walk.active and not w.click_walk.running)
	# An intervening ordinary click on another point is not a double run.
	var other:Vector2=w.get_viewport().get_canvas_transform()*(goal+Vector2(-35,20))
	click(other,true)
	assert(w.click_walk.active and not w.click_walk.running)
	key(KEY_D,true)
	assert(not w.click_walk.active)
	key(KEY_D,false)
	print("PASS pointer walk versus sprint, actual displacement/stamina, immediate WASD interrupt ",hz," ",root.size," ",walk_dist,"/",run_dist)
	quit()
