extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _tap(meadow: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	meadow._input(event)
	event.pressed = false
	meadow._input(event)


func _test() -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	meadow.cam.position_smoothing_enabled = false
	meadow.set_test_input(Vector2.ZERO)
	meadow.actor.position = Vector2(700,474)
	meadow.actor.motion.reset_on_surface(meadow.actor.position,0)
	var fox = meadow._fox
	fox.set_parameter("ai_enabled",false)
	fox.position = Vector2(527,470)
	fox.motion.reset_on_surface(fox.position,0)
	var donut = meadow.create_meadow_consumable("TEST_DONUT","DONUT",Vector2(762,470),0)
	var art: Sprite2D = donut.get_meta(&"loose_art")
	for i in 4:
		await physics_frame
	var mouse := InputEventMouseMotion.new()
	mouse.position = art.get_global_transform_with_canvas() * art.get_rect().get_center()
	meadow._input(mouse)
	_tap(meadow,KEY_TAB)
	assert(meadow._target == donut.entity_id)
	_tap(meadow,KEY_ESCAPE)
	art.hide()
	assert(donut.is_visible_in_tree() and not donut.stowed)
	_tap(meadow,KEY_TAB)
	print("Tab with hidden art selected ",meadow._target)
	if meadow._target != fox.entity_id:
		push_error("A hidden item intercepted Tab")
		quit(1)
		return
	assert(meadow.editor.visible)
	_tap(meadow,KEY_ESCAPE)
	assert(not meadow.editor.visible and meadow._target.is_empty())
	assert(not meadow.request_wand_parameter_edit(donut.entity_id,"size",1.0))
	art.show()
	donut.set_stowed(true)
	_tap(meadow,KEY_TAB)
	assert(meadow._target == fox.entity_id)
	_tap(meadow,KEY_ESCAPE)
	donut.set_stowed(false)
	_tap(meadow,KEY_TAB)
	assert(meadow._target == donut.entity_id)
	assert(meadow.commit_target(donut.entity_id,{"size":0.8}))
	assert(is_equal_approx(donut.body_size,0.8))
	await physics_frame
	# Pan until only the generous pointer margin is still inside the viewport.
	var bounds: Rect2 = art.get_global_transform_with_canvas() * art.get_rect()
	var screen: Rect2 = meadow.get_viewport_rect()
	meadow.cam.offset.x = (bounds.position.x - screen.end.x - 3.0) / meadow.cam.zoom.x
	meadow.cam.force_update_scroll()
	await physics_frame
	bounds = art.get_global_transform_with_canvas() * art.get_rect()
	assert(not screen.intersects(bounds) and screen.intersects(bounds.grow(meadow.MEADOW_HACK_PICK_MARGIN)))
	mouse.position = screen.get_center()
	meadow._input(mouse)
	_tap(meadow,KEY_TAB)
	print("Tab with only the margin onscreen selected ",meadow._target)
	if meadow._target != fox.entity_id:
		push_error("Offscreen prop intercepted Tab")
		quit(1)
		return
	_tap(meadow,KEY_ESCAPE)
	meadow.cam.offset.x += 24.0 / meadow.cam.zoom.x
	meadow.cam.force_update_scroll()
	await physics_frame
	bounds = art.get_global_transform_with_canvas() * art.get_rect()
	assert(screen.intersects(bounds) and not screen.encloses(bounds))
	_tap(meadow,KEY_TAB)
	assert(meadow._target == donut.entity_id)
	_tap(meadow,KEY_ESCAPE)
	var start: Vector2 = meadow.actor.position
	meadow.set_test_input(Vector2.DOWN)
	for i in 12:
		await physics_frame
	assert(meadow.actor.position.y > start.y + 2.0)
	meadow.queue_free()
	await process_frame
	print("MEADOWS HIDDEN WAND TARGET OK")
	quit()
