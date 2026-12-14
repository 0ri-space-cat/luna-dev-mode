extends "res://tests/capture_yuki.gd"


func _hold(count: int) -> void:
	if DisplayServer.get_name() == "headless":
		for i in count:
			await process_frame
	else:
		await super._hold(count)


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	world = Entry.instantiate()
	world.qa_turtle_enabled = true
	root.add_child(world)
	await physics_frame
	# QA creature stays live; the unrelated palette is not part of this capture.
	world._turtle_palette_panel.queue_free()
	book = world.notebook
	var donut = world.entities.get_entity("DONUT")
	assert(world.hud.activate_tool("laptop"))
	world.hud.bag_open = true
	_drop(world,donut,_drop_point(world,donut))
	world.hud.bag_open = false
	_key(world,KEY_ENTER)
	await _hold(15)
	await _press("preset")
	await _hold(10)
	await _press("when")
	await _press("drop_event")
	await _hold(12)
	_click(world,_art_point(world,"DONUT"),true)
	await _hold(8)
	await _press("target")
	await _hold(14)
	await _press("species_fox")
	await _press("scope_one")
	_click(world,_art_point(world,world.FOX_ID),true)
	_click(world,_art_point(world,world.FOX_ID),false)
	await _hold(12)
	await _press("plus_target")
	await _hold(14)
	await _press("species_turtle")
	await _press("scope_one")
	_click(world,_art_point(world,world.TURTLE_ID),true)
	_click(world,_art_point(world,world.TURTLE_ID),false)
	await _hold(16)
	await _press("plus_then")
	await _hold(35)
	assert(not book._controls.has("field_run_up_distance"))
	assert(root.get_visible_rect().encloses(book._palette.get_global_rect()))
	await _press("field_size")
	await _hold(8)
	for i in 5:
		book._controls.slider.value = 1.0 - (i+1)*.1
		await _hold(3)
	await _press("apply")
	await _hold(25)
	await _press("plus_when")
	await _press("guard_alive")
	await _press("plus_when")
	await _press("guard_awake")
	assert(not book._controls.has("guard_IS_ALIVE") and not book._controls.has("guard_IS_ASLEEP"))
	await _press("plus_when")
	assert(book._controls.has("guard_IS_ALIVE") and book._controls.has("guard_IS_ASLEEP"))
	_key(world,KEY_ESCAPE)
	await _hold(24)
	await _press("code")
	assert(book._code.text.contains("AND SET ACTOR.SIZE = 0.5"))
	assert(book._code.text.contains("AND ACTOR.IS_ASLEEP = OFF"))
	await _hold(22)
	await _press("done")
	await _press("install")
	assert(book.installed.DONUT.recipients == [world._fox,world._turtle])
	await _hold(14)
	_key(world,KEY_ESCAPE)
	await _hold(8)
	world.hud.bag_open = true
	await _hold(5)
	var slot: int = world.hud.items.find("")
	var empty: Vector2 = world.hud.screen(world.hud.slot_rect(slot).get_center())
	_click(world,_art_point(world,"DONUT"),true)
	_aim(world,empty)
	_click(world,empty,false)
	assert(donut.stowed)
	await _hold(10)
	_drop(world,donut,_drop_point(world,donut))
	world.hud.bag_open = false
	await _hold(48)
	for body in [world._fox,world._turtle]:
		assert(body.get_parameter("asleep"))
		assert(is_equal_approx(body.get_parameter("size"),.5))
	assert(book.runs == 2)
	# The same bank powers the code and the cards: two guards are all-of,
	# and the condition is evaluated separately for each chosen creature.
	var bank = book._language
	var text := "WHEN SELF.DROPPED IF ACTOR.IS_ALIVE = ON AND ACTOR.IS_ASLEEP = OFF THEN SET ACTOR.IS_ASLEEP = ON AND SET ACTOR.SIZE = 0.5"
	var result: Dictionary = bank.parse(text)
	assert(result.ok and bank.conditions(result.program).size() == 2)
	assert(bank.parse(bank.format_program(result.program)).program == result.program)
	assert(not bank.parse(text.replace("IS_ASLEEP = OFF", "IS_ALIVE = OFF")).ok)
	var previous: Dictionary = book.installed.DONUT
	previous.program = result.program
	assert(world._fox.set_parameter("asleep",false))
	book.on_dropped(donut)
	assert(book.runs == 3 and world._fox.get_parameter("asleep") and world._turtle.get_parameter("asleep"))
	assert(bank.supports(world, world._fox, "color") and bank.apply(world, world._fox, "color", .6))
	assert(is_equal_approx(world.remote.fox_hue,.6))
	assert(bank.apply(world, world.actor, "size", .8))
	await physics_frame
	await physics_frame
	assert(is_equal_approx(world.moon.body_visual_size,.8))
	assert(book.icons.entity(world,world.actor.entity_id) == world.hud.map_player_texture(world.active_character_key()))
	print("YUKI BANK OK ",frame)
	world.queue_free()
	await process_frame
	quit()
