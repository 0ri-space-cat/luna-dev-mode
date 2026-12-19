extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var fox = meadow._fox
	assert(is_instance_valid(fox))
	fox.set_parameter("ai_enabled", false)
	meadow.cam.position_smoothing_enabled = false
	meadow.actor.position = Vector2(700, 474)
	meadow.actor.motion.reset_on_surface(meadow.actor.position, 0)
	fox.position = Vector2(567, 470)
	fox.motion.reset_on_surface(fox.position, 0)
	meadow.moon.direction = &"east"
	for i in 4: await physics_frame
	# A second physical target closer to Luna must not steal an aimed click.
	var donut = meadow.entities.get_entity("DONUT")
	donut.set_stowed(false)
	donut.position = Vector2(743, 460)
	donut.motion.reset_on_surface(donut.position, 0)
	await physics_frame
	assert(meadow._open_ordinary_item(meadow._hack_pick_rect(donut).get_center()) and meadow._target == donut.entity_id)
	meadow.close_target()
	var point: Vector2 = meadow._hack_pick_rect(fox).get_center()
	assert(not meadow._item_is_in_front(fox), "Fox must be behind and beyond physical interaction")
	assert(meadow._hack_body_reachable(fox))
	var mouse := InputEventMouseMotion.new()
	mouse.position = point
	meadow._input(mouse)
	var tab := InputEventMouseButton.new()
	tab.button_index = MOUSE_BUTTON_LEFT
	tab.position = point
	tab.pressed = true
	meadow._input(tab)
	assert(meadow._target == fox.entity_id and meadow.editor.visible)
	assert(meadow.commit_target(fox.entity_id, {"size": 0.9}))
	assert(is_equal_approx(float(fox.get_parameter("size")), 0.9), "The distant edit must actually change the fox")
	# Show a real shot from the alpha after opening at a distance, not a mockup.
	var capture := OS.get_environment("MEADOW_HACK_CAPTURE")
	if not capture.is_empty():
		for i in 60: await physics_frame
		assert(meadow._open_ordinary_item(point))
		for i in 50: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture) == OK)
		meadow.close_target()
	# Keep both targets onscreen, but put a physical wall between Luna and
	# the pointed fox. Don't edit the fox or silently switch to the donut.
	var barrier := {"bounds":Rect2(605,420,12,100),"height":250.0,"layer":1}
	meadow._walls.append(barrier)
	var wall = meadow._build_wall(barrier)
	await physics_frame
	assert(not meadow._hack_body_reachable(fox))
	assert(not meadow._open_ordinary_item(meadow._hack_pick_rect(fox).get_center()))
	assert(not meadow.request_wand_parameter_edit(fox.entity_id,"size",1.0))
	assert(meadow._open_ordinary_item(meadow._hack_pick_rect(donut).get_center()) and meadow._target == donut.entity_id)
	meadow.close_target()
	wall.queue_free()
	meadow._walls.erase(barrier)
	await physics_frame
	# A diagonal target gets the deliberate aim margin even with the donut
	# still much nearer Luna. Drive the real click route, not the picker alone.
	fox.position = Vector2(572, 512)
	fox.motion.reset_on_surface(fox.position, 0)
	await physics_frame
	var pick_rect: Rect2 = meadow._hack_pick_rect(fox)
	var edge := Vector2(pick_rect.position.x + meadow.MEADOW_HACK_PICK_MARGIN * 0.5, pick_rect.get_center().y)
	assert(pick_rect.has_point(edge) and not pick_rect.grow(-meadow.MEADOW_HACK_PICK_MARGIN).has_point(edge))
	mouse.position = edge
	root.push_input(mouse,true)
	tab.position = edge
	root.push_input(tab,true)
	assert(meadow._target == fox.entity_id and meadow.editor.visible, "Diagonal click must accept the aim margin")
	meadow.close_target()
	tab.pressed = false
	root.push_input(tab,true)
	donut.set_stowed(true)
	# Moving the body beyond the editing radius doesn't grant authority just
	# because the camera can still see it; pickup reach remains unchanged.
	fox.position = Vector2(413, 472)
	fox.motion.reset_on_surface(fox.position, 0)
	await physics_frame
	assert(not meadow._hack_body_reachable(fox))
	assert(not meadow._open_ordinary_item(meadow._hack_pick_rect(fox).get_center()))
	assert(not meadow.request_wand_parameter_edit(fox.entity_id,"ai_enabled",true))
	fox.position = Vector2(567, 470)
	fox.motion.reset_on_surface(fox.position, 0)
	fox.set_stowed(true)
	assert(not meadow._hack_body_reachable(fox))
	print("MEADOWS WAND REACH OK: aimed target priority, blocked write, reachable alternative, range and stow")
	meadow.queue_free()
	await process_frame
	quit(0)
