extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Properties = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var catalog = tools.catalog_panel
	assert(tools.preview("catalog"))
	await process_frame
	await process_frame
	assert(catalog._deck.visible and not catalog._settings.visible and catalog._open_card.text == "Выбрать")
	assert(catalog._forms.map(func(row): return row.id) == ["fox","turtle","chibi_luna","toffi","leya"])
	assert(catalog._cards.size() == 5 and catalog._tokens.is_empty())
	var folder := OS.get_environment("MEADOWS_DECK5_PROOF")
	await _capture(folder,"Каталог — пять форм")
	var next: Panel = catalog._cards.turtle
	var start := next.position
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = next.get_global_transform_with_canvas() * Vector2(245,134)
	root.push_input(click,true)
	assert(catalog._selected.id == "turtle" and not catalog._settings.visible)
	assert(catalog._deck_motion != null and catalog._deck_motion.is_running())
	for i in 27:
		await process_frame
		if OS.has_environment("MEADOWS_DECK5_FRAMES") and not folder.is_empty():
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(folder.path_join("deck5-%03d.png" % i)) == OK)
	assert(catalog._cards.turtle == next and start.distance_to(next.position) > 80.0)
	assert(not catalog._deck_motion.is_running())
	catalog._step(-1)
	catalog._open_card.pressed.emit()
	assert(catalog._settings.visible and catalog._bank_row.visible)
	assert(catalog._tokens.is_empty() and catalog._abilities.get_child_count() == Properties.ROWS.size())
	assert(catalog._abilities.columns == 6 and catalog._abilities.get_child(0).custom_minimum_size == Vector2(54,54))
	await _capture(folder,"Каталог — настройки и полный банк")
	var button: Button = catalog._abilities.get_child(0)
	for i in catalog._abilities.get_child_count():
		var card = catalog._abilities.get_child(i)
		var labels: Array = Properties.ROWS.values()[i]
		var tooltip: Control = card._make_custom_tooltip(card.tooltip_text)
		assert(tooltip.get_child(0).get_child(0).text == labels[0])
		assert(tooltip.get_child(0).get_child(1).text == labels[1])
		tooltip.free()
	if not folder.is_empty():
		var hover := InputEventMouseMotion.new()
		hover.position = button.get_global_rect().get_center()
		root.warp_mouse(hover.position)
		root.push_input(hover,true)
		await create_timer(.65).timeout
		await _capture(folder,"Каталог — описание свойства")
	button.button_pressed = true
	assert(catalog._tokens == ["REVIEW_FLY"])
	assert(catalog.return_to_deck() and not catalog._bank_row.is_visible_in_tree())
	assert(world.actor.record.get_component("ABILITY_BANK").is_empty() and not is_instance_valid(tools.summons.pending))
	print("MEADOWS CATALOG DECK OK: five forms, animated pointer selection, full bank, no modules granted")
	quit()


func _capture(path: String,name: String) -> void:
	if path.is_empty():
		return
	for i in 16: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(name+".png")) == OK)
