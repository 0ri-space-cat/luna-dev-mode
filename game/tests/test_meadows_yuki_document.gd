extends "res://tests/test_meadows_notebook.gd"
## Real notebook: the same document can be authored with text or blocks, with no silent rebinding.


func _test() -> void:
	var world := Entry.instantiate()
	world.qa_placeholder_cat = true # Explicit test fixture for the legacy CAT script.
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	var fox = world._fox
	var luna = world.actor
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await _button(book,"script_examples")
	await _button(book,"example_donut_two_rules")
	var before: Array = book._draft_signature().duplicate(true)
	await _button(book,"code")
	var shown: String = book._code.text
	assert(shown.contains("BIND DONUT = \"DONUT\"") and shown.contains("ON DONUT"))
	assert(shown.count("BIND FOX = \"" + fox.entity_id + "\"") == 1)
	assert("WHEN DONUT.DROP" in shown and "WHEN DONUT.PICKUP" in shown and "FOX.SLEEP()" in shown and "FOX.WAKE()" in shown and "ACTOR" not in shown and "SELF." not in shown)
	await _button(book,"done")
	assert(book.mode == "edit" and book._draft_signature() == before and book.host_id == "DONUT")

	# Change the title, remove the old item binding, give two rules different targets,
	# and add a third rule with both current-sector and world scopes.
	await _button(book,"code")
	var doc := """SCRIPT "Код # остаётся в названии"
CARRIER NOTEBOOK
RULE 1
   TARGET ENTITY %s
   WHEN HURT
   IF HP < 75
   THEN HEAL BY 6
   AND SET SIZE = 0.8
RULE 2
   TARGET ENTITY %s
   WHEN LANDS
   THEN SET COLOR = 0.4
RULE 3
   TARGET SCREEN fox
   TARGET WORLD cat
   EVERY 5 MIN
   THEN SET SIZE = 0.6
""" % [JSON.stringify(fox.entity_id),JSON.stringify(luna.entity_id)]
	book._code.text = doc.replace("TARGET SCREEN fox","TARGET WORLD not_a_species")
	await _button(book,"done")
	assert(book.mode == "code" and book._error.text.contains("not_a_species"))
	assert(book._draft_signature() == before and book.host_id == "DONUT")
	book._code.text = doc
	await _button(book,"done")
	assert(book.mode == "edit" and book._draft_rows.size() == 3 and book.host_id.is_empty())
	assert(book._script_name == "Код # остаётся в названии")
	await _button(book,"rule_0")
	assert(book.target_id == fox.entity_id and "ACTOR.HP < 75" in book.source)
	await _button(book,"rule_1")
	assert(book.target_id == luna.entity_id and _count_label(book,"Луна") >= 1)
	await _button(book,"rule_2")
	assert(book.target_id.is_empty())
	assert(book._scopes == [{"species":"fox","scope":"screen"},{"species":"cat","scope":"world"}])
	await _button(book,"code")
	assert("GROUP(SCREEN(FOX), WORLD(CAT)).SIZE = 0.6" in book._code.text)
	assert(book._code.text.contains('NAME "Код # остаётся в названии"'))
	await _button(book,"code_save")
	assert(book.mode == "code" and book.installed.BOOK.additional_rules.size() == 2)
	assert(book._controls.code_save.text == "Сохранить")
	await _button(book,"done")
	assert(book.mode == "edit" and book._controls.install.disabled)
	_key(world,KEY_ESCAPE)
	await physics_frame
	await physics_frame
	fox.take_nonlethal_damage(55)
	var hurt: int = fox.get_parameter("health")
	assert(hurt > 0 and hurt < 75)
	await physics_frame
	await physics_frame
	assert(fox.get_parameter("health") == hurt+6 and is_equal_approx(fox.body_size,.8))

	# Convert an unfinished rule without filling in a dummy event or a dummy action.
	_key(world,KEY_ENTER)
	await _button(book,"new")
	await _button(book,"add_rule")
	await _button(book,"code")
	assert(book._code.text.count("\nWHEN\nEND") == 2)
	assert("THEN" not in book._code.text and "SLEEP()" not in book._code.text)
	await _button(book,"code_save")
	assert(book.mode == "code" and book.installed.size() == 1 and not book._error.text.is_empty())
	await _button(book,"done")
	assert(book.mode == "edit" and book._draft_rows.size() == 2 and not book._controls.has("install"))
	print("YUKI DOCUMENT OK: full round-trip, exact targets, both scopes, atomic error, real health and size, unfinished drafts")
	world.queue_free()
	await process_frame
	quit(0)
