extends "res://tests/test_meadows_yuki_blocks.gd"
## Playable alpha: existing Weightlessness program, built with the 04B visual controls.


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	book = world.notebook
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await _tap("new")
	assert(book._toolbox_tab == "events" and book._controls.has("tool_jump"))
	assert(book._controls.tools_events.icon == book.APPROVED_TOOL_ART.events)
	assert(book._controls.tools_creatures.get_global_rect().position.y > book._controls.tool_jump.get_global_rect().position.y)
	await _capture("01 — События.png")
	await _tap("tool_jump")
	await _tap("target")
	await _tap("species_player")
	await _tap("scope_one")
	_click(world,_art_point(world,"LUNA"),true)
	_click(world,_art_point(world,"LUNA"),false)
	await _tap("tools_parameters")
	var gravity: Button = book._controls.tool_gravity_scale
	var scroll := gravity.get_parent().get_parent() as ScrollContainer
	scroll.ensure_control_visible(gravity)
	await process_frame
	await _tap("tool_gravity_scale")
	book._controls.gravity_slider.value = 0.0
	await _tap("float")
	assert(book._controls.then_value.text == "Гравитация меняется на 0",book._controls.then_value.text)
	assert(not book._controls.has("inline_gravity"))
	await _tap("tools_parameters")
	await _tap("tools_events")
	await _capture("02 — Невесомость.png")
	await _tap("install")
	assert(book.installs == 1 and book.runs == 0)
	_key(world,KEY_ESCAPE)
	assert(world.actor.gravity_scale == 1.0)
	_key(world,KEY_SPACE)
	assert(book.runs == 1 and is_zero_approx(world.actor.gravity_scale))
	for i in 12:
		await physics_frame
	assert(not world.actor.motion.grounded)
	await _capture("03 — Луна в воздухе.png")
	_key(world,KEY_ENTER)
	await _tap("toggle_BOOK")
	assert(world.actor.gravity_scale == 1.0)
	print("YUKI 04B OK — accordion, original PNG, single-line card, real jump, restore")
	world.queue_free()
	await process_frame
	quit(0)
