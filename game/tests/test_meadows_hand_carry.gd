extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

var scene: Node


func _initialize() -> void:
	call_deferred("_test")


func _take() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.pressed = true
	scene._input(event)


func _capture(name: String) -> void:
	var directory := OS.get_environment("MEADOWS_CARRY_PROOF")
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	var hand: Vector2 = scene.moon.get_global_transform_with_canvas() * scene._fox_cel._palm
	var rect := Rect2i(Vector2i(hand) - Vector2i(126,199), Vector2i(252,360))
	assert(rendered.get_region(rect).save_png(directory.path_join(name + ".png")) == OK)


func _run(enabled: bool, asleep: bool, preferred: StringName) -> void:
	if is_instance_valid(scene):
		scene.queue_free()
		await process_frame
	scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var actor = scene.actor
	var fox = scene._fox
	var visual = scene._fox_cel
	assert(fox.set_parameter("pickable",true))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(fox.set_parameter("ai_enabled",enabled))
	assert(fox.set_parameter("asleep",asleep))
	actor.position = fox.position - Vector2(26,0)
	actor.motion.reset_on_surface(actor.position,0.0)
	scene.moon.direction = &"east"
	# Only the random number is controlled. F drives the actual pickup.
	var rng := RandomNumberGenerator.new()
	for seed: int in 32:
		rng.seed = seed
		if (rng.randf() < .55) == (preferred == &"tuck"):
			visual._carry_rng.seed = seed
			break
	_take()
	assert(fox.is_carried_by(actor))
	var frames := {}
	var farthest_angle := 0.0
	for tick: int in 66:
		await physics_frame
		assert(fox.is_carried_by(actor))
		if tick < 15:
			continue
		var point: Vector2 = visual.position + visual.carry_contact()
		assert(point.distance_to(visual._palm) < .05, "Every pose supports the same point on the moving palm.")
		frames[visual.cel_index] = true
		farthest_angle = maxf(farthest_angle,absf(visual.rotation))
		if preferred == &"wiggle" and enabled and not asleep and tick in [17, 26, 34, 55]:
			await _capture("Недовольство-%02d" % tick)
		if preferred == &"tuck" and enabled and not asleep and tick == 35:
			await _capture("Поджала лапки")
	if enabled and not asleep:
		assert(visual.held_reaction == preferred and visual.cel_index == visual.TUCK_CEL)
		assert(frames.size() == (3 if preferred == &"wiggle" else 1))
		assert(farthest_angle > .04 if preferred == &"wiggle" else is_zero_approx(farthest_angle))
	else:
		assert(visual.held_reaction == &"none" and is_zero_approx(farthest_angle))
	assert(fox.get_parameter("asleep") == asleep and fox.get_parameter("ai_enabled") == enabled)
	_take()
	assert(not fox.is_carried_by(actor))


func _test() -> void:
	await _run(true,false,&"tuck")
	await _run(true,false,&"wiggle")
	await _run(false,false,&"wiggle")
	await _run(true,true,&"wiggle")
	print("MEADOWS HAND CARRY OK — both reactions through F, palm pin, sleeping and no-AI guards, release")
	scene.queue_free()
	await process_frame
	quit(0)
