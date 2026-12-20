extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Kit = preload("res://scripts/meadows/meadow_tama_kit.gd")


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
	await _open_tool()
	var creator = tools.tama_creation
	assert(creator.visible and not tools.tama_shell.visible and not creator._create.disabled)
	assert(root.get_visible_rect().encloses(creator.get_global_rect()))
	await _proof("Тамагочи — кошачья форма.png")
	var id_before: Array = world.entities.list_ids()
	for tab in Kit.SLOTS.size():
		await _click(creator._tabs[tab])
		var slot: String = Kit.SLOTS[tab]
		var seen := {}
		for i in Kit.PARTS[slot].size():
			await _click(creator._tiles[i])
			assert(creator.appearance[slot] == i and creator._tiles[i].button_pressed)
			var art: Image = creator._art.texture.get_image()
			assert(not art.is_empty())
			seen[art.get_data().hex_encode().sha256_text()] = true
		assert(seen.size() == Kit.PARTS[slot].size())
	assert(world.entities.list_ids() == id_before)

	# Independently mixed silhouette: deer head + cat ears + deer hooves + antlers.
	var forest := {"head":1,"ears":0,"body":4,"tail":4,"legs":3,"horns":1}
	for tab in Kit.SLOTS.size():
		await _click(creator._tabs[tab])
		await _click(creator._tiles[forest[Kit.SLOTS[tab]]])
	await _proof("Тамагочи — лесолень.png")
	await _click(creator._tabs[6])
	await _click(creator._swatches[3])
	var old: String = creator.appearance.paint
	await _click_at(creator._hue,.58)
	await _click_at(creator._saturation,.28)
	await _click_at(creator._tone,.88)
	await create_timer(.11).timeout
	assert(creator.appearance.paint != old and creator._pending < 0.0)
	for slot in Kit.SLOTS: assert(creator.appearance[slot] == forest[slot])
	await _proof("Тамагочи — общий цвет.png")
	creator._pet_name.text_changed.emit("  ")
	assert(creator._create.disabled)
	creator._pet_name.text = "Лесолень"
	creator._pet_name.text_changed.emit(creator._pet_name.text)
	var expected: Dictionary = Kit.clean(creator.appearance)
	await _click(creator._create)
	assert(not creator.visible and tools.tama_shell.visible and not tools.tama_shell._create.visible)
	var pet = tools.tama_pet.body
	assert(is_instance_valid(pet) and pet.stowed and pet.record.display_name == "Лесолень")
	assert(world.entities.get_entity(tools.tama_pet.ID) == pet)
	assert(not tools.tama_pet.create(creator.appearance))
	assert(pet.record.set_parameter("health",80))
	await _click(tools.tama_shell._care.treat)
	assert(int(pet.get_parameter("health")) == 90)
	await _click(tools.tama_shell._care.wash)
	await _click(tools.tama_shell._care.play)
	assert(tools.tama_pet.care.mood >= .95)
	await _proof("Тамагочи — уход за лесоленем.png")
	await _click(tools.tama_shell._care.treat)
	assert(int(pet.get_parameter("health")) == 100)
	await _click(tools.tama_shell._toggle)
	assert(not pet.stowed and pet.visible and not tools.has_window())
	assert(pet.position.distance_to(world.actor.position) > 40.0)
	var pos: Vector2 = pet.position
	for i in 45: await physics_frame
	assert(pos.distance_to(pet.position) > 5.0)
	await _proof("Тамагочи — лесолень в Лугах.png")
	await _open_tool()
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
	assert(reloaded.appearance == expected)
	assert(int(reloaded.body.get_parameter("health")) == 100)
	var legacy := Kit.clean({"name":"Плюш","ears":1,"tail":1,"coat":2})
	assert(not legacy.is_empty() and not Kit.composite(legacy).get_image().is_empty())
	print("MEADOWS TAMAGOTCHI OK: six separate slots, every module, dye, care, follow, recall, reload and legacy appearance")
	quit()


func _open_tool() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ENTER
	event.pressed = true
	root.push_input(event,true)
	await process_frame


func _click(control: Control) -> void:
	await _click_at(control,.5)


func _click_at(control: Control, unit: float) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	var box := control.get_global_rect()
	event.position = box.position+box.size*Vector2(unit,.5)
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
