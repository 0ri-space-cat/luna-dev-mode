extends "res://tests/test_meadows_notebook.gd"
## Arcade size operations mutate each body's current value at event time.

func _test() -> void:
	var world := Entry.instantiate()
	world.qa_turtle_enabled = true
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	var fox = world._fox
	var turtle = world._turtle
	var luna = world.actor
	assert(not is_instance_valid(world._turtle_palette_panel), "QA fauna do not open unrelated palette controls.")
	assert(fox.set_parameter("size",1.0) and turtle.set_parameter("size",0.6))
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await _button(book,"new")
	await _button(book,"code")
	var doc := """NAME "Размеры"
BIND FOX = %s
BIND TURTLE = %s
ON NOTEBOOK
WHEN LUNA.JUMP
    GROUP(FOX, TURTLE).SIZE + 0.2
END
WHEN LUNA.LAND
    GROUP(FOX, TURTLE).SIZE * 1.5
END
WHEN FOX.SLEEP
    GROUP(FOX, TURTLE).SIZE = 1
END
""" % [JSON.stringify(fox.entity_id),JSON.stringify(turtle.entity_id)]
	# No numerical coercion for boolean parameters; division by zero invalid.
	book._code.text = doc.replace("SIZE + 0.2","IS_ALIVE + 1")
	await _button(book,"done")
	assert(book.mode == "code" and not book._error.text.is_empty())
	book._code.text = doc.replace("SIZE * 1.5","SIZE / 0")
	await _button(book,"done")
	assert(book.mode == "code" and not book._error.text.is_empty())
	book._code.text = doc
	await _button(book,"done")
	assert(book.mode == "edit" and book._draft_rows.size() == 3)
	await _button(book,"rule_1")
	await _button(book,"then")
	var picker: OptionButton = book._controls.numeric_operation
	assert(picker.selected == 3 and not book._controls.slider.visible)
	picker.select(2)
	picker.item_selected.emit(2)
	assert(not book._controls.slider.visible)
	picker.select(3)
	picker.item_selected.emit(3)
	book._controls.value.text = "1,5"
	book._controls.value.text_changed.emit("1,5")
	await _button(book,"apply")
	assert(book._validate_source(book.source).action.operator == "*=")
	await _button(book,"rule_2")
	await _button(book,"then")
	assert(book._controls.numeric_operation.selected == 0 and book._controls.slider.visible)
	_key(world,KEY_ESCAPE)
	var signature: Array = book._draft_signature().duplicate(true)
	await _button(book,"code")
	assert("GROUP(FOX, TURTLE).SIZE + 0.2" in book._code.text)
	assert("GROUP(FOX, TURTLE).SIZE * 1.5" in book._code.text)
	assert("GROUP(FOX, TURTLE).SIZE = 1" in book._code.text)
	await _button(book,"done")
	assert(book._draft_signature() == signature)
	await _button(book,"install")
	_key(world,KEY_ESCAPE)
	await physics_frame
	luna.jump()
	assert(is_equal_approx(fox.body_size,1.2) and is_equal_approx(turtle.body_size,.8))
	for i in range(120):
		await physics_frame
		if luna.motion.grounded:
			break
	await physics_frame
	await physics_frame
	assert(is_equal_approx(fox.body_size,1.8) and is_equal_approx(turtle.body_size,1.2))
	fox.set_parameter("asleep",true)
	await physics_frame
	await physics_frame
	assert(is_equal_approx(fox.body_size,1) and is_equal_approx(turtle.body_size,1))
	# Both synonyms preserve arithmetic; checked against the real body and the same bounds.
	var bank = book._language
	var minus: Dictionary = bank.parse("EVERY 1 MIN THEN SET ACTOR.SIZE -= 0.3").program.action
	var divide: Dictionary = bank.parse("EVERY 1 MIN THEN SET ACTOR.SIZE /= 2").program.action
	assert(is_equal_approx(bank.action_value(fox,minus),.7))
	assert(is_equal_approx(bank.action_value(fox,divide),.5))
	var huge: Dictionary = bank.parse("EVERY 1 MIN THEN SET ACTOR.SIZE += 100000").program.action
	assert(is_equal_approx(bank.action_value(fox,huge),bank.specs.size.max))
	assert(not bank.parse("EVERY 1 MIN THEN SET ACTOR.SIZE /= 0").ok)
	assert(not bank.parse("EVERY 1 MIN THEN SET ACTOR.IS_ALIVE += 1").ok)
	print("YUKI ARITHMETIC OK: absolute/addition/multiplication per live body, card-code parity, subtraction, division, limits, typed errors")
	world.queue_free()
	await process_frame
	quit(0)
