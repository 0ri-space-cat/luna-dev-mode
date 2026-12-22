extends "res://tests/test_meadows_notebook.gd"
const Meta = preload("res://scripts/skeleton/meta_memory_2d.gd")

func _test() -> void:
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await process_frame
	book._toggle_desktop_app("wallpaper")
	await process_frame
	var win: Control = book._wm.window_for("wallpaper")
	assert(is_instance_valid(win))
	assert(win.body.find_children("*","Button",true,false).size() == 5)
	var original: Texture2D = book._desktop_wallpaper.texture
	book._choose_wallpaper(5)
	assert(book._desktop_wallpaper.texture == original)
	var memory := Meta.new()
	book.configure_wallpaper_reward(memory,memory.select_wallpaper)
	assert(win.body.find_children("*","Button",true,false).size() == 5)
	assert(memory.advance(Meta.MERGE))
	book.configure_wallpaper_reward(memory,memory.select_wallpaper)
	assert(win.body.find_children("*","Button",true,false).size() == 6)
	var buttons: Array[Node] = win.body.find_children("*","Button",true,false)
	assert(buttons[5].tooltip_text == "Лиловый рассвет")
	buttons[5].pressed.emit()
	await process_frame
	assert(memory.wallpaper_selected and book._desktop_wallpaper.texture == memory.unlocked_wallpaper())
	assert(book._current_wallpaper_name() == "Лиловый рассвет")
	buttons = win.body.find_children("*","Button",true,false)
	buttons[1].pressed.emit()
	await process_frame
	assert(not memory.wallpaper_selected and book._desktop_wallpaper.texture == book.WALLPAPERS[1])
	book.configure_wallpaper_reward(null,Callable())
	assert(win.body.find_children("*","Button",true,false).size() == 5)
	world.queue_free()
	await process_frame
	print("Yuki wallpaper app: 5 normal backgrounds, gated sixth, actual desktop selection and reversion")
	quit(0)
