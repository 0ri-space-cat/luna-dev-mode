extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var cfg: String="user://live_desktop_%d.cfg"%OS.get_process_id()
var save_path: String="user://live_desktop_%d.json"%OS.get_process_id()
var s
var w
var capture:=OS.get_environment("LIVE_DESKTOP_CAPTURE")
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
func snap(name:String):
	if capture.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture.path_join(name+".png"))
func mouse(p:Vector2,button:int=0):
	var e:InputEvent
	if button==0:
		e=InputEventMouseMotion.new()
		e.position=p
	else:
		e=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=button==1
	root.push_input(e,true)
func click(p:Vector2):
	mouse(p)
	mouse(p,1)
	mouse(p,2)
func key(k:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k
		e.keycode=k
		e.pressed=pressed
		root.push_input(e,true)
func _test():
	root.size=Vector2i(1024,640) if OS.get_environment("LIVE_SMALL")=="1" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(10)
	w=s.world
	var actor=w.actor
	var fox=w._fox
	var visual=w.moon
	var anchor:Vector2=actor.position
	var initial_scale:Vector2=visual.get_global_transform_with_canvas().get_scale()
	_aim_action(s.game_rect().position+w.luna_screen(),KEY_H)
	await frames(4)
	assert(w._target=="PLAYER_CURSOR")
	assert(w.commit_target("PLAYER_CURSOR",{"WINDOW_LIMIT":false}))
	await frames(5)
	assert(s.desktop_unlocked())
	# The complete physical edge route is covered by test_meadows_meta_window.
	# Here exercise post-exit states with the actual same registered entity.
	s._begin_outside(Vector2(110,680 if root.size.y>650 else 530),anchor)
	await frames(4)
	assert(s.outside and not paused and actor.stowed and not actor.visible and visual.get_parent()==s._outside_layer)
	assert(w._visual_for_target("LUNA")==null and actor.get_world_location_id()=="")
	assert(visual.get_global_transform_with_canvas().get_scale().is_equal_approx(initial_scale))
	# Try moving Luna outside and sending game actions at the same time.
	var at:Vector2=visual.position
	var t:float=w.world_clock._day_minute
	var water:float=w._water_seconds
	var hp:int=actor.get_parameter("health")
	var fox_at:Vector2=fox.position
	w.set_test_input(Vector2.UP)
	await frames(24)
	w.set_test_input(Vector2.ZERO)
	await frames(65)
	assert(s.outside and visual.position.distance_to(at)>12.0 and actor.position==anchor)
	assert(w.world_clock._day_minute>t and w._water_seconds>water)
	var modifier:=InputEventKey.new()
	modifier.keycode=KEY_SHIFT
	modifier.physical_keycode=KEY_SHIFT
	modifier.pressed=true
	root.push_input(modifier,true)
	key(KEY_Q)
	modifier.pressed=false
	root.push_input(modifier,true)
	key(KEY_SPACE)
	click(s.game_rect().position+Vector2(100,120))
	await frames(4)
	assert(w._target.is_empty() and not actor.motion.vertical_speed and actor.get_parameter("health")==hp)
	print("LIVE CLOCK ",t," -> ",w.world_clock._day_minute," fox ",fox_at," -> ",fox.position)
	await snap("01-live-outside")
	# The unoccupied game window is still shakeable from the desktop.
	var p:Vector2=s.title_bar.position+Vector2(220,15)
	fox.position=Vector2(650,475)
	fox.motion.reset_on_surface(fox.position,0.0)
	fox._impulse_velocity=Vector2.ZERO
	fox.set_parameter("behavior_mode","IDLE")
	var outside_at:Vector2=visual.position
	mouse(p,1)
	await frames(2)
	for i in 4:
		mouse(p-Vector2(112,0))
		await frames(3)
		mouse(p+Vector2(20,0))
		await frames(3)
	mouse(p+Vector2(20,0),2)
	await frames(8)
	assert(fox.has_meta("window_stagger") and w._fox_cel.pose=="knockdown" and absf(w._fox_cel.rotation)<.01)
	assert(actor.position==anchor and visual.position==outside_at and not actor.has_meta("window_stagger"))
	await snap("02-fox-falls")
	await frames(100)
	assert(not fox.has_meta("window_stagger"))
	await snap("03-recovery")
	# Scenic icons do not open apps or freeze the world while Luna is outside.
	t=w.world_clock._day_minute
	for i in [1,2,3]:
		click(s.desktop.buttons[i].get_global_rect().get_center())
		await frames(10)
		assert(not s.desktop.is_app_open() and not paused)
	assert(w.world_clock._day_minute>t)
	# Explicit settings/pause is still actionable from the desktop; only the
	# world and external movement freeze, not the operating-system character.
	click(s.desktop.tabs[0].get_global_rect().get_center())
	await frames(3)
	click(s.desktop.menu_items[0].get_global_rect().get_center())
	await frames(3)
	assert(paused and w._pause_menu.visible and w._pause_menu._settings)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	await frames(5)
	assert(not paused and not w._pause_menu.visible and s.outside)
	# Resize from the exterior itself, without a delayed impulse.
	var extent:Vector2=s.frame.size
	var resize:Vector2=s._resize_rect().get_center()
	mouse(resize,1)
	mouse(resize-Vector2(110,75))
	await frames(5)
	mouse(resize-Vector2(110,75),2)
	await frames(8)
	assert(s.frame.size.x<extent.x-90 and not fox.has_meta("window_stagger"))
	resize=s._resize_rect().get_center()
	mouse(resize,1)
	mouse(resize+Vector2(110,75))
	await frames(5)
	mouse(resize+Vector2(110,75),2)
	await frames(5)
	assert(s.frame.size.distance_to(extent)<3 and s.outside)
	s.minimize_window(true)
	t=w.world_clock._day_minute
	fox_at=fox.position
	await frames(50)
	assert(s.minimized and paused and w.world_clock._day_minute==t and fox.position==fox_at)
	s.restore_window()
	await frames(30)
	assert(not s.minimized and not paused and w.world_clock._day_minute>t)
	# Closing preserves the live world's new state. Reopening does not create
	# a second Luna and resumes the same clock/simulation.
	assert(s.close_virtual_game(true))
	t=w.world_clock._day_minute
	await frames(30)
	assert(s.closed and paused and w.world_clock._day_minute==t and Profile.has_save(save_path))
	s.reopen_window()
	await frames(25)
	assert(s.outside and not s.closed and not paused and w.world_clock._day_minute>t and w.actor==actor)
	# An animal can occupy the previously empty anchor while the player is
	# gone; ensure the restored physical body returns to a safe nearby spot.
	fox.position=anchor
	fox.motion.reset_on_surface(anchor,0.0)
	fox._impulse_velocity=Vector2.ZERO
	await frames(2)
	key(KEY_HOME)
	await frames(5)
	assert(not s.outside and not paused and not actor.stowed and actor.visible and visual.get_parent()==actor and w.actor==actor)
	assert(actor.position.distance_to(fox.position)>=actor.foot_radius()+fox.foot_radius()-.7)
	assert(actor.position.distance_to(anchor)<100.0)
	assert(visual.get_global_transform_with_canvas().get_scale().is_equal_approx(initial_scale))
	await snap("04-return")
	for f in [save_path,save_path+".bak",cfg]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS live desktop world, absent Luna, shake, pause/reopen, safe return")
	quit()

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
