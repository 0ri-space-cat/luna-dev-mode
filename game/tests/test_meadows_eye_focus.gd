extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var host:Node
var w:Node
var hz:=60
var proof:=OS.get_environment("LUNA_EYES_PROOF")
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		w.get_viewport().push_input(e,true)
func focus()->Vector2:
	return w._eye_filter.material.get_shader_parameter("focus_uv")
func assert_projection():
	var art:Sprite2D=w.moon._sprite
	var projected:=art.get_global_transform_with_canvas()*art.get_rect()
	var size:Vector2=w.get_viewport_rect().size
	assert(focus().distance_to(projected.get_center()/size)<.015,str([focus(),projected,size]))
	var radius:float=w._eye_filter.material.get_shader_parameter("focus_radius")
	assert(radius>=w.EYE_MIN_RADIUS-.001 and radius<=w.EYE_MAX_RADIUS+.001)
	assert(w._eye_filter.get_parent().layer==5)
func capture(name:String)->Image:
	if proof.is_empty():return null
	await RenderingServer.frame_post_draw
	var img:Image=host.game_viewport.get_texture().get_image()
	assert(img.save_png(proof.path_join(name+".png"))==OK)
	return img
func average_luma(img:Image,point:Vector2i)->float:
	var sum:=0.
	for y in range(-5,6):
		for x in range(-5,6):
			var color:=img.get_pixelv(point+Vector2i(x,y))
			sum+=color.r*.2126+color.g*.7152+color.b*.0722
	return sum/121.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://eye_focus_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(hz/2)
	w=host.world
	assert(w.observer.luna_eyes_open and not w._eye_filter.visible)
	assert(w.utility_artifacts.configure_camera("LOCKED",""))
	var camera:Vector2=w.cam.position
	await capture("01-open")
	_eye_key(true)
	await frames(ceili(hz*.12))
	assert(w._eye_filter.visible and w._eye_clock>0.0 and w._eye_clock<1.0)
	assert_projection()
	await capture("02-narrowing")
	await frames(ceili(hz*.42))
	assert(is_equal_approx(w._eye_clock,1.0))
	var before:=focus()
	var closed:=await capture("03-closed")
	if closed!=null:
		var ext:=Vector2(closed.get_size())
		var center:=Vector2i(before*ext)
		var far_x:=.92 if before.x<.5 else .08
		var edge:=Vector2i(Vector2(far_x,.48)*ext)
		assert(average_luma(closed,edge)<.05,str([edge,average_luma(closed,edge)]))
		assert(average_luma(closed,center)>.08,str([center,average_luma(closed,center)]))
	w.set_test_input(Vector2.RIGHT)
	await frames(ceili(hz*.35))
	w.set_test_input(Vector2.ZERO)
	await frames(4)
	assert(w.cam.position.is_equal_approx(camera))
	assert(focus().x>before.x+.015,str([before,focus()]))
	assert_projection()
	await capture("04-moving")
	assert(host.set_display_mode("WINDOWED"))
	await frames(5)
	assert_projection()
	assert(host.set_display_mode("FULLSCREEN"))
	await frames(5)
	assert_projection()
	assert(w.save_meadow_profile())
	_eye_key(false)
	await frames(ceili(hz*.12))
	assert(w._eye_filter.visible and w._eye_clock<1.0)
	await frames(ceili(hz*.42))
	assert(not w._eye_filter.visible and is_zero_approx(w._eye_clock))
	assert(w.observer.luna_eyes_open)
	await capture("05-reopened")
	# OS focus loss releases the physical hold, not just the shader.
	_eye_key(true)
	assert(not w.observer.luna_eyes_open and w._eyes_held)
	w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(w.observer.luna_eyes_open and not w._eyes_held)
	await frames(ceili(hz*.42))
	assert(not w._eye_ui_filter.visible and not w._eye_ui_buffer.visible)
	# A brief press/release, even within one frame, never toggles the eyes.
	_eye_key(true)
	_eye_key(false)
	assert(w.observer.luna_eyes_open and not w._eyes_held)
	print("PASS F6 eye focus ",root.size," @",hz)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
