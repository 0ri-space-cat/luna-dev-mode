extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _fire(element: int, offset: Vector2, overlap: bool) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var origin := Vector2(605.0,450.0)
	meadow.actor.position = origin
	meadow.actor.motion.reset_on_surface(origin,0.0)
	meadow.set_test_input(Vector2.ZERO)
	meadow.moon.direction = &"west"
	var fox = meadow.entities.get_entity("MEADOWS_FOX")
	var target := origin + Vector2(-133.0 if overlap else 133.0,0.0)
	fox.position = target
	fox.motion.reset_on_surface(target,0.0)
	fox.set_parameter("ai_enabled",false)
	meadow.cam.position_smoothing_enabled = false
	await physics_frame
	var pointer: Vector2 = meadow.get_viewport().get_canvas_transform() * (origin + offset)
	assert(meadow.hud.hit(pointer).is_empty())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = pointer
	click.pressed = true
	meadow.magic.select(element)
	meadow._input(click)
	assert(meadow.fire.clock >= 0.0, "A nearby or exactly overlapping click must start the cast.")
	var expected := Vector2.LEFT if overlap else Vector2.RIGHT
	assert(meadow.fire._cast_heading.dot(expected) > .9999)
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
		await _fire(element,Vector2(12.0,0.0),false)
	await _fire(0,Vector2.ZERO,true)
	print("MEADOWS CLOSE AIM OK: all four spells reach the fox beyond a nearby click, exact overlap uses travel facing.")
	quit()
