extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var cfg: String="user://meta_window_%d.cfg"%OS.get_process_id()
var save_path: String="user://meta_window_%d.json"%OS.get_process_id()
func _initialize(): call_deferred("_test")
func frames(n: int):
	for i in n: await physics_frame
func click(p: Vector2):
	var m:=InputEventMouseMotion.new()
	m.position=p
	root.push_input(m,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=pressed
		root.push_input(e,true)
func save_switch(s, field: String):
	var editor=s.world.editor
	var toggle: Control=editor.controls[field]
	click(s.game_rect().position+toggle.get_global_rect().get_center())
	await frames(2)
	for b in editor.get_children():
		if b is Button and b.tooltip_text=="Сохранить":
			click(s.game_rect().position+b.get_global_rect().get_center())
			await frames(2)
			return
	assert(false,"Save button unavailable")
func press(k: Key):
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.physical_keycode=k
		e.pressed=pressed
		root.push_input(e,true)
func drag(start: Vector2,end: Vector2):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=start
	root.push_input(e,true)
	await frames(2)
	for i in 12:
		var m:=InputEventMouseMotion.new()
		m.position=start.lerp(end,(i+1)/12.)
		root.push_input(m,true)
		await frames(1)
	e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=end
	e.pressed=false
	root.push_input(e,true)
	await frames(3)
func drive_to(s, target: Vector2, max_frames: int=600):
	for i in max_frames:
		if s._outside_pos.distance_to(target)<9 or not s.outside: break
		s.world.set_test_input(s._outside_pos.direction_to(target))
		await frames(1)
		if s._tear_fall>=0.0: break
	s.world.set_test_input(Vector2.ZERO)
	await frames(2)
func _test():
	root.size=Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	var s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(10)
	var w=s.world
	var actor=w.actor
	var records=w.entities.list_ids()
	assert(w.window_limit and w.game_frame_solid)
	var original: Vector2=s.frame.position
	await drag(s.title_bar.position+Vector2(220,15),s.title_bar.position+Vector2(110,15))
	assert(s.frame.position==original and w.window_limit)
	_aim_action(s.game_rect().position+w.luna_screen(),KEY_H)
	await frames(4)
	assert(w._target=="PLAYER_CURSOR")
	await save_switch(s,"WINDOW_LIMIT")
	assert(not w.window_limit)
	await frames(2)
	assert(s.desktop_unlocked())
	var original_extent: Vector2=s.frame.size
	var previous_actor: Vector2=w.actor.position
	var resize_from: Vector2=s._resize_rect().get_center()
	await drag(resize_from,resize_from-Vector2(185,100))
	await frames(5)
	assert(s.frame.size.x<original_extent.x-120 and s.frame.size.y<original_extent.y-60)
	assert(Vector2(s.game_viewport.size).distance_to(s.frame.size)<2.0 and w.actor.position.distance_to(previous_actor)<4.0)
	var resize_back:Vector2=s._resize_rect().get_center()
	await drag(resize_back,resize_back+Vector2(185,100))
	await frames(5)
	assert(s.frame.size.distance_to(original_extent)<3)
	var fox=w._fox
	var old_fox: Vector2=fox.position
	await drag(s.title_bar.position+Vector2(220,15),s.title_bar.position+Vector2(20,15))
	assert(s.frame.position.x<original.x-100.0)
	assert(fox.position.distance_to(old_fox)>4.0)
	print("DRAG ",old_fox," -> ",fox.position," cursor ",s.frame.position)
	await drag(s.title_bar.position+Vector2(220,15),s.title_bar.position+Vector2(420,15))
	assert(s.frame.position.x>=original.x-4)
	# Recover from the intentional knockdown before interacting with tools.
	await frames(120)
	# Lock the actual camera using the carried camera tool.
	assert(w.hud.activate_tool("camera"))
	assert(w.utility_artifacts.toggle_camera())
	assert(w.hud.activate_tool("wand"))
	await frames(4)
	var locked: Vector2=w.cam.position
	w.set_test_input(Vector2.RIGHT,true)
	await frames(350)
	w.set_test_input(Vector2.ZERO)
	await frames(6)
	var foot:Vector2=w.luna_screen()
	print("EDGE ",foot," viewport ",s.game_viewport.size," actor ",actor.position," camera ",w.cam.position)
	assert(w.cam.position==locked and not s.outside)
	assert(foot.x>s.game_viewport.size.x-65 and foot.x<s.game_viewport.size.x)
	var edge:=Vector2(s.game_viewport.size.x-5,foot.y)
	_aim_action(s.game_rect().position+edge,KEY_H)
	await frames(3)
	assert(w._target=="GAME_FRAME")
	await save_switch(s,"GAME_FRAME")
	assert(not w.game_frame_solid)
	var screen_scale: Vector2=w.moon.get_global_transform_with_canvas().get_scale()
	var body_size: float=w.moon.body_visual_size
	w.set_test_input(Vector2.RIGHT,true)
	for i in 100:
		await frames(1)
		if s.outside: break
	w.set_test_input(Vector2.ZERO)
	await frames(2)
	assert(s.outside and not paused and actor.stowed and w.actor==actor and w.moon.get_parent()==s._outside_layer)
	assert(w.moon.get_global_transform_with_canvas().get_scale().is_equal_approx(screen_scale))
	assert(is_equal_approx(w.moon.body_visual_size,body_size))
	print("OUTSIDE ",s._outside_pos," frame ",s.game_rect()," scale ",screen_scale)
	# Close with the cursor, save, and still retain the same walking Luna.
	# Full-size Luna walks around the bottom, then approaches the red
	# control from the left with her upper body, not by shrinking her sprite.
	await drive_to(s,Vector2(s.game_rect().end.x+8,s.game_rect().end.y+38))
	await drive_to(s,Vector2(s.game_rect().position.x-45,s.game_rect().end.y+38))
	await drive_to(s,Vector2(s.game_rect().position.x-40,310))
	press(KEY_E)
	await frames(3)
	print("CLOSE ",s.closed," pos ",s._outside_pos," button ",s.window_buttons[0].get_global_rect().get_center()," outside ",s.outside," tear ",s._tear_fall," in void ",s.in_meta_test_space)
	assert(s.closed and s.outside and not s.frame.visible and Profile.has_save(save_path))
	await drive_to(s,s.desktop.tear_rect().get_center())
	await frames(85)
	assert(s.in_meta_test_space and s.outside and w.moon.visible)
	assert(w.moon.get_global_transform_with_canvas().get_scale().is_equal_approx(screen_scale))
	await drive_to(s,s._reverse_tear_rect().get_center())
	await frames(85)
	assert(not s.in_meta_test_space and s.outside and w.moon.visible)
	assert(w.moon.get_global_transform_with_canvas().get_scale().is_equal_approx(screen_scale))
	# Reopen by walking Luna to the actual desktop app icon and interacting.
	await drive_to(s,s.desktop.buttons[0].get_global_rect().get_center()+Vector2(0,100))
	press(KEY_E)
	await frames(4)
	assert(not s.closed and s.outside and not paused and actor.stowed)
	# Walk around the edge, then back into the open window.
	await drive_to(s,Vector2(110,s.game_rect().position.y+220))
	w.set_test_input(Vector2.RIGHT)
	for i in 150:
		await frames(1)
		if not s.outside: break
	w.set_test_input(Vector2.ZERO)
	await frames(4)
	assert(not s.outside and not paused and w.actor==actor and w.moon.get_parent()==actor and records==w.entities.list_ids())
	assert(not w.window_limit and not w.game_frame_solid)
	assert(w.moon.get_global_transform_with_canvas().get_scale().is_equal_approx(screen_scale))
	for file in [save_path,save_path+".bak",cfg]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS cursor boundary, actual window drag, locked frame hack and real walk, closed-world continuity, two-way tear, same Luna and safe return")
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
