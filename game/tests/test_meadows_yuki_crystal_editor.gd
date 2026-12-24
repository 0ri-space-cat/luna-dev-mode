extends SceneTree
## The actual F6 notebook: responsive Crystal editor and the same V2 document.
const Session = preload("res://scenes/meadows/meadow_session.tscn")
const Prefs = preload("res://scripts/meadows/meadow_display_preferences.gd")
var cfg := "user://yuki_crystal_%d.cfg" % OS.get_process_id()
var profile := "user://yuki_crystal_%d.json" % OS.get_process_id()
var capture := OS.get_environment("CRYSTAL_CAPTURE")

func _initialize(): call_deferred("_test")
func frames(n: int):
	for i in n: await process_frame

func key(k: Key):
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = k
		event.physical_keycode = k
		event.pressed = pressed
		root.push_input(event,true)

func tap(book, id: String):
	assert(book._controls.has(id),id)
	var button: Button = book._controls[id]
	assert(button.is_visible_in_tree() and not button.disabled,id)
	button.pressed.emit()
	await frames(9)

func snap(name: String):
	if capture.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK)

func verify_layout(book):
	var panel: Control = book._crystal_code_preview.get_parent().get_parent()
	var when: Button = book._controls.when
	var target: Button = book._controls.target
	var result: Button = book._controls.then
	var tools: Button = book._controls.tools_events
	var footer: Control = book._wm.window_for("scripts").footer
	assert(panel.is_visible_in_tree() and not book._crystal_code_preview.editable)
	assert(tools.get_global_rect().end.x < when.get_global_rect().position.x)
	assert(when.get_global_rect().end.x < panel.get_global_rect().position.x)
	assert(when.get_global_rect().end.y < target.get_global_rect().position.y and target.get_global_rect().end.y < result.get_global_rect().position.y)
	assert(not result.get_global_rect().intersects(footer.get_global_rect()),str([result.get_global_rect(),footer.get_global_rect()]))
	assert(not panel.get_global_rect().intersects(footer.get_global_rect()),str([panel.get_global_rect(),footer.get_global_rect()]))
	assert(book._crystal_code_preview.syntax_highlighter is CodeHighlighter)
	assert("WHEN LUNA.JUMP" in book._crystal_code_preview.text and "FOX.JUMP()" in book._crystal_code_preview.text)

func _test():
	root.size = Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	var session := Session.instantiate()
	session.display_path=cfg
	session.profile_path=profile
	root.add_child(session)
	current_scene=session
	await frames(8)
	var world = session.world
	assert(world.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(190)
	var book = world.notebook
	if not book._wm.is_open("scripts"):
		await tap(book,"desktop_scripts")
	await tap(book,"script_examples")
	await tap(book,"example_fox_mirror")
	assert(book.mode == "edit")
	var before: Array = book._draft_signature().duplicate(true)
	for resolution: Vector2i in [Vector2i(1280,800),Vector2i(1024,640)]:
		root.size=resolution
		await frames(14)
		verify_layout(book)
		await snap("Yuki-Crystal-%d"%resolution.x)
	await tap(book,"code")
	assert(book._code.text.contains("WHEN LUNA.JUMP") and book._code.editable)
	await snap("Yuki-Crystal-Code")
	await tap(book,"done")
	assert(book._draft_signature()==before)
	verify_layout(book)
	# Renaming through the real field updates the read-only generated document.
	book._name_entry.text="Лисёнок и Луна"
	book._name_entry.text_changed.emit(book._name_entry.text)
	assert(book._crystal_code_preview.text.contains("Лисёнок и Луна"))
	var win: Control = book._wm.window_for("scripts")
	var saved: Rect2=win.get_rect()
	book._wm._set_rect(win,Rect2(saved.position,Vector2(610,saved.size.y)))
	await frames(12)
	assert(not book._crystal_code_preview.is_visible_in_tree() and book._controls.code.is_visible_in_tree())
	await tap(book,"code")
	assert(book._code.text.contains("Лисёнок и Луна"))
	await tap(book,"done")
	book._wm._set_rect(win,saved)
	await frames(12)
	verify_layout(book)
	await tap(book,"install")
	assert(book.installs==1 and book.installed.BOOK.event_id==world.actor.entity_id)
	for file in [cfg,profile,profile+".bak"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS Crystal 3-panel editor at 1280/1024, actual document preview and round-trip, footer, narrow resize")
	quit()
