extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var hz := 30 if OS.get_environment("LUNA_MODULE_FPS") == "30" else 60
	Engine.physics_ticks_per_second = hz
	root.size = Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT") == "1024" else Vector2i(1280,800)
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
	assert(not is_instance_valid(meadow._edit_size_outline) or not meadow._edit_size_outline.visible)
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
		for i in ceili(4.0*hz/60.0):
			await physics_frame
		assert(meadow.moon.cast_pose_frame in [meadow.moon.CAST_READY,meadow.moon.CAST_MIDDLE])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = meadow._hack_pick_rect(fox).get_center()
	meadow._input(click)
	assert(meadow._target == "MEADOWS_FOX" and meadow.editor.visible)
	assert(meadow.moon.cast_pose_frame == -1 and meadow.fire.clock < 0.0)
	assert(meadow._fox_cel.visible)
	var frozen: Vector2 = fox.position
	var water: float = meadow._water_seconds
	var lake_time: float = meadow.duplication_lake._surface_time
	var lake_serial: int = meadow.duplication_lake.clone_serial
	var time: Dictionary = meadow.world_clock.snapshot()
	var emot_age: float = meadow.utility_artifacts.antimemetic.age
	var luna_pos: Vector2 = meadow.actor.position
	var luna_cel: Texture2D = meadow.moon._sprite.texture
	assert(meadow.pause_world.mode == meadow.Pause.EDITOR and meadow.layer.process_mode == Node.PROCESS_MODE_DISABLED)
	assert(meadow._fx.visible and meadow._fx.material.get_shader_parameter("hacking"))
	for i in range(ceili(34.0*hz/60.0) if movie.is_empty() else 92):
		await process_frame
		if not movie.is_empty() and i%2 == 0:
			await _capture(movie,take)
			take+=1
		if not preview.is_empty() and i in [3,12,22,32]:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(preview + "/fox-%02d.png" % i)==OK)
	assert(meadow.editor.modulate.a > .99 and meadow._edit_size_outline.visible and meadow._edit_size_outline.get_parent() == meadow._fox_cel)
	assert(fox.position == frozen and is_equal_approx(meadow._water_seconds,water))
	assert(meadow.actor.position == luna_pos and meadow.moon._sprite.texture == luna_cel)
	assert(meadow.duplication_lake._surface_time == lake_time and meadow.duplication_lake.clone_serial == lake_serial)
	assert(meadow.world_clock.snapshot() == time and meadow.utility_artifacts.antimemetic.age == emot_age)
	assert(meadow._fx_time > 0.0 and is_equal_approx(meadow._fx.material.get_shader_parameter("strength"),meadow.HACK_TV_STRENGTH))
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
	assert(meadow._fox_cel.visible and not meadow._edit_size_outline.visible)
	assert(meadow._fox_cel.material.get_shader_parameter("rain_inking") != true)
	await physics_frame
	await physics_frame
	assert(meadow._water_seconds>water)
	assert(not meadow._fx.visible and meadow.pause_world.mode.is_empty() and meadow.layer.process_mode != Node.PROCESS_MODE_DISABLED)
	assert(meadow.world_clock.snapshot() != time and meadow.duplication_lake._surface_time > lake_time)
	if not movie.is_empty():
		for i in range(62):
			await process_frame
			if i%2 == 0:
				await _capture(movie,take)
				take+=1
	var empty: Vector2 = meadow.get_viewport_rect().size * Vector2(.61,.72)
	assert(meadow.press_tab(empty))
	meadow.hold_step(3.1)
	assert(meadow.open_target("MINIMAP") and not meadow._edit_size_outline.visible)
	assert(meadow.commit_target("MINIMAP",{"ZOOM":2}))
	assert(meadow.hud.zoom_steps==2 and not meadow.editor.visible)
	if not preview.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(preview + "/fox-after.png")==OK)
	print("MEADOWS LIVE HACK OK — real fox walks and stops; outline only, freeze, safe edit, map, resume")
	meadow.queue_free()
	await process_frame
	quit(0)


func _capture(path: String, frame: int) -> void:
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path+"/frame-%04d.png" % frame)==OK)
