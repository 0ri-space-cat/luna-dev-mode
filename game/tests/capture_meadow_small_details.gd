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
	await _capture("04 — Значки отношений")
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
