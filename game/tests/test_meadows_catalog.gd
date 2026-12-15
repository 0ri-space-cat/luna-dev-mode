extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _enter(world: Node) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	world._input(event)

func _test() -> void:
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var catalog = tools.catalog_panel
	var no_tokens: Array[String] = []
	var fake_tokens: Array[String] = ["unapproved"]
	tools._encountered.clear()
	world._fox.hide()
	assert(world.hud.activate_tool("catalog"))
	_enter(world)
	assert(catalog.visible and catalog._summon.disabled and catalog._forms.is_empty())
	tools._summon_from_catalog("fox","glacier",no_tokens)
	assert(not is_instance_valid(tools.summons.pending))
	_enter(world)
	world._fox.show()
	world.actor.position = world._fox.position+Vector2(-105,10)
	for i: int in 18: await physics_frame
	_enter(world)
	assert(catalog.visible and not catalog._summon.disabled and catalog._selected.id == "fox")
	assert(catalog._forms.all(func(form): return form.get("studied",false) and not form.get("boss",false)))
	tools._summon_from_catalog("fox","glacier",fake_tokens)
	assert(not is_instance_valid(tools.summons.pending) and catalog.visible)
	tools._summon_from_catalog("fox","unknown-color",no_tokens)
	assert(not is_instance_valid(tools.summons.pending) and catalog.visible)
	var color: Button
	for button in catalog._colors.get_children():
		if button.tooltip_text == "Снежно-голубой": color = button
	assert(is_instance_valid(color))
	for sibling in color.button_group.get_buttons():
		sibling.set_pressed_no_signal(sibling == color)
	color.pressed.emit()
	assert(catalog._color == "glacier" and catalog._portrait.material != null)
	var proof := OS.get_environment("LUNA_TOOL_PROOF")
	if not proof.is_empty():
		for i: int in 16: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join("01-catalog.png")) == OK)
	catalog._summon.pressed.emit()
	assert(not catalog.visible and world.pause_world.mode.is_empty())
	assert(is_instance_valid(tools.summons.pending) and tools.summons.live_id == "")
	if not proof.is_empty():
		for i: int in 105:
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(proof.path_join("frame-%03d.jpg" % i),.96) == OK)
	else:
		for i: int in 100: await physics_frame
	var born = world.entities.get_entity(tools.summons.live_id)
	assert(is_instance_valid(born) and born != world._fox and born.record.category == "fox")
	assert(world.FIELD.has_point(born.position) and born._is_dry(born.position,0.0) and not born.stowed and born.get_parameter("alive"))
	assert(world._visual_for_target(born.entity_id).coat_palette == &"glacier")
	assert(world._fox_cel.coat_palette == &"original")
	assert(not is_instance_valid(tools.summons.pending))
	print("MEADOWS CATALOG OK: gated discovery, exact palette, safe live summon, original unchanged")
	world.queue_free()
	await process_frame
	quit(0)
