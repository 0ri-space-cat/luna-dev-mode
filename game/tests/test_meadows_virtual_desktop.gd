extends SceneTree
const Session = preload("res://scenes/meadows/meadow_session.tscn")
const Prefs = preload("res://scripts/meadows/meadow_display_preferences.gd")
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
const MENU = "res://scenes/meadows/alpha_title.tscn"
var prefs_path := "user://desktop_test_%d.cfg"%OS.get_process_id()
var save_path := "user://desktop_test_%d.json"%OS.get_process_id()
func _initialize(): call_deferred("_test")
func _frames(n: int):
	for i in n: await process_frame
func _mouse(p: Vector2):
	var m:=InputEventMouseMotion.new()
	m.position=p
	root.push_input(m,true)
	for pressed: bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=pressed
		root.push_input(e,true)
func _key(k: Key):
	for pressed: bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.physical_keycode=k
		e.pressed=pressed
		root.push_input(e,true)
func _test():
	root.size=Vector2i(1280,800)
	assert(Prefs.read_mode(prefs_path)=="FULLSCREEN")
	assert(Prefs.write_mode("WINDOWED",prefs_path))
	assert(not Prefs.write_mode("LOCKED",prefs_path))
	var shell:=Session.instantiate()
	shell.display_path=prefs_path
	shell.profile_path=save_path
	root.add_child(shell)
	current_scene=shell
	await _frames(8)
	assert(shell.display_mode=="WINDOWED" and shell.desktop.visible)
	var w:Node=shell.world
	var actor=w.actor
	var clock:int=w.world_clock.minute_of_day()
	var desktop=shell.desktop
	assert(desktop.buttons.size()==4 and desktop.buttons[0].tooltip_text=="LUNA: DEV MODE")
	# The upper menu bar and colored window controls are real, not decoration.
	assert(desktop.tabs.map(func(b):return b.text)==["Игра","Вид","Окна"])
	assert(shell.window_buttons.map(func(b):return b.tooltip_text)==["Закрыть игру","Свернуть","Развернуть"])
	assert(w.window_limit and not shell.desktop_unlocked())
	_mouse(desktop.tabs[2].get_global_rect().get_center())
	await _frames(2)
	assert(not desktop.is_menu_open())
	_mouse(shell.game_rect().position+w.luna_screen())
	await _frames(3)
	assert(w._target=="PLAYER_CURSOR" and w.editor.visible)
	assert(w.commit_target("PLAYER_CURSOR",{"WINDOW_LIMIT":false}))
	await _frames(2)
	assert(shell.desktop_unlocked() and not w.window_limit)
	_mouse(desktop.tabs[2].get_global_rect().get_center())
	await _frames(2)
	assert(desktop.is_menu_open() and paused and desktop.menu_items.size()==4)
	_mouse(desktop.menu_items[1].get_global_rect().get_center())
	await _frames(2)
	assert(not desktop.is_menu_open() and desktop.is_app_open() and paused)
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(not desktop.is_app_open() and not paused)
	_mouse(shell.window_buttons[1].get_global_rect().get_center())
	await _frames(2)
	assert(shell.minimized and not shell.frame.visible and paused and desktop.visible and w.actor==actor)
	_mouse(desktop.buttons[0].get_global_rect().get_center())
	await _frames(2)
	assert(not shell.minimized and shell.frame.visible and not paused and w.actor==actor)
	_mouse(shell.window_buttons[0].get_global_rect().get_center())
	await _frames(2)
	assert(paused and desktop.is_app_open() and desktop._heading.text=="Закрыть игру?")
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(not paused and not desktop.is_app_open())
	# Switching via the menu is the same virtual setting, not host fullscreen.
	var native_mode := root.mode
	_mouse(desktop.tabs[1].get_global_rect().get_center())
	await _frames(2)
	assert(desktop.is_menu_open() and paused)
	_mouse(desktop.menu_items[0].get_global_rect().get_center())
	await _frames(2)
	assert(shell.display_mode=="FULLSCREEN" and not paused and root.mode==native_mode and not desktop.visible)
	assert(shell.set_display_mode("WINDOWED"))
	await _frames(2)
	# Colored green control performs the same safe virtual maximize operation.
	_mouse(shell.window_buttons[2].get_global_rect().get_center())
	await _frames(2)
	assert(shell.display_mode=="FULLSCREEN" and root.mode==native_mode and w.actor==actor)
	assert(shell.set_display_mode("WINDOWED"))
	await _frames(2)
	clock=w.world_clock.minute_of_day()

	_mouse(desktop.buttons[1].get_global_rect().get_center())
	await _frames(2)
	assert(desktop.is_app_open() and paused and is_instance_valid(desktop._note))
	# The actual text widget, not the game viewport, receives printable keys.
	var letter:=InputEventKey.new()
	letter.keycode=KEY_A
	letter.physical_keycode=KEY_A
	letter.unicode=97
	letter.pressed=true
	root.push_input(letter,true)
	await _frames(2)
	assert(desktop._note.text=="a")
	desktop._note.text="Наблюдение: лиса у ручья."
	await _frames(5)
	assert(w.actor==actor and w.world_clock.minute_of_day()==clock)
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(not desktop.is_app_open() and not paused and Prefs.read_notes(prefs_path)=="Наблюдение: лиса у ручья.")
	_mouse(desktop.buttons[2].get_global_rect().get_center())
	await _frames(2)
	assert(desktop.is_app_open() and desktop._heading.text=="Сообщения")
	_key(KEY_ESCAPE)
	await _frames(2)
	_mouse(desktop.buttons[3].get_global_rect().get_center())
	await _frames(2)
	assert(paused and w._pause_menu.visible and w._pause_menu._settings)
	var inside: Vector2=shell.game_rect().position+w._pause_menu._buttons[0].get_global_rect().get_center()
	_mouse(inside)
	await _frames(3)
	assert(shell.display_mode=="FULLSCREEN" and not desktop.visible and Prefs.read_mode(prefs_path)=="FULLSCREEN" and paused)
	_mouse(shell.game_rect().position+w._pause_menu._buttons[0].get_global_rect().get_center())
	await _frames(3)
	assert(shell.display_mode=="WINDOWED" and desktop.visible and Prefs.read_mode(prefs_path)=="WINDOWED" and paused)
	_key(KEY_ESCAPE)
	await _frames(3)
	assert(paused and not w._pause_menu._settings)
	_mouse(desktop.buttons[0].get_global_rect().get_center())
	await _frames(3)
	assert(not paused and w.actor==actor)
	# Settings replaces Continue and the exit to title remains the final item.
	_mouse(desktop.tabs[0].get_global_rect().get_center())
	await _frames(2)
	assert(desktop.menu_items.map(func(b):return b.text)==["Настройки","Сохранить…","Загрузить…","Выход в меню"])
	_mouse(desktop.menu_items[0].get_global_rect().get_center())
	await _frames(2)
	assert(paused and w._pause_menu.visible and w._pause_menu._settings)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(not paused)
	w.mana=47.0
	_mouse(desktop.tabs[0].get_global_rect().get_center())
	await _frames(2)
	_mouse(desktop.menu_items[1].get_global_rect().get_center())
	await _frames(2)
	assert(paused and w._pause_menu._status=="Сохранено" and Profile.has_save(save_path))
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(not paused)
	w.mana=20.0
	_mouse(desktop.tabs[0].get_global_rect().get_center())
	await _frames(2)
	_mouse(desktop.menu_items[2].get_global_rect().get_center())
	await _frames(2)
	assert(paused and w._pause_menu._confirm_load)
	_mouse(shell.game_rect().position+w._pause_menu._buttons[1].get_global_rect().get_center())
	await _frames(5)
	var restored=current_scene
	assert(restored.scene_file_path=="res://scenes/meadows/meadow_session.tscn" and restored.display_mode=="WINDOWED")
	assert(restored.world.get_viewport()==restored.game_viewport and restored.world.mana>=47.0)
	assert(Prefs.read_notes(prefs_path)=="Наблюдение: лиса у ручья.")
	assert(not restored.world.window_limit and restored.desktop_unlocked())
	var restored_actor=restored.world.actor
	_mouse(restored.window_buttons[0].get_global_rect().get_center())
	await _frames(3)
	assert(restored.desktop.is_app_open() and paused)
	var close: Button
	for child in restored.desktop._content.get_children():
		for b in child.get_children():
			if b is Button and b.text=="Сохранить и закрыть": close=b
	assert(is_instance_valid(close))
	_mouse(close.get_global_rect().get_center())
	await _frames(5)
	assert(restored.closed and not restored.frame.visible and paused)
	_mouse(restored.desktop.buttons[0].get_global_rect().get_center())
	await _frames(5)
	assert(not restored.closed and is_instance_valid(restored._title_menu) and paused)
	_mouse(restored._title_menu._buttons[0].get_global_rect().get_center())
	await _frames(5)
	assert(not paused and not is_instance_valid(restored._title_menu) and restored.world.actor==restored_actor)
	for file in [prefs_path,save_path,save_path+".bak"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS real session, menu tabs, colored window controls, four desktop apps, notes persistence, pause/display, same world, restored checkpoint")
	quit()
