extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var preview := OS.get_environment("HACK_QA_OUT")
	if not preview.is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var fox = meadow.entities.get_entity("MEADOWS_FOX")
	assert(is_instance_valid(fox) and fox.get_parameter("alive"))
	var first: Vector2 = fox.position
	for i in range(90): await physics_frame
	assert(fox.position.distance_to(first) > 1.0, "registered fox must actually walk")
	for i in 75:
		if fox.motion.grounded:
			break
		await physics_frame
	assert(fox.motion.grounded)
	meadow.actor.position=fox.position-Vector2(55,0)
	meadow.actor.motion.reset_on_surface(meadow.actor.position,0.0)
	meadow.moon.direction=&"east"
	meadow.cam.position_smoothing_enabled=false
	await physics_frame
	assert(not is_instance_valid(meadow._wand_rain))
	var movie := OS.get_environment("HACK_QA_VIDEO")
	var take := 0
	if not movie.is_empty():
		for i in range(4):
			await process_frame
			if i%2 == 0:
				await _capture(movie,take)
				take+=1
	# Opening Tab during the beginning of a spell must not freeze a cast cel.
	# In the recorded visual demo we enter normally, without a synthetic cast.
	if preview.is_empty() and movie.is_empty():
		var origin: Vector2 = meadow.actor.position
		assert(meadow.fire.begin(Vector3(origin.x + 185,origin.y,0),origin,0))
		for i in 4:
			await physics_frame
		assert(meadow.moon.cast_pose_frame in [meadow.moon.CAST_READY,meadow.moon.CAST_MIDDLE])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = meadow._hack_pick_rect(fox).get_center()
	meadow._input(click)
	assert(meadow._target == "MEADOWS_FOX" and meadow.editor.visible)
	assert(meadow.moon.cast_pose_frame == -1 and meadow.fire.clock < 0.0)
	var rain = meadow._wand_rain
	assert(is_instance_valid(rain) and rain.selecting and rain.get_parent() == meadow._fox_cel)
	assert(meadow._fox_cel.visible)
	var frozen: Vector2 = fox.position
	var water: float = meadow._water_seconds
	for i in range(34 if movie.is_empty() else 92):
		await process_frame
		if not movie.is_empty() and i%2 == 0:
			await _capture(movie,take)
			take+=1
		if not preview.is_empty() and i in [3,12,22,32]:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(preview + "/fox-%02d.png" % i)==OK)
	assert(meadow.editor.modulate.a > .99 and rain.elapsed > .5 and rain.selecting)
	assert(fox.position == frozen and is_equal_approx(meadow._water_seconds,water))
	assert(not meadow.commit_target("MEADOWS_FOX",{"material":"METAL"}))
	assert(not meadow.commit_target("MEADOWS_FOX",{"health":20}))
	meadow.editor.show_tab("Разум")
	if not movie.is_empty():
		for i in range(54):
			await process_frame
			if i%2 == 0:
				await _capture(movie,take)
				take+=1
	meadow.editor.controls["ai_enabled"].button_pressed=false
	if not movie.is_empty():
		for i in range(34):
			await process_frame
			if i%2 == 0:
				await _capture(movie,take)
				take+=1
	assert(meadow.commit_target("MEADOWS_FOX",meadow.editor.pending))
	assert(not fox.get_parameter("ai_enabled"))
	assert(meadow._fox_cel.visible and not is_instance_valid(meadow._wand_rain))
	assert(rain == meadow._revealing_wand_rain and not rain.selecting)
	await physics_frame
	await physics_frame
	assert(meadow._water_seconds>water)
	if not movie.is_empty():
		for i in range(62):
			await process_frame
			if i%2 == 0:
				await _capture(movie,take)
				take+=1
	var empty: Vector2 = meadow.get_viewport_rect().size * Vector2(.61,.72)
	assert(meadow.press_tab(empty))
	meadow.hold_step(3.1)
	assert(meadow.open_target("MINIMAP") and not is_instance_valid(meadow._wand_rain))
	assert(meadow.commit_target("MINIMAP",{"ZOOM":2}))
	assert(meadow.hud.zoom_steps==2 and not meadow.editor.visible)
	if not preview.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(preview + "/fox-after.png")==OK)
	print("MEADOWS LIVE HACK OK — real fox walks and stops; colored rain, freeze, safe edit, map, resume")
	meadow.queue_free()
	await process_frame
	quit(0)


func _capture(path: String, frame: int) -> void:
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path+"/frame-%04d.png" % frame)==OK)
