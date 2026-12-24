extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Rain = preload("res://scripts/meadows/pink_rain.gd")

func _initialize() -> void:
	call_deferred("_test")


func _capture(name: String) -> void:
	var dir := OS.get_environment("MEADOWS_CAT_PROOF")
	if not dir.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(dir.path_join(name)) == OK)


func _test() -> void:
	var world = Entry.instantiate()
	world.qa_placeholder_cat = true
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var catalog = tools.catalog_panel
	# Meet a real cat created by the game, not a row injected into the catalog.
	assert(world.notebook._spawn_cat("QA_CAT_ORIGINAL"))
	for i: int in 8:
		await physics_frame
	assert(tools._encountered.has("cat"))
	assert(world.hud.activate_tool("catalog"))
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	world._input(enter)
	assert(catalog.visible)
	for i in catalog._filtered.size():
		if catalog._selected.id == "cat":
			break
		catalog._step(1)
	catalog._open_card.pressed.emit()
	assert(catalog._settings.visible)
	assert(catalog._selected.id == "cat")
	catalog._size_slider.value = 1.6
	catalog._speed_slider.value = .0
	for i: int in 10:
		await process_frame
	await _capture("01 — Выбор в каталоге.png")
	catalog._summon.pressed.emit()
	assert(not catalog.visible and is_instance_valid(tools.summons.pending))
	var print_art: Sprite2D = tools.summons.pending
	var print_transform := print_art.global_transform
	var rain: Rain = print_art.get_child(0)
	rain.set_process(false)
	rain.advance(Rain.LENGTH + .01)
	for i: int in 3:
		await physics_frame
	var cat = world.entities.get_entity(tools.summons.live_id)
	assert(is_instance_valid(cat) and cat.record.category == "cat" and cat.get_parameter("alive"))
	assert(is_equal_approx(cat.body_size,1.6) and is_zero_approx(float(cat.get_parameter("speed"))))
	var cat_art: Sprite2D = world._visual_for_target(cat.entity_id)
	assert(cat_art.global_transform.is_equal_approx(print_transform), "The creature matches its final print.")
	await _capture("02 — Живая кошка.png")
	var before := cat_art.scale.x
	assert(world.hud.activate_tool("wand"))
	assert(world._open_ordinary_item(world._hack_pick_rect(cat).get_center()) and world._target == cat.entity_id)
	assert(world.commit_target(cat.entity_id,{"size":.7}))
	# BODY_SIZE now animates with a spring instead of snapping in three ticks.
	for i: int in 90:
		if is_equal_approx(cat_art.scale.x / before, .7 / 1.6):
			break
		await physics_frame
	assert(is_equal_approx(cat_art.scale.x / before, .7 / 1.6), "Wand size must also change the visible cat.")
	cat.jump()
	for i: int in 8:
		await physics_frame
	assert(cat.motion.elevation > 5.0)
	assert(is_equal_approx(cat_art.position.y + cat.motion.elevation, -28.0 * cat.body_size),
		"The cat art rises with the body instead of sticking to the grass.")
	assert(is_equal_approx(world.entities.get_entity("QA_CAT_ORIGINAL").body_size,1.0))
	await _capture("03 — Взлом и прыжок.png")
	print("MEADOWS CATALOG CAT OK — encountered, printed, resized via the wand, projected jump")
	world.queue_free()
	await process_frame
	quit(0)
