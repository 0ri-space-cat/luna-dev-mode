extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var preview := OS.get_environment("TURTLE_QA_OUT")
	if not preview.is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var meadow = Entry.instantiate()
	meadow.qa_turtle_enabled = true
	root.add_child(meadow)
	await physics_frame
	var turtle = meadow.entities.get_entity("MEADOWS_TURTLE")
	var fox = meadow.entities.get_entity("MEADOWS_FOX")
	assert(is_instance_valid(turtle) and is_instance_valid(fox) and turtle != fox)
	assert(turtle.record.category == "turtle" and turtle.get_parameter("alive"))
	assert(is_equal_approx(float(turtle.get_parameter("speed")), .4))
	assert(is_equal_approx(float(turtle.get_parameter("size")), .8))
	assert(not turtle.get_parameter("rideable") and turtle.motion.grounded)
	for i in 69:
		await physics_frame
	var slow_start: Vector2 = turtle.position
	for i in 13:
		await physics_frame
	var slow: float = turtle.position.distance_to(slow_start)
	assert(slow > 1.0, "The turtle must physically move, not just animate.")
	meadow.actor.position = turtle.position - Vector2(54,0)
	meadow.actor.motion.reset_on_surface(meadow.actor.position,0.0)
	meadow.moon.direction = &"east"
	meadow.cam.position_smoothing_enabled = false
	await physics_frame
	assert(not is_instance_valid(meadow._edit_size_outline))
	assert(meadow.hud.map_marker("turtle",meadow.map_points()["turtle"])["texture"] != null)
	if not preview.is_empty():
		await _capture(preview+"/before.png")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = meadow._hack_pick_rect(turtle).get_center()
	meadow._input(click)
	assert(meadow._target == "MEADOWS_TURTLE" and meadow.editor.visible)
	assert(meadow._turtle_cel.visible and meadow._turtle_cel.material.get_shader_parameter("rain_inking") != true)
	var frozen: Vector2 = turtle.position
	var water: float = meadow._water_seconds
	for i in 36:
		await process_frame
	assert(turtle.position == frozen and is_equal_approx(float(meadow._water_seconds),water))
	assert(not meadow.commit_target("MEADOWS_TURTLE",{"material":"METAL"}))
	meadow.editor.show_tab("Поведение")
	meadow.editor.controls["speed"].value = .8
	assert(is_equal_approx(float(meadow.editor.pending["speed"]),.8))
	if not preview.is_empty():
		await _capture(preview+"/editor.png")
	assert(meadow.commit_target("MEADOWS_TURTLE",meadow.editor.pending))
	assert(meadow.entities.get_entity("MEADOWS_TURTLE") == turtle)
	assert(is_equal_approx(float(turtle.get_parameter("speed")),.8))
	assert(meadow._turtle_cel.visible and not meadow._edit_size_outline.visible)
	var fast_start: Vector2 = turtle.position
	for i in 13:
		await physics_frame
	var fast: float = turtle.position.distance_to(fast_start)
	assert(fast > slow * 1.35, "The edited speed must change physical displacement.")
	assert(meadow._water_seconds > water)
	if not preview.is_empty():
		await _capture(preview+"/after.png")
	print("MEADOWS TURTLE HACK OK — real walk, same TAB editor, paused water, protected field, changed speed: ", slow, " → ", fast)
	meadow.queue_free()
	await process_frame
	quit(0)


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path)==OK)
