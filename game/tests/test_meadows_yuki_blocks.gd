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
	world.qa_placeholder_cat = true # Explicit test fixture for the legacy CAT script.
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
	assert(root.get_visible_rect().encloses(book._palette.get_global_rect()))
	assert(book._palette.is_ancestor_of(book._controls.spawn))
	await _tap("spawn")
	assert(book.mode == "edit" and book._controls.has("install"))
	await _tap("plus_when")
	assert(book._palette.is_ancestor_of(book._controls.guard_alive))
	_key(world,KEY_ESCAPE)
	assert(book.mode == "edit" and not book._has_guard())
	await _tap("install")
	_key(world,KEY_ESCAPE)
	var donut = world.entities.get_entity("DONUT")
	world.hud.bag_open = true
	_drop(world,donut,_drop_point(world,donut))
	await _settle_item(donut)
	world.hud.bag_open = false
	_aim(world,_art_point(world,"DONUT"))
	assert(world._preview_body(_art_point(world,"DONUT")).entity_id == "DONUT")
	_click(world,_art_point(world,"DONUT"),true)
	assert(book.mode == "transfer" and not book._controls.has("new") and not book._controls.has("install"))
	assert(_count_label(book,"Пончик") == 1 and _count_label(book,"Мои скрипты") == 1)
	await _capture("empty.png")
	await _drag_script(book,"BOOK",false)
	assert(book.installed.size() == 1 and not donut.has_meta("yuki_scripts"))
	# Releasing a script on the card's heading, rather than its drop well,
	# must not silently install it on the donut.
	var title_ribbon: Control = book._controls["return"].get_parent().get_parent()
	assert(not book._drop_zone.get_global_rect().has_point(title_ribbon.get_global_rect().get_center()))
	await _drag_script(book,"BOOK",false,title_ribbon,"Перенос — заголовок.png")
	assert(book.installed.size() == 1 and not donut.has_meta("yuki_scripts"), "The heading is not a drop zone.")
	await _drag_script(book,"BOOK",true,null,"Перенос — ячейка.png")
	assert(book.installed.size() == 2 and donut.has_meta("yuki_scripts"))
	await _capture("installed.png")
	await _drag_script(book,"BOOK")
	assert(book.installed.size() == 2 and book._drop_hint.text == "Уже добавлен")
	await _tap("toggle_DONUT")
	assert(not book.installed.DONUT.enabled and book.installed.BOOK.enabled)
	await _tap("delete_DONUT")
	assert(book.installed.size() == 1 and donut.get_meta("yuki_scripts").is_empty())
	await _drag_script(book,"preset")
	assert(book.mode == "scope_choice")
	_key(world,KEY_ESCAPE)
	assert(book.mode == "transfer" and book.installed.size() == 1)
	await _drag_script(book,"preset")
	await _tap("species_fox")
	await _tap("scope_one")
	_click(world,_art_point(world,world._fox.entity_id),true)
	assert(book.mode == "transfer" and book.installed.size() == 2)
	_key(world,KEY_ESCAPE)
	_key(world,KEY_ENTER)
	await _tap("delete_BOOK")
	await _tap("jump")
	await _tap("target")
	await _tap("species_player")
	await _tap("scope_one")
	_click(world,_art_point(world,"LUNA"),true)
	await _tap("then")
	var field: LineEdit = book._controls.gravity_value
	var slider: HSlider = book._controls.gravity_slider
	slider.value = 1.4
	assert(field.text == "1,4")
	field.text = "4"
	field.text_changed.emit(field.text)
	assert(book._controls.float.disabled)
	field.text = "0,5"
	field.text_changed.emit(field.text)
	assert(is_equal_approx(slider.value,.5))
	await _capture("gravity.png")
	await _tap("float")
	assert(is_equal_approx(book._gravity_value(),.5))
	await _capture("number.png")
	assert(book._controls.then_value.text == "Гравитация меняется на 0,5")
	assert(not book._controls.has("inline_gravity"))
	await _tap("then")
	field = book._controls.gravity_value
	assert(field.text == "0,5")
	field.text = "1.2"
	field.text_changed.emit(field.text)
	await _tap("float")
	assert(is_equal_approx(book._gravity_value(),1.2))
	await _tap("then")
	field = book._controls.gravity_value
	field.text = "0,5"
	field.text_changed.emit(field.text)
	await _tap("float")
	assert(is_equal_approx(book._gravity_value(),.5))
	await _tap("code")
	assert(book._code.text.contains("0.5"))
	await _tap("done")
	await _tap("install")
	_key(world,KEY_ESCAPE)
	_key(world,KEY_SPACE)
	assert(world.actor.gravity_scale == .5)
	for frame in 64:
		await physics_frame
	assert(world.actor.motion.elevation > 95 and world.actor.motion.vertical_speed < 0)
	for frame in 70:
		await physics_frame
	assert(world.actor.motion.grounded)
	_key(world,KEY_ENTER)
	await _tap("toggle_BOOK")
	assert(world.actor.gravity_scale == 1)
	world.queue_free()
	await process_frame
	print("YUKI BLOCKS OK")
	quit()
