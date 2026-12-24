extends "res://tests/test_meadows_notebook.gd"
## Also supports NOTEBOOK_CAPTURE screenshots from the actual game entry.


func _drag_block(book: Control, from_id: String, to_id: String) -> void:
	var source_button: Button = book._controls[from_id]
	var scroll := source_button.get_parent().get_parent() as ScrollContainer
	scroll.ensure_control_visible(source_button)
	await process_frame
	var start := source_button.get_global_rect().get_center()
	var dest: Vector2 = book._controls[to_id].get_global_rect().get_center()
	var aim := InputEventMouseMotion.new()
	aim.position = start
	root.push_input(aim,true)
	await process_frame
	_gui_click(start,true)
	for i in range(1,12):
		var motion := InputEventMouseMotion.new()
		motion.position = start.lerp(dest,float(i)/11.0)
		motion.relative = (dest-start)/11.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		await process_frame
	_gui_click(dest,false)
	await process_frame
	await process_frame


func _gui_click(point: Vector2, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.position = point
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	click.pressed = down
	root.push_input(click,true)


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	var world := Entry.instantiate()
	world.qa_placeholder_cat = true
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	var donut = world.entities.get_entity("DONUT")
	assert(world.hud.activate_tool("laptop"))
	world.hud.bag_open = true
	_drop(world,donut,_drop_point(world,donut))
	world.hud.bag_open = false
	_key(world,KEY_ENTER)
	await process_frame
	await process_frame
	await _capture("01 — Ноутбук.png")
	await _button(book,"new")
	await _button(book,"tools_creatures")
	await _drag_block(book,"tool_cat","target")
	assert(book.mode == "scope_choice" and book._species == "cat", "A real GUI drag opened the species scope.")
	assert(book._controls.has("scope_world") and book._controls.has("scope_screen") and not book._controls.has("scope_one"))
	await _capture("02 — Вид и охват.png")
	await _button(book,"scope_world")
	assert(book.target_id.is_empty() and book._scopes == [{"species":"cat","scope":"world"}])
	await _button(book,"tools_objects")
	await _drag_block(book,"tool_DONUT","when")
	assert(book.host_id == "DONUT")
	await _button(book,"tools_parameters")
	await _drag_block(book,"tool_size","then")
	assert(book.mode == "action_choice" and book._selected == "size")
	book._controls.slider.value = .6
	await _button(book,"apply")
	await _button(book,"plus_when")
	await _button(book,"guard_alive")
	if not OS.get_environment("NOTEBOOK_CAPTURE").is_empty():
		await _button(book,"plus_when")
		var pointer := InputEventMouseMotion.new()
		pointer.position = book._controls.guard_IS_ALIVE.get_global_rect().get_center()
		root.push_input(pointer,true)
		await process_frame
		assert(book._controls.remove_guard_IS_ALIVE.visible)
		_key(world,KEY_ESCAPE)
	await _capture("03 — Редактор.png")
	await _button(book,"install")
	assert(book.installed.DONUT.recipients.is_empty())
	_key(world,KEY_ESCAPE)
	assert(book._spawn_cat("NOTEBOOK_LOCAL_CAT") and book._spawn_cat("NOTEBOOK_OTHER_CAT"))
	var local = world.entities.get_entity("NOTEBOOK_LOCAL_CAT")
	var other = world.entities.get_entity("NOTEBOOK_OTHER_CAT")
	other.location_id = "NOTEBOOK_TEST_DISTANT"
	book.on_dropped(donut)
	assert(is_equal_approx(local.get_parameter("size"),.6) and is_equal_approx(other.get_parameter("size"),.6))
	book.installed.DONUT.scopes[0].scope = "screen"
	assert(local.set_parameter("size",1.0) and other.set_parameter("size",1.0))
	book.on_dropped(donut)
	assert(is_equal_approx(local.get_parameter("size"),.6) and is_equal_approx(other.get_parameter("size"),1.0))
	assert(book._spawn_cat("NOTEBOOK_FUTURE_CAT"))
	var newcomer = world.entities.get_entity("NOTEBOOK_FUTURE_CAT")
	book.on_dropped(donut)
	assert(is_equal_approx(newcomer.get_parameter("size"),.6),"Resolve matching cats at the event, not at script creation.")
	print("YUKI WORKBENCH OK — dragging, unavailable exact target, dynamic world versus screen")
	world.queue_free()
	await process_frame
	quit(0)
