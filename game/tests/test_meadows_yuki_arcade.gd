extends "res://tests/test_meadows_notebook.gd"
## V2 syntax, actual separate source, shared block controls and bounded cat waves.

func _test() -> void:
	var world := Entry.instantiate()
	world.qa_placeholder_cat = true
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	var fox = world._fox
	var luna = world.actor
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await _button(book,"new")
	await _button(book,"code")
	book._code.text = "WHEN LUNA.JUMP\n    FOX.JUMP()\nEND"
	await _button(book,"done")
	assert(book.mode == "edit" and book._event_id == luna.entity_id and book.target_id == fox.entity_id)
	await _button(book,"code")
	var doc := """NAME "Аркадные опыты"
BIND LUNA = %s
BIND FOX = %s
ON NOTEBOOK

WHEN LUNA.JUMP
    FOX.JUMP()
END

WHEN FOX.HURT
    IF FOX.HEALTH < 80 AND FOX.IS_ALIVE = 1
        FOX.HEAL(8)
        FOX.SIZE = 0.8
    END
END

EVERY 2 SECONDS
    IF LUNA.IS_ALIVE = TRUE
        SPAWN(CAT, 5)
    END
END

WHEN FOX.SLEEP
    IF FOX.RIDEABLE = TRUE AND FOX.BEHAVIOR_MODE = WANDER
        FOX.MOVE_SPEED = 1.2
    END
END

WHEN FOX.WAKE
    IF FOX.RIDEABLE = 1
        FOX.MOVE_SPEED = 2
    END
END
""" % [JSON.stringify(luna.entity_id),JSON.stringify(fox.entity_id)]
	# A system secret or nonexistent member must never reach the ordinary editor.
	book._code.text = doc.replace("FOX.SIZE = 0.8","LUNA.DISPLAY_MODE = WINDOWED")
	await _button(book,"done")
	assert(book.mode == "code" and not book._error.text.is_empty())
	book._code.text = doc.replace("FOX.SIZE = 0.8","FOX.SIZE = TRUE")
	await _button(book,"done")
	assert(book.mode == "code" and not book._error.text.is_empty())
	book._code.text = doc
	await _button(book,"done")
	assert(book.mode == "edit" and book._draft_rows.size() == 5, str(book._error.text) if book.mode=="code" else "")
	await _button(book,"rule_0")
	assert(book._event_id == luna.entity_id and book.target_id == fox.entity_id)
	await _button(book,"when")
	await _button(book,"event_source")
	assert(book._controls.has("event_source_"+luna.entity_id))
	await _button(book,"event_source_"+luna.entity_id)
	assert(book._event_id == luna.entity_id)
	await _button(book,"rule_2")
	assert(book._validate_source(book.source).action.count == 5)
	await _button(book,"when")
	await _button(book,"minute")
	assert(book._controls.timer_unit.selected == 1)
	_key(world,KEY_ESCAPE)
	await _button(book,"rule_3")
	await _button(book,"plus_when")
	await _button(book,"guard_more")
	await _button(book,"guard_more_RIDEABLE")
	await _button(book,"guard_apply")
	var signature: Array = book._draft_signature().duplicate(true)
	await _button(book,"code")
	assert("WHEN LUNA.JUMP" in book._code.text and "FOX.JUMP()" in book._code.text)
	assert("FOX.HEALTH < 80 AND FOX.IS_ALIVE = ON" in book._code.text)
	assert("EVERY 2 SECONDS" in book._code.text and "SPAWN(CAT, 5)" in book._code.text)
	await _button(book,"done")
	assert(book._draft_signature() == signature)
	await _button(book,"install")
	assert(book.installed.BOOK.event_id == luna.entity_id)
	assert(book.installed.BOOK.additional_rules[1].program.action.count == 5)
	_key(world,KEY_ESCAPE)
	await physics_frame
	assert(fox.motion.grounded and luna.motion.grounded)
	luna.jump()
	assert(not luna.motion.grounded and not fox.motion.grounded)
	await physics_frame
	var before: int = fox.get_parameter("health")
	fox.take_nonlethal_damage(50)
	var hurt: int = fox.get_parameter("health")
	assert(hurt < before and hurt < 80)
	await physics_frame
	await physics_frame
	assert(fox.get_parameter("health") == hurt+8 and is_equal_approx(fox.body_size,.8))
	var entry: Dictionary = book.installed.BOOK.additional_rules[1]
	var room: String = world._location_id()
	book.waves.advance(entry,2.1,room,world.route,book.doors,book._spawn_cat)
	assert(book.waves.created.values().count(room) == 5)
	book.waves.advance(entry,2.1,room,world.route,book.doors,book._spawn_cat)
	assert(book.waves.created.values().count(room) == 6)
	assert(fox.set_parameter("rideable",true))
	assert(fox.set_parameter("behavior_mode","WANDER"))
	await physics_frame
	assert(fox.set_parameter("asleep",true))
	await physics_frame
	await physics_frame
	assert(is_equal_approx(fox.get_parameter("speed"),1.2))
	assert(fox.set_parameter("asleep",false))
	await physics_frame
	await physics_frame
	assert(is_equal_approx(fox.get_parameter("speed"),2.0))
	var bank = book._language
	assert(bank.parse("EVERY 1 MIN THEN SET ACTOR.IS_ALIVE = TRUE").program.action.value == true)
	assert(bank.parse("EVERY 1 MIN THEN SET ACTOR.IS_ALIVE = 0").program.action.value == false)
	assert(bank.parse("EVERY 1 MIN THEN SET ACTOR.SIZE = 1").program.action.value == 1.0)
	assert(not bank.parse("EVERY 1 MIN THEN SET ACTOR.IS_ALIVE = 2").ok)
	assert(not bank.parse("EVERY 1 MIN THEN SET ACTOR.ZOOM = 2").ok)
	assert(bank.parse("WHEN ACTOR.HEALED IF ACTOR.LUNA_RELATION = FRIEND THEN SET ACTOR.MOVE_SPEED = 2").ok)
	assert(not bank.parse("WHEN ACTOR.HURT IF ACTOR.RIDEABLE > ON THEN SET ACTOR.MOVE_SPEED = 2").ok)
	# The common legacy bank also validates shorthand behavioral commands.
	var follow: Dictionary = book._document.decode("""NAME "Следуй"
BIND FOX = %s
ON NOTEBOOK
EVERY 1 MINUTES
    FOX.FOLLOW(LUNA)
END
""" % JSON.stringify(fox.entity_id),book._validate_source,5)
	assert(follow.ok and follow.rows[0].program.action.value == "LUNA" and follow.rows[0].program.extras[0].value == "FOLLOW")
	# Independently observe a creature healing and make Luna react to it.
	_key(world,KEY_ENTER)
	await _button(book,"new")
	await _button(book,"code")
	book._code.text = "WHEN FOX.HEAL\n    LUNA.MOVE_SPEED = 1.4\nEND"
	await _button(book,"done")
	assert(book.mode == "edit" and book._event_id == fox.entity_id and book.target_id == luna.entity_id)
	await _button(book,"install")
	_key(world,KEY_ESCAPE)
	await physics_frame
	fox.heal_body(1)
	await physics_frame
	await physics_frame
	assert(is_equal_approx(luna.get_parameter("speed"),1.4))
	print("YUKI ARCADE OK: fragment and document, named source, real synchronized jump, hurt/heal/sleep/wake, typed guards and aliases, timer, cat quota, private field rejected")
	world.queue_free()
	await process_frame
	quit(0)
