extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var cfg: String="user://desktop_sizes_%d.cfg"%OS.get_process_id()
var path: String="user://desktop_sizes_%d.json"%OS.get_process_id()
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
func key(k:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.physical_keycode=k
		e.pressed=pressed
		root.push_input(e,true)
func _test():
	root.size=Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	var s=Session.instantiate()
	s.display_path=cfg
	s.profile_path=path
	root.add_child(s)
	current_scene=s
	await frames(10)
	var w=s.world
	var actor=w.actor
	var visual=w.moon
	var fox=w._fox
	var anchor:Vector2=actor.position
	w.window_limit=false
	w.utility_artifacts.camera_locked=true
	w.game_frame_solid=false
	s.refresh_cursor_limit()
	for n:float in [.5,1.84]:
		# Exercise physically distinct body sizes, not a rescaled desktop image.
		assert(actor.set_parameter("size",n))
		await frames(10)
		var old_scale:Vector2=visual.get_global_transform_with_canvas().get_scale()
		var old_body:float=visual.body_visual_size
		anchor=actor.position
		s._begin_outside(Vector2(100,690),anchor)
		await frames(4)
		assert(s.outside and actor.stowed and visual.get_global_transform_with_canvas().get_scale().is_equal_approx(old_scale))
		assert(is_equal_approx(visual.body_visual_size,old_body))
		# Resize and move only the game frame, then minimize it: none scales Luna.
		s._resize_window(s.frame.size-Vector2(150,80))
		s._move_window(s.frame.position+Vector2(-40,20))
		s._stop_window_drag()
		s.minimize_window(true)
		await frames(8)
		assert(s.minimized and paused and visual.get_parent()==s._outside_layer)
		root.size=Vector2i(1024,640)
		await frames(10)
		assert(Rect2(Vector2.ZERO,s.size).has_point(s._outside_pos))
		assert(is_equal_approx(visual.body_visual_size,old_body) and visual.get_global_transform_with_canvas().get_scale().is_equal_approx(old_scale))
		s.restore_window()
		await frames(8)
		assert(s.outside and not paused and not s.minimized)
		var safe:Vector2=s.safe_return_anchor()
		if not safe.is_finite(): safe=s.safe_return_anchor(false)
		assert(safe.is_finite())
		assert(w.save_meadow_profile())
		var saved:Dictionary=Profile.make(w)
		for entry in saved.world.entities:
			if entry.id==actor.entity_id:
				assert(not entry.stowed and is_equal_approx(float(entry.parameters.get("size",n)),n) if entry.has("parameters") else not entry.stowed)
		key(KEY_HOME)
		await frames(6)
		assert(not s.outside and not actor.stowed and actor==w.actor and visual.get_parent()==actor and not paused)
		assert(is_equal_approx(actor.get_parameter("size"),n) and is_equal_approx(visual.body_visual_size,old_body))
		root.size=Vector2i(1280,800)
		await frames(8)
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS tiny and enlarged Luna, no scale drift, actual display resize, move/minimize, saved safe return")
	quit()
