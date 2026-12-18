extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var world: Node
var proof := OS.get_environment("MEADOW_DETAIL_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _capture(name: String) -> void:
	for i in 12:
		await process_frame
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.get_environment("MEADOW_SMALL_COMPACT")=="1" else Vector2i(1280,800)
	world = Entry.instantiate()
	root.add_child(world)
	world.cam.position_smoothing_enabled = false
	world.actor.position = Vector2(585,466)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	world._fox.position = Vector2(672,416)
	world._fox.motion.reset_on_surface(world._fox.position,0.0)
	assert(world._fox.set_parameter("behavior_mode","IDLE"))
	for i in 16: await physics_frame
	_key(KEY_I)
	assert(world.hud.bag_open and world.hud._map_player_icon.visible)
	await _capture("01 — Инвентарь и мини-карта")
	_key(KEY_I)
	_click(world.hud.tool_center())
	assert(world.hud.wheel_open)
	await _capture("02 — Колесо и стихии")
	_click(world.hud.screen(world.hud.wheel_center()))
	assert(world.hud.catalog_open)
	await _capture("03 — Каталог инструментов")
	_key(KEY_ESCAPE)
	assert(world.hud.activate_tool("wand"))
	var target: Sprite2D = world._fox_cel
	assert(world._open_ordinary_item(target.get_global_transform_with_canvas().origin))
	world.editor.show_tab("Отношения")
	var raster := root.get_final_transform()
	assert(is_equal_approx(raster.x.length()*world.editor.scale.x,1.0))
	var pixel_origin: Vector2 = raster*world.editor.position
	assert(pixel_origin.is_equal_approx(pixel_origin.round()))
	var snapped: Vector2 = raster*world.editor.position.round()
	assert(snapped.is_equal_approx(pixel_origin))
	assert(world.editor._art_origin.material == world.editor._footer_material)
	for tile in world.editor._tab_tiles.values():
		assert(tile.material == world.editor._tab_material)
	var editor_rect: Rect2 = world.editor.get_global_rect()
	assert(root.get_visible_rect().encloses(editor_rect))
	for child: Node in world.editor.list.get_children():
		var value := child.get_node_or_null("RelationValue") as OptionButton
		if value == null: continue
		var font := value.get_theme_font("font")
		var points := value.get_theme_font_size("font_size")
		for i in value.item_count:
			assert(font.get_string_size(value.get_item_text(i),HORIZONTAL_ALIGNMENT_LEFT,-1,points).x < value.size.x-32.0)
	await _capture("04 — Значки отношений")
	# Round in device pixels before cropping. At 0.8x the logical transform
	# can return 642.99994 for 643, which Rect2i would truncate to 642.
	var bounds: Rect2 = raster*world.editor.get_global_rect()
	var pane := Rect2i(bounds.position.round(),bounds.size.round()).grow(6)
	assert(pane.position + Vector2i(6,6) == Vector2i(pixel_origin.round()))
	assert(pane.size == Vector2i(330,422))
	if not proof.is_empty():
		var frame := root.get_texture().get_image()
		assert(frame.get_size() == root.size and Rect2i(Vector2i.ZERO,root.size).encloses(pane))
		var native := frame.get_region(pane)
		assert(native.save_png(proof.path_join("Отношения — нативный фрагмент.png"))==OK)
	var original := root.size
	root.size = Vector2i(1024,640) if original.x==1280 else Vector2i(1280,800)
	for i in 12: await process_frame
	assert(is_equal_approx(root.get_final_transform().x.length()*world.editor.scale.x,1.0))
	root.size = original
	for i in 12: await process_frame
	world.editor.show_tab("Разум")
	await _capture("05 — Параметры и глифы")
	world.close_target()
	assert(world.hud.activate_tool("bestiary"))
	_key(KEY_ENTER)
	assert(world.utility_artifacts.field_guide.visible)
	await _capture("06 — Иконки бестиария")
	_key(KEY_ESCAPE)
	assert(not world.utility_artifacts.field_guide.visible)
	print("MEADOW SMALL DETAILS QA OK — inventory, minimap, wheel, catalog, relations, parameter glyphs, bestiary")
	world.queue_free()
	await process_frame
	quit(0)
