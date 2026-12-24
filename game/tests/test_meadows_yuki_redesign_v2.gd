extends "res://tests/test_meadows_notebook.gd"
## Versioned wallpaper collection and shell controls. Uses real live notebook,
## and optionally captures the same Godot renderer shown to the user.
const WIDTH := 1280
const HEIGHT := 800
var capture := OS.get_environment("YUKI_REDESIGN_CAPTURE")

func _snap(name: String) -> void:
	if capture.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture.path_join(name+".png"))

func _settle() -> void:
	for i in 16: await process_frame

func _test() -> void:
	var w := int(OS.get_environment("YUKI_REDESIGN_WIDTH"))
	var h := int(OS.get_environment("YUKI_REDESIGN_HEIGHT"))
	if w<=0: w=WIDTH
	if h<=0: h=HEIGHT
	root.content_scale_size = Vector2i(w,h)
	root.size = Vector2i(w,h)
	var old := ConfigFile.new()
	old.set_value("desktop","wallpaper",4)
	assert(old.save("user://yuki_desktop.cfg")==OK)
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	assert(book._wallpaper_index == 0)
	assert(book.DEFAULT_WALLPAPER == 0 and book.WALLPAPERS.size()==5)
	for texture in book.WALLPAPERS:
		assert("wallpapers-2026-12-24" in texture.resource_path)
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await process_frame
	for i in 240:
		if book._opening_t<0.0: break
		await process_frame
	assert(book._opening_t<0.0)
	await _settle()
	assert(book._current_wallpaper_name()=="Утро в лаборатории")
	assert(book._desktop_clock.get_theme_font_size("font_size")==21)
	var exit: Button=book._controls["desktop_exit"]
	assert(exit.is_visible_in_tree() and not book._desktop.is_ancestor_of(exit))
	assert(not exit.get_global_rect().intersects(book._desktop.get_global_rect()))
	assert(Rect2(Vector2.ZERO,book.size).encloses(exit.get_rect()))
	book._wm.close_app("scripts")
	await _settle()
	await _snap("01-Desktop")
	for app in ["gallery","wallpaper","messages","notes","trash","console"]:
		book._toggle_desktop_app(app)
		await _settle()
		var win: Control=book._wm.window_for(app)
		assert(is_instance_valid(win) and book._wm.is_open(app))
		assert(book._wm._workspace().grow(0.6).encloses(win.get_rect()),str([app,book._wm._workspace(),win.get_rect()]))
		if app=="messages":
			assert(win.size.x <= 535.0)
		if app=="wallpaper":
			assert(win.body.find_children("*","Button",true,false).size()==5)
			book._choose_wallpaper(4)
			await _settle()
			assert(not book._light_wallpaper())
			book._choose_wallpaper(2)
			await _settle()
			assert(book._current_wallpaper_name()=="Лаборатория над облаками" and book._light_wallpaper())
			await _snap("03-Wallpaper-03")
			book._choose_wallpaper(0)
			await _settle()
		if app=="console":
			book._console.field.text="SET WAND_LEVEL DEVELOPER"
			book._console.field.text_submitted.emit(book._console.field.text)
			await _settle()
			assert(world.access.wand_mode=="DEVELOPER")
		await _snap("App-"+app)
		book._wm.close_app(app)
		await _settle()
	book._toggle_desktop_app("scripts")
	await _settle()
	assert(book._wm.is_open("scripts"))
	await _button(book,"script_examples")
	await _button(book,"example_fox_mirror")
	await _settle()
	assert(book.mode=="edit")
	await _snap("App-editor")
	exit.pressed.emit()
	await process_frame
	assert(not book.visible and not book.has_focus_mode())
	print("YUKI REDESIGN OK — five new wallpapers, migration/default, clock, tool close outside OS, seven real windows and narrow messages")
	world.queue_free()
	await process_frame
	quit(0)
