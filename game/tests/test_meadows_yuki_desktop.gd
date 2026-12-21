extends "res://tests/test_meadows_notebook.gd"
## Runs the Notebook item from the actual Meadows scene and checks its desktop and inline deletion.


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var notebook = world.notebook
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await process_frame
	await process_frame
	assert(notebook.mode == "home" and _count_label(notebook,"Ноутбук") == 1)
	assert(notebook._controls.has("preset") and notebook._controls.has("new"))
	assert(notebook._shell.get_global_rect().end.x <= root.size.x)
	await _capture("01 — Рабочий стол.png")
	await _button(notebook,"close_app")
	assert(not notebook._controls.has("preset") and notebook._desktop_app.is_empty())
	await _capture("01б — Свёрнутая программа.png")
	await _button(notebook,"desktop_scripts")
	assert(notebook._controls.has("preset") and not notebook._controls.has("start_scripts"))
	await _button(notebook,"desktop_notes")
	assert(notebook._desktop_app == "notes" and _count_label(notebook,"Заметки") > 0)
	assert(_count_label(notebook,"Пончик в лесу") > 0)
	var notes := notebook.find_child("YukiJournalApp",true,false) as Control
	assert(notes != null)
	for note in notes.find_children("*","Button",true,false):
		if note.tooltip_text == "Двойной всплеск":
			note.pressed.emit()
			break
	await process_frame
	await process_frame
	assert(_count_label(notebook,"Двойной всплеск") >= 2)
	await _capture("03 — Заметки Юки.png")
	await _button(notebook,"desktop_messages")
	assert(notebook._desktop_app == "messages" and _count_label(notebook,"Сообщения") > 0)
	var journal := notebook.find_child("YukiJournalApp",true,false) as Control
	assert(journal != null)
	var oni_tab: Button
	for control in journal.find_children("*","Button",true,false):
		if control.text == "Они": oni_tab = control
	assert(oni_tab != null)
	oni_tab.pressed.emit()
	await process_frame
	assert(_count_label(notebook,"11 из 10.") == 1)
	await process_frame
	for label in journal.find_children("*","Label",true,false):
		if label.text == "11 из 10.":
			var bubble := label.get_parent() as PanelContainer
			assert(bubble != null and bubble.size.x < journal.size.x * .48,"A short reply must not expand across the conversation.")
	await _capture("04 — Сообщения Юки.png")
	for id in ["desktop_copies","task_copies","start_copies"]:
		assert(not notebook._controls.has(id))
	await _button(notebook,"desktop_trash")
	assert(notebook._desktop_app == "trash" and _count_label(notebook,"Корзина") > 0)
	var trash := notebook.find_child("YukiJournalApp",true,false) as Control
	assert(trash != null)
	trash._select_trash(1)
	await process_frame
	assert(_count_label(trash,"SPAWN CAT") == 1 and _count_label(trash,"TIME_OF_DAY NIGHT") == 1)
	await _capture("05 — Корзина.png")
	await _button(notebook,"desktop_gallery")
	assert(notebook._desktop_app == "gallery" and _count_label(notebook,"Призма у водопада") == 1)
	var gallery := notebook.find_child("YukiJournalApp",true,false) as Control
	for thumb in gallery.find_children("*","Button",true,false):
		if thumb.tooltip_text == "Озеро Дубликатов":
			thumb.pressed.emit()
			break
	await process_frame
	await process_frame
	assert(_count_label(notebook,"Озеро Дубликатов") == 1)
	await _button(notebook,"desktop_wallpaper")
	assert(notebook._desktop_app == "wallpaper")
	for i in 5:
		assert(notebook._controls.has("wallpaper_" + str(i)))
	var prefs := ConfigFile.new()
	prefs.load(notebook.DESKTOP_PREFS)
	var starting_wall: int = notebook._wallpaper_index
	assert(starting_wall == prefs.get_value("desktop","wallpaper",notebook.DEFAULT_WALLPAPER))
	var next_wall := (starting_wall + 1) % 5
	await _button(notebook,"wallpaper_" + str(next_wall))
	assert(notebook._wallpaper_index == next_wall)
	assert(prefs.load(notebook.DESKTOP_PREFS) == OK and prefs.get_value("desktop","wallpaper") == next_wall)
	await _button(notebook,"wallpaper_" + str(starting_wall))

	_key(world,KEY_ESCAPE)
	_key(world,KEY_ENTER)
	await process_frame
	await process_frame
	assert(notebook._controls.has("preset"), "Every open starts the Scripts program, regardless of the previous app.")
	await _button(notebook,"task_scripts")
	assert(not notebook._controls.has("preset"))
	await _button(notebook,"task_scripts")
	assert(notebook._controls.has("preset"))
	await _button(notebook,"new")
	assert(notebook.mode == "edit")
	var face := (notebook._controls.when as Button).get_theme_stylebox(&"normal") as StyleBoxFlat
	assert(face != null and face.bg_color.r > .7,"Block fills keep their rendered colour.")
	await _button(notebook,"plus_when")
	await _button(notebook,"guard_alive")
	assert(not notebook._controls.has("guard_IS_ALIVE"))
	await _button(notebook,"plus_when")
	var chip: Button = notebook._controls.guard_IS_ALIVE
	var remove: Button = notebook._controls.remove_guard_IS_ALIVE
	assert(remove.get_parent() == chip and not remove.visible)
	if DisplayServer.get_name() == "headless":
		chip.mouse_entered.emit()
	else:
		var enter := InputEventMouseMotion.new()
		enter.position = chip.get_global_rect().get_center()
		root.push_input(enter,true)
		await process_frame
	assert(remove.visible and chip.get_global_rect().encloses(remove.get_global_rect()))
	await _capture("02 — Удаление условия.png")
	if DisplayServer.get_name() != "headless":
		var exit := InputEventMouseMotion.new()
		exit.position = Vector2(8,8)
		root.push_input(exit,true)
		await process_frame
		assert(not remove.visible)
		chip.mouse_entered.emit()
	await _button(notebook,"remove_guard_IS_ALIVE")
	assert(not notebook._has_guard() and not notebook._controls.has("remove_guard_IS_ALIVE"))
	print("YUKI DESKTOP OK — actual entry, shortcuts, taskbar and inline delete")
	world.queue_free()
	await process_frame
	quit()
