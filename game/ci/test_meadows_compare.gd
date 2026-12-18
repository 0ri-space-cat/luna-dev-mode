extends SceneTree

func _initialize() -> void:
	call_deferred("_test")


func _press(key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)


func _test() -> void:
	root.size = Vector2i(1280,800)
	var world = load("res://scenes/meadows/interface_demo.tscn").instantiate()
	root.add_child(world)
	var qa = world.get_node("RenderCompare")
	world.cam.position_smoothing_enabled = false
	world.actor.position = Vector2(585,466)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	world._fox.position = Vector2(672,416)
	world._fox.motion.reset_on_surface(world._fox.position,0.0)
	assert(world._fox.set_parameter("behavior_mode","IDLE"))
	for i in 16: await physics_frame
	assert(world.hud.activate_tool("wand"))
	assert(world._open_ordinary_item(world._fox_cel.get_global_transform_with_canvas().origin))
	world.editor.show_tab("Отношения")
	for i in 12: await process_frame
	_press(KEY_8)
	for i in 12: await process_frame
	assert(root.size == Vector2i(1024,640))
	var panel: Control = world.editor
	var raster := root.get_final_transform()
	var before: Vector2 = raster*qa._panel_transform(panel).origin
	_press(KEY_5)
	var after: Vector2 = raster*qa._panel_transform(panel).origin
	print("Panel A/B ",before," / ",after)
	assert(qa.panel_mode == 1 and after.is_equal_approx(after.round()))
	assert(panel.visible and panel.list.has_node("Relation_LUNA"))
	var sprite: Sprite2D = world._inventory_bodies["DONUT"].get_meta(&"loose_art")
	var shared := sprite.texture
	var src = load("res://assets/meadows_slice/ui/inventory/items/donut.webp")
	var first: Image = qa._variant(src)
	for i in [1,2,0]:
		_press(KEY_6)
		await process_frame
		assert(qa.item_mode == i and sprite.texture == shared and world.hud.art("inventory/items/donut")==shared)
		var im: Image = qa._variant(src)
		assert(im.has_mipmaps() == (i != 2))
		if i == 0: assert(im.get_data() == first.get_data())
		if i == 1: assert(im.get_data() != first.get_data())
		im.clear_mipmaps()
		assert(im.get_data() == src.get_image().get_data())
	_press(KEY_7)
	assert(qa.font_mode == 1 and panel.PIXEL.antialiasing == TextServer.FONT_ANTIALIASING_NONE)
	_press(KEY_0)
	assert(not qa._caption.visible)
	_press(KEY_0)
	assert(qa._caption.visible)
	var field := LineEdit.new()
	panel.add_child(field)
	field.grab_focus()
	_press(KEY_5)
	assert(qa.panel_mode == 1)
	field.release_focus()
	field.queue_free()
	_press(KEY_6)
	_press(KEY_9)
	assert(qa.item_mode == 0 and qa.panel_mode == 0 and qa.font_mode == 0)
	assert(panel.PIXEL.antialiasing == qa._original_aa and qa._variant(src).get_data() == first.get_data())
	_press(KEY_8)
	for i in 12: await process_frame
	assert(root.size == Vector2i(1280,800) and panel.visible)
	world.close_target()
	assert(not panel.visible)
	print("MEADOWS COMPARE OK")
	world.queue_free()
	await process_frame
	quit()
