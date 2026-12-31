extends SceneTree
# F5 real scene, physical V press/release, approved rendering and live body.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var fx:Node
var ui:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool,echo:=false,ctrl:=false,physical:=true):
	var e:=InputEventKey.new();e.physical_keycode=k if physical else KEY_NONE;e.keycode=k
	e.pressed=down;e.echo=echo;e.ctrl_pressed=ctrl
	root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func click(p:Vector2):
	var mouse:=InputEventMouseMotion.new();mouse.position=p;root.push_input(mouse,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func shot(name:String)->Image:
	if proof.is_empty() or DisplayServer.get_name()=="headless":return null
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	var still:=root.get_texture().get_image()
	assert(still.save_png(proof.path_join(name+".png"))==OK)
	return still
func mean_color(frame:Image,box:Rect2i)->Vector2:
	var s:=Vector2.ZERO;var n:=0
	for y in range(box.position.y,box.end.y,3):
		for x in range(box.position.x,box.end.x,3):
			var c:=frame.get_pixel(x,y)
			s.x+=maxf(c.r,maxf(c.g,c.b))-minf(c.r,minf(c.g,c.b))
			s.y+=.2126*c.r+.7152*c.g+.0722*c.b
			n+=1
	return s/float(n)
func lid_index()->int:
	var count:=0;var idx:=-1
	for i in 6:
		if w.girl.lids[i].visible:count+=1;idx=i
	assert(count==1)
	return idx
func is_closed()->bool:
	return not g.eyes_open() and g.eye_hold and fx.held and ui.eyes_closed
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_EYES_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;fx=g.eyes;ui=g.hud
	var fox:RigidBody3D
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="fox":fox=b
		else:b.capture()
	var fox_point:=Vector2.INF
	for f in [.5,.4,.7]:
		var p:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*fox.collider.shape.height*f)
		if g.target_fox(p)==fox:fox_point=p;break
	assert(fox_point.is_finite())
	var body_rid:RID=w.player.get_rid()
	var body_shape:Shape3D=w.collider.shape
	assert(g.eyes_open() and not fx.world_filter.visible and not fx.hud_filter.visible)
	var open_frame:=await shot("01-open")
	# Modified shortcut or open large map cannot start physical hold.
	key(KEY_V,true,false,true);key(KEY_V,false,false,true)
	assert(g.eyes_open())
	tap(KEY_M);await frames(1);assert(ui.hud.map_large)
	key(KEY_V,true);await frames(1);assert(g.eyes_open())
	key(KEY_V,false);tap(KEY_M);await frames(1);assert(not ui.hud.map_large)
	var events:Array[bool]=[]
	fx.perception_changed.connect(func(open:bool):events.append(open))
	g.click_goal=w.player.position+Vector3.RIGHT*.7;g.click_run=true
	key(KEY_V,true);key(KEY_V,true,true)
	assert(is_closed() and events==[false] and not g.click_goal.is_finite() and not g.click_run)
	await frames(ceili(hz*.09))
	assert(fx.amount>0. and fx.amount<.65 and fx.world_filter.visible)
	assert(lid_index()>0)
	await shot("02-closing")
	await frames(ceili(hz*.38))
	assert(is_closed() and is_equal_approx(fx.amount,1.) and lid_index()==5)
	assert(not ui.hud.blind_map_hidden and not ui.blind_passages.dark())
	assert(w.player.get_rid()==body_rid and w.collider.shape==body_shape)
	assert(g.target_fox(fox_point)==null)
	click(fox_point);await frames(1);assert(not ui.editor.visible and not g.click_goal.is_finite())
	var closed_frame:=await shot("03-closed-negative")
	if closed_frame!=null:
		var hud_box:=Rect2i(235,84,55,7)
		var world_box:=Rect2i(380,210,520,340)
		var open_hud:=mean_color(open_frame,hud_box)
		var closed_hud:=mean_color(closed_frame,hud_box)
		var open_world:=mean_color(open_frame,world_box)
		var closed_world:=mean_color(closed_frame,world_box)
		print("chroma & luma [HUD open,closed,world open,closed] ",[open_hud,closed_hud,open_world,closed_world])
		assert(open_hud.x>.1 and closed_hud.x<.012 and absf(open_hud.y-closed_hud.y)<.06)
		assert(open_world.x>.1 and closed_world.x<.012 and closed_world.y<open_world.y*.65)
	# Exact focus follows real projected model while moving/jumping.
	var first_focus:Vector2=fx.world_filter.material.get_shader_parameter("focus_uv")
	var origin:Vector3=w.player.position
	Input.action_press("walk_left");await frames(ceili(hz*.4));Input.action_release("walk_left")
	await frames(2)
	assert(w.player.position.x<origin.x-.15 and is_closed() and lid_index()==5)
	var moved_focus:Vector2=fx.world_filter.material.get_shader_parameter("focus_uv")
	assert(first_focus.distance_to(moved_focus)>.015)
	await shot("04-closed-moving")
	tap(KEY_SPACE);await frames(ceili(hz*.14))
	assert(w.player.position.y>origin.y+.1 and lid_index()==5 and w.player.get_rid()==body_rid)
	await shot("05-closed-jumping")
	await frames(hz/2)
	# Real scale of eyes/effect must stay independent of ordinary hourglass.
	g.world_clock.set_pace_scale(.10);await frames(2)
	key(KEY_V,false);await frames(ceili(hz*.12))
	assert(g.eyes_open() and fx.amount>0. and fx.amount<1.)
	await shot("06-reopening")
	await frames(ceili(hz*.29));assert(is_zero_approx(fx.amount) and not fx.world_filter.visible and not fx.hud_filter.visible)
	key(KEY_V,true);await frames(ceili(hz*.4));assert(is_closed() and fx.amount==1. and lid_index()==5)
	g.world_clock.set_pace_scale(1.)
	# Blind Luna cannot reveal hidden UI editors by ordinary portrait click.
	# Key-up is still recognized through the ordinary modal pause menu.
	click(Vector2(82,80));await frames(2)
	assert(not ui.editor.visible and is_closed())
	tap(KEY_ESCAPE);await frames(2);assert(ui.pause_menu.visible)
	await shot("07-held-modal-hud")
	key(KEY_V,false);assert(g.eyes_open())
	key(KEY_V,true);assert(g.eyes_open());key(KEY_V,false)
	tap(KEY_ESCAPE);await frames(2);assert(not ui.editor.visible and not ui.pause_menu.visible)
	# Focus loss clears perceptual latch; Escape opens ordinary color menu.
	key(KEY_V,true);await frames(2);assert(is_closed())
	fx.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert(g.eyes_open())
	key(KEY_V,true);await frames(ceili(hz*.4));assert(is_closed())
	tap(KEY_ESCAPE);await process_frame
	assert(paused and g.eyes_open() and fx.amount==0. and ui.pause_menu.visible)
	key(KEY_V,false);ui.resume_game();await frames(2);assert(not paused)
	await shot("08-open-again")
	assert(events.count(false)==events.count(true))
	print("PASS physical V, six actual eyelids, F6 negative, HUD map, real movement/jump, time pace, editor/focus/pause release, sight gating ",hz)
	quit()
