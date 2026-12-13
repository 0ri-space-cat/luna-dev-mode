extends "res://tests/test_meadows_notebook.gd"
## Exercise the actual GuiInput hit regions, especially the separate palette.
var book: Control


func _tap(id: String) -> void:
	await process_frame
	await process_frame
	var button: Button = book._controls[id]
	var point := button.get_global_rect().get_center()
	assert(button.is_visible_in_tree() and root.get_visible_rect().has_point(point),id)
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	for pressed in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click,true)
		await process_frame
	await process_frame
	await process_frame


func _test() -> void:
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	book = world.notebook
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await _tap("new")
	var bounds: Rect2 = book._shell.get_global_rect()
	await _tap("then")
	assert(book.mode == "action_choice")
	assert(book._shell.get_global_rect() == bounds)
	assert(not book._palette.get_global_rect().intersects(bounds))
	assert(book._palette.is_ancestor_of(book._controls.spawn))
	await _tap("spawn")
	assert(book.mode == "edit" and book._controls.has("install"))
	await _tap("condition")
	assert(book._palette.is_ancestor_of(book._controls.guard_alive))
	_key(world,KEY_ESCAPE)
	assert(book.mode == "edit" and not book._has_guard())
	await _tap("install")
	_key(world,KEY_ESCAPE)
	var donut = world.entities.get_entity("DONUT")
	world.hud.bag_open = true
	_drop(world,donut,_drop_point(world,donut))
	world.hud.bag_open = false
	_aim(world,_art_point(world,"DONUT"))
	_key(world,KEY_E)
	await _tap("then")
	await _tap("wake")
	var draft: String = book.source
	await _tap("library")
	assert(not book._controls.has("toggle_BOOK") and not book._controls.has("new"))
	await _tap("cats")
	assert(book.host_id == "DONUT" and book.installed.size() == 1)
	_key(world,KEY_ESCAPE)
	assert(book.mode == "edit" and book.source == draft and book.host_id == "DONUT")
	assert(book.installed.size() == 1 and not donut.has_meta("yuki_scripts"))
	await _tap("library")
	await _tap("cats")
	await _tap("install")
	assert(book.installed.size() == 2 and donut.has_meta("yuki_scripts"))
	world.queue_free()
	await process_frame
	print("YUKI BLOCKS OK")
	quit()
