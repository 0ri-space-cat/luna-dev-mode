extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _key(world: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	world._input(event)


func _capture(name: String) -> void:
	var directory := OS.get_environment("LUNA_TOOL_PROOF")
	if directory.is_empty():
		return
	for i: int in 10: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png")) == OK)


func _test() -> void:
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	assert(is_instance_valid(tools))
	assert(world.hud.activate_tool("hourglass"))
	_key(world,KEY_ENTER)
	assert(tools.clock_panel.visible and world.world_clock.mode == "NORMAL")
	await _capture("01 — Песочные часы")
	tools.clock_panel._buttons["SLOW"].pressed.emit()
	assert(world.world_clock.mode == "SLOW")
	await physics_frame
	await physics_frame
	assert(world._fox.world_motion_scale == .5 and world.actor.world_motion_scale == 1.0)
	var water: float = world._water_seconds
	for i: int in 12: await physics_frame
	var slow: float = world._water_seconds-water
	tools.clock_panel._buttons["FAST"].pressed.emit()
	water = world._water_seconds
	for i: int in 12: await physics_frame
	assert(world._water_seconds-water > slow * 3.8 and world._fox.world_motion_scale == 2.0)
	tools.clock_panel._buttons["NORMAL"].pressed.emit()
	_key(world,KEY_ESCAPE)
	assert(not tools.has_window() and world.world_clock.mode == "NORMAL")
	assert(world.hud.activate_tool("lantern"))
	await process_frame
	await process_frame
	assert(tools.lantern_sprite.visible and not tools.lantern_light.enabled)
	_key(world,KEY_Q)
	assert(tools.lantern_light.enabled and not tools.has_window())
	await _capture("02 — Фонарь Тоффи")
	_key(world,KEY_Q)
	assert(not tools.lantern_light.enabled)
	assert(world.hud.activate_tool("compass"))
	_key(world,KEY_Q)
	await physics_frame
	await physics_frame
	assert(world.actor.world_gravity_multiplier == .5 and tools.compass_caption() == "Слабее")
	assert(not tools.has_window())
	_key(world,KEY_Q)
	_key(world,KEY_Q)
	_key(world,KEY_Q)
	await physics_frame
	await physics_frame
	assert(world.actor.world_gravity_multiplier == 1.0)
	assert(world.hud.activate_tool("wand"))
	assert(tools.preview("scanner"))
	assert(tools.scanner_panel.visible and world.pause_world.mode == "editor")
	assert(tools.scanner_panel._take.disabled and tools.scanner_panel._give.disabled)
	assert(not world.hud.visible)
	assert(tools.scanner_panel._target_rows.get_child_count() == 4)
	assert(tools.scanner_panel._bank_rows.get_child_count() == 16)
	await _capture("03 — Сканер Ори")
	_key(world,KEY_ESCAPE)
	assert(not tools.has_window() and world.pause_world.mode.is_empty() and world.hud.visible)
	assert(tools.preview("tamagotchi"))
	assert(tools.tama_shell.visible and world.pause_world.mode == "editor")
	await _capture("04 — Тамагочи Леи")
	tools.tama_shell.edit_requested.emit()
	assert(tools.tama_studio.visible and not tools.tama_shell.visible and tools.tama_studio._apply.disabled)
	await _capture("07 — Мастерская Тамагочи")
	_key(world,KEY_ESCAPE)
	assert(not tools.tama_studio.visible and tools.tama_shell.visible)
	_key(world,KEY_ESCAPE)
	assert(not tools.has_window() and world.pause_world.mode.is_empty())
	assert(tools.preview("catalog") and tools.catalog_panel.visible)
	await _capture("05 — Каталог Ори")
	_key(world,KEY_ESCAPE)
	assert(tools.preview("lab") and tools.lab_panel.visible)
	assert(tools.lab_panel._result.text == "Каменное зелье" and tools.lab_panel._brew.disabled)
	await _capture("06 — Лаборатория Мии")
	_key(world,KEY_ESCAPE)
	assert(not tools.has_window() and world.pause_world.mode.is_empty())
	assert(tools.preview("stamp") and tools.stamp_panel.visible and tools.stamp_panel._select.disabled)
	await _capture("08 — Штамп реальности")
	_key(world,KEY_ESCAPE)
	assert(not tools.has_window() and world.pause_world.mode.is_empty())
	print("MEADOWS ARTIFACTS OK — pace affects world not player, live lantern switch, scanner and care visual test modes")
	world.queue_free()
	await process_frame
	quit(0)
