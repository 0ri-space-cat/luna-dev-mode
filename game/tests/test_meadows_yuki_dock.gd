extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
var cfg: String="user://dock_d24_%d.cfg"%OS.get_process_id()
var path: String="user://dock_d24_%d.json"%OS.get_process_id()
var capture:=OS.get_environment("DOCK_CAPTURE")
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await process_frame
func snap(filename:String):
	if capture.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture.path_join(filename+".png"))
func key(k:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.physical_keycode=k
		e.pressed=pressed
		root.push_input(e,true)
func click(p:Vector2):
	var move:=InputEventMouseMotion.new()
	move.position=p
	root.push_input(move,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=pressed
		root.push_input(e,true)
func _test():
	root.size=Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	var s=Session.instantiate()
	s.display_path=cfg
	s.profile_path=path
	root.add_child(s)
	current_scene=s
	await frames(8)
	var w=s.world
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(190)
	var book=w.notebook
	assert(book.has_focus_mode() and book._opening_t<0.0)
	book._wm.close_app("scripts")
	await frames(20)
	var dock=book._desktop_ui.get_node("DesktopDock")
	for resolution in [Vector2i(1280,800),Vector2i(1024,640)]:
		root.size=resolution
		await frames(14)
		var rect:Rect2=book._desktop.get_global_rect()
		var panel:Rect2=dock.get_global_rect()
		assert(rect.encloses(panel) and absf(rect.get_center().x-panel.get_center().x)<4.0, str([rect,panel]))
		assert(book._wm._workspace().end.y<=dock.position.y)
		assert(book._dock_buttons.size()==7 and dock.get_node("DockIcons").get_child_count()==8)
		assert(not book._desktop_ui.has_node("RecycleTitle"))
		for i in book._dock_buttons.size():
			var b:Button=book._dock_buttons[i]
			assert(panel.encloses(b.get_global_rect()) and b.visible and not b.disabled)
			var art:TextureRect=b.get_node("AppStack/AppIcon")
			assert(art.texture!=null and art.size.x>=64.0 and b.get_global_rect().encloses(art.get_global_rect()))
			var label:Label=b.get_node("AppStack/AppLabel")
			assert(b.get_global_rect().encloses(label.get_global_rect()))
		await snap("Yuki-Dock-%d"%resolution.x)
		for app in ["scripts","console","gallery","notes","messages","wallpaper","trash"]:
			var button:Button=book._controls["desktop_"+app]
			click(s.game_rect().position+button.get_global_rect().get_center())
			await frames(16)
			assert(book._wm.active==app and book._wm.is_open(app),app)
			if app=="console": await snap("Yuki-Console-%d"%resolution.x)
			book._wm.close_app(app)
			await frames(13)
			assert(not book._wm.is_open(app))
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS responsive 7-app dock, separate trash, all live apps at 1280 and 1024")
	quit()
