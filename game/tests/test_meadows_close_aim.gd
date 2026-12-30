extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

# Physical movement in the real current layout, not a legacy GUI action.
func _physical_movement(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _initialize() -> void:
	call_deferred("_test")


func _fire(element: int, offset: Vector2, expected: Vector2, turn_now := false) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var origin := Vector2(605.0,450.0)
	meadow.actor.position = origin
	meadow.actor.motion.reset_on_surface(origin,0.0)
	if not turn_now:
		meadow.set_test_input(Vector2.ZERO)
	meadow.moon.direction = &"west"
	var fox = meadow.entities.get_entity("MEADOWS_FOX")
	var target := origin + expected * 133.0
	fox.position = target
	fox.motion.reset_on_surface(target,0.0)
	fox.set_parameter("ai_enabled",false)
	meadow.cam.position_smoothing_enabled = false
	await physics_frame
	var pointer: Vector2 = meadow.get_viewport().get_canvas_transform() * (origin + offset)
	assert(meadow.hud.hit(pointer).is_empty())
	var motion := InputEventMouseMotion.new()
	motion.position = pointer
	meadow._input(motion)
	var cast := InputEventKey.new()
	cast.keycode = KEY_Q
	cast.pressed = true
	meadow.magic.select(element)
	if turn_now:
		# Reverse before the next physics tick updates the west-facing pose.
		_physical_movement(KEY_RIGHT,true)
	var modifier:=InputEventKey.new()
	modifier.keycode=KEY_SHIFT
	modifier.physical_keycode=KEY_SHIFT
	modifier.pressed=true
	meadow._input(modifier)
	meadow._input(cast)
	cast.pressed=false
	meadow._input(cast)
	modifier.pressed=false
	meadow._input(modifier)
	if turn_now:
		_physical_movement(KEY_RIGHT,false)
	assert(meadow.fire.clock >= 0.0, "Q must cast even if the pointer is close or exactly overlaps Luna.")
	assert(meadow.fire._cast_heading.dot(expected) > .9999, "Expected %s, got %s" % [expected, meadow.fire._cast_heading])
	assert((meadow.fire.aim - origin).dot(expected) > 180.0)
	for i in 65:
		await physics_frame
	assert(meadow.fire.releases == 1)
	if element == 3:
		assert(meadow.fire.terminal == &"gust")
		assert((fox.position - target).dot(expected) > 6.0)
	else:
		assert(meadow.fire.terminal == &"body" and meadow.fire.last_receiver == &"MEADOWS_FOX",
			"Close floor click must reach a real fox past the cursor: %s (%s)" % [element,meadow.fire.terminal])
	meadow.queue_free()
	await process_frame


func _test() -> void:
	for element in 4:
		await _fire(element,Vector2(12.0,0.0),Vector2.RIGHT)
	await _fire(0,Vector2.ZERO,Vector2.LEFT)
	await _fire(0,Vector2.ZERO,Vector2.RIGHT,true)
	print("MEADOWS CLOSE AIM OK: all four spells reach the fox beyond a nearby click, exact overlap follows current input or idle facing.")
	quit()
