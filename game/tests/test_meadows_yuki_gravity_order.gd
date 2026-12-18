extends "res://tests/test_meadows_notebook.gd"
## Play through three different jump scripts. Re-enabling the oldest must
## not make it the most recent effect after the next jump fires all three.

func _add_gravity_script(world: Node, amount: String) -> void:
	var book = world.notebook
	await _button(book,"new")
	await _button(book,"tool_jump")
	await _button(book,"target")
	await _button(book,"species_player")
	await _button(book,"scope_one")
	_click(world,_art_point(world,"LUNA"),true)
	assert(book.target_id == world.actor.entity_id)
	await _button(book,"code")
	book._code.text = "WHEN ACTOR.JUMPED THEN SET ACTOR.GRAVITY_SCALE = " + amount
	await _button(book,"done")
	assert(book.mode == "edit")
	book._name_entry.text = "Гравитация " + amount.replace(".",",")
	book._name_entry.text_changed.emit(book._name_entry.text)
	await _button(book,"install")
	await _button(book,"back")


func _test() -> void:
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	var luna = world.actor
	assert(world.hud.activate_tool("laptop"))
	assert(luna.set_parameter("gravity_scale",.7))
	_key(world,KEY_ENTER)
	for value in ["0.3","0.5","0.8"]:
		await _add_gravity_script(world,value)
	assert(book.installed.keys() == ["BOOK","BOOK_1","BOOK_2"])
	_key(world,KEY_ESCAPE)
	_key(world,KEY_SPACE)
	assert(is_equal_approx(luna.gravity_scale,.8))
	for i in 150:
		await physics_frame
		if luna.motion.grounded:
			break
	assert(luna.motion.grounded)
	_key(world,KEY_ENTER)
	await _button(book,"toggle_BOOK")
	assert(is_equal_approx(luna.gravity_scale,.8))
	await _button(book,"toggle_BOOK")
	assert(is_equal_approx(luna.gravity_scale,.8), "Enabling only arms the next jump.")
	_key(world,KEY_ESCAPE)
	_key(world,KEY_SPACE)
	assert(is_equal_approx(luna.gravity_scale,.8) and book.runs == 6)
	for i in 21:
		await physics_frame
	_key(world,KEY_ENTER)
	await _button(book,"toggle_BOOK_2")
	assert(is_equal_approx(luna.gravity_scale,.5), "Disabling newest must expose the last surviving gravity write.")
	await _capture("Скрипты — порядок восстановления.png")
	await _button(book,"toggle_BOOK_1")
	assert(is_equal_approx(luna.gravity_scale,.3))
	await _button(book,"toggle_BOOK")
	assert(is_equal_approx(luna.gravity_scale,.7))
	print("YUKI GRAVITY ORDER OK — actual jumps, re-enabled oldest, last surviving write, original gravity")
	world.queue_free()
	await process_frame
	quit(0)
