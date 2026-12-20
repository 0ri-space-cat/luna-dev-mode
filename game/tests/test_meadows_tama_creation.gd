extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.get_environment("TAMA_SMALL") == "1" else Vector2i(1280,800)
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	await process_frame
	var tools = world.utility_artifacts
	assert(world.hud.activate_tool("tamagotchi"))
	await _enter()
	var creator = tools.tama_creation
	assert(creator.visible and not tools.tama_shell.visible and not creator._create.disabled)
	assert(root.get_visible_rect().encloses(creator.get_global_rect()))
	await _proof("Тамагочи — первый запуск.png")
	var id_before: Array = world.entities.list_ids()
	var checks := {}
	for ear in 2:
		for tail in 2:
			await _click(creator._ear_tiles[ear])
			await _click(creator._tail_tiles[tail])
			for coat in 3:
				await _click(creator._coat_tiles[coat])
				assert(creator.appearance.ears == ear and creator.appearance.tail == tail and creator.appearance.coat == coat)
				checks[creator._art.texture.get_image().get_data().hex_encode().sha256_text()] = true
	assert(checks.size() == 12 and world.entities.list_ids() == id_before)
	await _proof("Тамагочи — создание.png")
	creator._pet_name.text = "  "
	creator._pet_name.text_changed.emit("  ")
	assert(creator._create.disabled)
	creator._pet_name.text = "Плюш"
	creator._pet_name.text_changed.emit("Плюш")
	await _click(creator._create)
	assert(not creator.visible and tools.tama_shell.visible and not tools.tama_shell._create.visible)
	var pet = tools.tama_pet.body
	assert(is_instance_valid(pet) and pet.stowed and pet.record.display_name == "Плюш")
	assert(world.entities.get_entity(tools.tama_pet.ID) == pet)
	assert(not tools.tama_pet.create(creator.appearance))
	assert(pet.record.set_parameter("health",80))
	await _click(tools.tama_shell._care.treat)
	assert(int(pet.get_parameter("health")) == 90)
	await _click(tools.tama_shell._care.wash)
	await _click(tools.tama_shell._care.play)
	assert(tools.tama_pet.care.mood >= .95)
	await _proof("Тамагочи — уход.png")
	await _click(tools.tama_shell._toggle)
	assert(not pet.stowed and pet.visible and not tools.has_window())
	assert(pet.position.distance_to(world.actor.position) > 40.0)
	var pos: Vector2 = pet.position
	for i in 45: await physics_frame
	assert(pos.distance_to(pet.position) > 5.0)
	await _proof("Тамагочи — в Лугах.png")
	await _enter()
	assert(tools.tama_shell.visible and not creator.visible)
	await _click(tools.tama_shell._care.sleep)
	assert(pet.sleep_remaining > 0.0)
	await _click(tools.tama_shell._toggle)
	assert(pet.stowed and not tools.has_window())

	world.queue_free()
	await process_frame
	var reopened = Entry.instantiate()
	root.add_child(reopened)
	await physics_frame
	await process_frame
	var reloaded = reopened.utility_artifacts.tama_pet
	assert(is_instance_valid(reloaded.body) and reloaded.body.stowed)
	assert(reloaded.appearance == {"name":"Плюш","ears":1,"tail":1,"coat":2})
	assert(int(reloaded.body.get_parameter("health")) == 90)
	print("MEADOWS TAMAGOTCHI OK: 12 combinations, name, create, all care actions, follow, recall and reload")
	quit()


func _enter() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ENTER
	event.pressed = true
	root.push_input(event,true)
	await process_frame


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


func _proof(filename: String) -> void:
	var out := OS.get_environment("TAMA_CREATION_PROOF")
	if not out.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(out.path_join(filename)) == OK)
