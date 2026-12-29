extends "res://tests/test_meadows_notebook.gd"
## Play through the expanded notebook, then verify the outcomes on real Meadow bodies.


func _test() -> void:
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var book = world.notebook
	var fox = world._fox
	var donut = world.entities.get_entity("DONUT")
	assert(world.hud.activate_tool("laptop"))
	assert(book._validate_source("WHEN SELF.PRESSED THEN HEAL ACTOR BY 7").is_empty())
	assert(book._validate_source("WHEN ACTOR.JUMPED THEN JUMP ACTOR").is_empty())
	assert(book._validate_source("EVERY 0 MIN THEN HEAL ACTOR BY 7").is_empty())
	assert(book._validate_source("EVERY 5 MIN IF ACTOR.HP < 30 THEN HEAL ACTOR BY 101").is_empty())
	assert(book._validate_source("WHEN ACTOR.HURT IF ACTOR.IS_ALIVE > ON THEN HEAL ACTOR BY 5").is_empty())
	var p: Dictionary = book._validate_source("WHEN ACTOR.HURT IF ACTOR.HP <= 30 AND ACTOR.IS_ALIVE = ON THEN HEAL ACTOR BY 7 AND SET ACTOR.SIZE = 0.7")
	assert(not p.is_empty() and p == book._validate_source(book._language.format_program(p)))
	for example in book.REFERENCES.EXAMPLES:
		assert(not book._validate_source(example.source,world.actor.entity_id if example.get("event_source","")=="luna" else "").is_empty(),example.title)

	# No world effect on preview. The template creates two independent rules as one script.
	_key(world,KEY_ENTER)
	await _button(book,"script_examples")
	assert(book._controls.has("example_donut_two_rules"))
	await _button(book,"example_donut_two_rules")
	assert(book._draft_rows.size() == 2 and book._controls.has("install") and not fox.get_parameter("asleep"))
	await _button(book,"add_rule")
	assert(book._draft_rows.size() == 3 and not book._controls.has("install"))
	await _button(book,"remove_rule")
	assert(book._draft_rows.size() == 2 and book._controls.has("install"))
	await _button(book,"rule_0")
	await _button(book,"rule_1")
	assert("PICKED_UP" in book.source)
	await _button(book,"code")
	assert("DONUT.PICKUP" in book._code.text)
	await _button(book,"done")
	assert(book._controls.has("install"))
	await _button(book,"install")
	assert(book.installed.DONUT.additional_rules.size() == 1)
	_key(world,KEY_ESCAPE)

	world.actor.position = fox.position - Vector2(63,0)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	world.cam.position_smoothing_enabled = false
	await physics_frame
	world.hud.bag_open = true
	var point := _drop_point(world,donut)
	_drop(world,donut,point)
	assert(not donut.motion.grounded and not fox.get_parameter("asleep"))
	await _settle_item(donut)
	assert(fox.get_parameter("asleep") and book.runs == 1)
	var empty: Vector2 = world.hud.screen(world.hud.slot_rect(world.hud.items.find("")).get_center())
	_click(world,_art_point(world,"DONUT"),true)
	_aim(world,empty,true)
	_click(world,empty,false)
	assert(donut.stowed and not fox.get_parameter("asleep") and book.runs == 2)
	world.hud.bag_open = false
	_key(world,KEY_ENTER)
	await _button(book,"toggle_DONUT")
	assert(not book.installed.DONUT.enabled and not book.installed.DONUT.additional_rules[0].enabled)
	_key(world,KEY_ESCAPE)

	# Starting a new script in cards, changing a comparison through the visual controls.
	_key(world,KEY_ENTER)
	await _button(book,"script_examples")
	await _button(book,"example_fox_heals")
	await _button(book,"plus_when")
	await _button(book,"guard_hp")
	var gate: LineEdit = book._controls.guard_numeric
	gate.text = str(int(fox.get_parameter("max_health")))
	await _button(book,"guard_apply")
	assert("HP <" in book.source)
	await _button(book,"install")
	_key(world,KEY_ESCAPE)
	await physics_frame
	await physics_frame
	var full: int = fox.get_parameter("health")
	fox.take_nonlethal_damage(14)
	var hurt: int = fox.get_parameter("health")
	assert(hurt < full)
	await physics_frame
	await physics_frame
	assert(fox.get_parameter("health") == mini(full,hurt+8))
	assert(book.runs == 3)
	await physics_frame
	assert(book.runs == 3)

	# The timer uses simulated minutes and the real parameter registry.
	_key(world,KEY_ENTER)
	await _button(book,"script_examples")
	await _button(book,"example_fox_timer")
	await _button(book,"when")
	await _button(book,"minute")
	await _button(book,"timer_15")
	assert(book._validate_source(book.source).trigger.minutes == 15)
	await _button(book,"install")
	_key(world,KEY_ESCAPE)
	assert(fox.set_parameter("asleep",true))
	var timer: Dictionary
	for installed in book.installed.values():
		if installed.program.trigger.kind == "EVERY":
			timer = installed
	assert(not timer.is_empty())
	timer.elapsed = 14.99
	book.tick(0.0)
	assert(fox.get_parameter("asleep"))
	await physics_frame
	await physics_frame
	assert(not fox.get_parameter("asleep") and fox.get_parameter("behavior_mode") == "WANDER")

	# A genuine Luna jump does not fire the landing rule until she reaches support.
	_key(world,KEY_ENTER)
	await _button(book,"script_examples")
	await _button(book,"example_luna_lands")
	await _button(book,"install")
	_key(world,KEY_ESCAPE)
	var before_land: int = book.runs
	await physics_frame
	_key(world,KEY_SPACE)
	assert(not world.actor.motion.grounded and book.runs == before_land)
	for i in 165:
		await physics_frame
		if world.actor.motion.grounded:
			break
	await physics_frame
	assert(world.actor.motion.grounded and book.runs == before_land + 1)

	# An item throw can also request a real hop before that item lands.
	_key(world,KEY_ENTER)
	book._open_example({"source":"WHEN SELF.THROWN THEN JUMP ACTOR","target":"fox","host":"DONUT","title":"Прыжок за пончиком"})
	await _button(book,"install")
	_key(world,KEY_ESCAPE)
	fox.set_parameter("behavior_mode","IDLE")
	for i in 120:
		await physics_frame
		if fox.motion.grounded:
			break
	assert(fox.motion.grounded)
	world.hud.bag_open = true
	var before_throw: int = book.runs
	_drop(world,donut,_drop_point(world,donut))
	assert(not donut.motion.grounded and not fox.motion.grounded and book.runs == before_throw + 1)

	print("YUKI RULES OK: visual comparison, code round-trip, physical throw / pickup, observed damage, timed creature behaviour, real Luna landing and early throw reaction")
	world.queue_free()
	await process_frame
	quit(0)
