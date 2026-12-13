extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Turtle = preload("res://scripts/meadows/turtle_coat_profile.gd")

func _initialize() -> void:
	call_deferred("_test")


func _next(scene: Node) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_O
	event.ctrl_pressed = true
	event.shift_pressed = true
	event.pressed = true
	scene._input(event)


func _test() -> void:
	var scene = Entry.instantiate()
	scene.qa_turtle_enabled = true
	root.add_child(scene)
	await physics_frame
	var body = scene._turtle
	var art = scene._turtle_cel
	assert(art.coat_palette == &"original" and scene._fox_cel.coat_palette == &"original")
	assert(art.material.get_shader_parameter(&"coat_mask_has_trim"))
	assert(not art.set_coat_palette(&"glacier"))
	var original: Array = art.cels.duplicate()
	for index in original.size():
		var mask: Image = Turtle.MASKS[index].get_image()
		assert(Vector2(mask.get_size()) == original[index].get_size())
		var source: Image = original[index].get_image()
		var count := [0,0,0]
		for y in range(0, mask.get_height(), 3):
			for x in range(0, mask.get_width(), 3):
				var z := mask.get_pixel(x,y)
				var src := source.get_pixel(x,y)
				assert(z.r + z.g + z.b <= 1.014)
				if src.a == 0.0 or src.v < .34:
					assert(z.r == 0.0 and z.g == 0.0 and z.b == 0.0)
				for i in 3:
					if z[i] > .62:
						count[i] += 1
		assert(count[0] > 45 and count[1] > 330 and count[2] > 55, str(count))
	assert(Turtle.PALETTES.size() == 10)
	for id in [&"emerald", &"snow_blue", &"violet", &"pink"]:
		assert(art.set_coat_palette(id))
		assert(art.coat_palette == id and art.material.get_shader_parameter(&"coat_enabled"))
		assert(art.material.get_shader_parameter(&"fur_mid") == Color(Turtle.PALETTES[id][1]))
		assert(art.material.get_shader_parameter(&"accent_mid") == Color(Turtle.PALETTES[id][4]))
		assert(art.material.get_shader_parameter(&"trim_mid") == Color(Turtle.PALETTES[id][7]))
		assert(scene._fox_cel.coat_palette == &"original")
		var frames := {}
		var start: Vector2 = body.position
		var distance := 0.0
		for i in 680:
			await physics_frame
			distance = maxf(distance,body.position.distance_to(start))
			var index: int = art.cel_index
			frames[index] = true
			assert(art.texture == original[index])
			assert(art.coat_masks[index] == Turtle.MASKS[index])
			assert(art.material.get_shader_parameter(&"coat_mask") == Turtle.MASKS[index])
			if frames.has(0) and frames.has(1) and frames.has(2):
				break
		assert(frames.has(0) and frames.has(1) and frames.has(2) and distance > 2.0,
			str(id,": ",frames,", distance=",distance))
		# Enter the idle blink window without waiting for it to align with
		# a patrol stop. The live visual still chooses the blink cel normally.
		body.set_parameter("ai_enabled", false)
		for j in 14:
			await physics_frame
		art.phase = art.blink_period - .095
		await physics_frame
		await physics_frame
		assert(art.cel_index == 3 and art.texture == original[3])
		assert(art.material.get_shader_parameter(&"coat_mask") == Turtle.MASKS[3])
		body.set_parameter("ai_enabled", true)
	_next(scene)
	assert(art.coat_palette == &"original" and not art.material.get_shader_parameter(&"coat_enabled"))
	assert(body == scene.entities.get_entity("MEADOWS_TURTLE"))
	print("MEADOWS TURTLE COAT OK: 3 zones, 4 reference palettes, same 4 cels through real motion, ink, reset and no fox change")
	scene.queue_free()
	await process_frame
	quit(0)
