extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	assert(tools.preview("tamagotchi_create"))
	var creator = tools.tama_creation
	await process_frame
	assert(creator.visible and not tools.tama_shell.visible and creator._create.disabled)
	assert(root.get_visible_rect().encloses(creator.get_global_rect()))
	var id_before: Array = world.entities.list_ids()
	var body: Texture2D = creator._body_art.texture
	var crop: Rect2 = creator._body_art.get_rect()
	var out := OS.get_environment("TAMA_CREATION_PROOF")
	for ear in 2:
		for tail in 2:
			await _click(creator._ear_tiles[ear])
			await _click(creator._tail_tiles[tail])
			assert(creator._ear == ear and creator._tail == tail)
			assert(creator._ear_art.texture == creator.EARS[ear] and creator._tail_art.texture == creator.TAILS[tail])
			assert(creator._body_art.texture == body and creator._body_art.get_rect() == crop)
			if not out.is_empty():
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(out.path_join("Создание питомца — %s%s.png" % [ear+1,tail+1])) == OK)
	assert(world.entities.list_ids() == id_before)
	await _click(creator._close)
	assert(not creator.visible and not tools.has_window())
	assert(tools.preview("tamagotchi") and not tools.tama_shell._create.visible and not creator.visible)
	print("MEADOWS TAMAGOTCHI CREATION OK: four layer combinations, same torso anchor, no creature spawned")
	quit()


func _click(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event,true)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release,true)
	await process_frame
