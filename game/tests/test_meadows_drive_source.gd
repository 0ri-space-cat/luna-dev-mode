extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var meadow = Entry.instantiate()
	meadow.qa_turtle_enabled = true
	root.add_child(meadow)
	await physics_frame
	var fox = meadow._fox
	var turtle = meadow._turtle
	var actor = meadow.actor
	meadow.keyboard = false
	meadow.cam.position_smoothing_enabled = false
	turtle.position = Vector2(730,501)
	turtle.motion.reset_on_surface(turtle.position,0.0)
	fox.position = Vector2(680,432)
	fox.motion.reset_on_surface(fox.position,0.0)
	actor.position = Vector2(623,432)
	actor.motion.reset_on_surface(actor.position,0.0)
	meadow.moon.direction = &"east"
	await physics_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = meadow._hack_pick_rect(fox).get_center()
	meadow._input(click)
	assert(meadow._target == fox.entity_id)
	meadow.editor.show_tab("Разум")
	assert(not meadow.editor.controls.has("control_source"))
	assert(not meadow.commit_target(fox.entity_id,{"control_source":"PLAYER"}))
	meadow.editor.controls["ai_enabled"].button_pressed = false
	await process_frame
	assert(meadow.editor.controls.has("control_source"),"Changing AI immediately reveals the source picker.")
	var option := meadow.editor.controls["control_source"] as OptionButton
	var index := -1
	for i: int in option.item_count:
		if option.get_item_metadata(i) == "MIRROR:" + turtle.entity_id:
			index = i
	assert(index >= 0)
	assert(meadow.commit_target(fox.entity_id,meadow.editor.pending))
	assert(fox.mirror_source_id.is_empty() and not fox.get_parameter("ai_enabled"))
	var old: Vector2 = fox.position
	for j: int in 18: await physics_frame
	assert(fox.position.distance_to(old) < .02)
	assert(float(meadow._fox_cel.get_meta("dormant_strength")) > .60)
	var frame_path := OS.get_environment("DRIVE_DORMANT_CAPTURE")
	if not frame_path.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(frame_path) == OK)
	meadow.moon.direction = &"east"
	click.position = meadow._hack_pick_rect(fox).get_center()
	meadow._input(click)
	assert(meadow._target == fox.entity_id)
	meadow.editor.show_tab("Разум")
	option = meadow.editor.controls["control_source"] as OptionButton
	index = -1
	for i: int in option.item_count:
		if option.get_item_metadata(i) == "MIRROR:" + turtle.entity_id:
			index = i
	assert(index >= 0)
	option.select(index)
	option.item_selected.emit(index)
	assert(meadow.commit_target(fox.entity_id,meadow.editor.pending))
	assert(fox.active_mirror_source() == turtle)
	assert(turtle.set_parameter("ai_enabled",false))
	assert(not turtle.set_mirror_source(fox),"Do not allow mirrored input cycles.")
	assert(turtle.set_parameter("control_source","PLAYER"))
	meadow.set_test_input(Vector2.RIGHT)
	old = fox.position
	for j: int in 16: await physics_frame
	assert(fox.position.x > old.x + 8.0 and turtle.direction.x > .52)
	assert(float(meadow._fox_cel.get_meta("dormant_strength")) < .01)
	var active_path := OS.get_environment("DRIVE_ACTIVE_CAPTURE")
	if not active_path.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(active_path) == OK)
	turtle.jump()
	await physics_frame
	await physics_frame
	assert(not fox.motion.grounded and fox.motion.vertical_speed > 0.0)
	var state: Dictionary = fox.control_snapshot()
	assert(state["mirror_source"] == turtle.entity_id)
	assert(not fox.restore_control({"ai_enabled":false,"control_source":"NONE","mirror_source":fox.entity_id}))
	assert(fox.set_parameter("control_source","NONE") and fox.active_mirror_source() == null)
	assert(fox.restore_control(state) and fox.active_mirror_source() == turtle)
	turtle.set_stowed(true)
	assert(fox.active_mirror_source() == null)
	for j: int in 18: await physics_frame
	assert(float(meadow._fox_cel.get_meta("dormant_strength")) > .60)
	# Player input continues to work without redirecting control away from Luna.
	assert(fox.set_parameter("control_source","PLAYER"))
	assert(actor.accepts_player_input() and fox.accepts_player_input())
	print("MEADOWS DRIVE SOURCE OK — immediate picker, dormant coat, mirrored drive and jump, cycle guard, snapshot")
	meadow.queue_free()
	await process_frame
	quit(0)
