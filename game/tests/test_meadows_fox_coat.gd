extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Art = preload("res://scripts/meadows/meadow_fox_visual.gd")

func _initialize() -> void:
	call_deferred("_test")


func _toggle(scene: Node) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_P
	event.ctrl_pressed = true
	event.shift_pressed = true
	event.pressed = true
	scene._input(event)


func _capture(path: String, name: String) -> void:
	if path.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(name + ".png")) == OK)


func _test() -> void:
	var path := OS.get_environment("MEADOWS_COAT_QA")
	if not path.is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var art = scene._fox_cel
	var body = scene._fox
	assert(art.coat_palette == &"original")
	assert(not art._fox_material.get_shader_parameter(&"coat_enabled"))
	assert(not art.set_coat_palette(&"invalid") and art.coat_palette == &"original")
	var original: Array = art.cels.duplicate()
	var poses := [[Art.LOAF_ART,Art.LOAF_MASK]]
	poses.append_array(Art.REST_ART["fox"])
	for i in Art.Fall.CELS["fox"].size():
		poses.append([Art.Fall.CELS["fox"][i],Art.Fall.MASKS["fox"][i]])
	for i in original.size():
		poses.append([original[i],Art.COAT_MASKS[i]])
	for pose in poses:
		var mask: Image = pose[1].get_image()
		assert(Vector2(mask.get_size()) == pose[0].get_size(),pose[0].resource_path)
		var ink_pixels := 0
		var painted_pixels := 0
		var accent_pixels := 0
		var frame: Image = pose[0].get_image()
		for y in range(0, mask.get_height(), 3):
			for x in range(0, mask.get_width(), 3):
				var data := mask.get_pixel(x,y)
				var src := frame.get_pixel(x,y)
				if src.a > .99 and src.v < .40:
					assert(data.r == 0.0 and data.g == 0.0,str([pose[0].resource_path,x,y]))
					ink_pixels += 1
				if data.r > .8:
					painted_pixels += 1
				if data.g > .8:
					accent_pixels += 1
		assert(ink_pixels > 300 and painted_pixels > 200 and accent_pixels > 30,str([pose[0].resource_path,ink_pixels,painted_pixels,accent_pixels]))
	body.set_parameter("ai_enabled", false)
	await _capture(path,"01-original")
	_toggle(scene)
	await process_frame
	assert(art.coat_palette == &"glacier")
	assert(art._fox_material.get_shader_parameter(&"coat_enabled"))
	assert(art._rider_material.get_shader_parameter(&"coat_enabled"))
	assert(art._fox_material.get_shader_parameter(&"cream_cooling") == 1.0)
	assert(art._rider_material.get_shader_parameter(&"cream_cooling") == 1.0)
	await _capture(path,"02-glacier")
	body.set_parameter("ai_enabled", true)
	var frames := {}
	var blink_seen := false
	var jump := false
	var moving := false
	for i in 570:
		await physics_frame
		assert(art.coat_palette == &"glacier")
		assert(art.texture == original[art.cel_index])
		if float(art._fox_material.get_shader_parameter("eyelid")) > .5:
			assert(art.cel_index == 0)
			blink_seen = true
		assert(art._fox_material.get_shader_parameter(&"coat_mask") == Art.COAT_MASKS[art.cel_index])
		assert(art._rider_material.get_shader_parameter(&"coat_mask") == Art.COAT_MASKS[art.cel_index])
		if not frames.has(art.cel_index):
			frames[art.cel_index] = true
			await _capture(path,"cel-%d" % art.cel_index)
		if not jump and art.pose == "leap":
			jump = true
			await _capture(path,"03-leap")
		if not moving and art.pose in ["walk","trot"]:
			moving = true
			await _capture(path,"04-move")
		if frames.size() == 3 and blink_seen and jump and moving:
			break
	assert(frames.size() == 3 and blink_seen and jump and moving and art.tail_phase > 1.0, str(frames, " jump=", jump, " moving=", moving))
	_toggle(scene)
	await process_frame
	assert(art.coat_palette == &"original" and not art._fox_material.get_shader_parameter(&"coat_enabled"))
	assert(art._fox_material.get_shader_parameter(&"cream_cooling") == 0.0)
	assert(art._rider_material.get_shader_parameter(&"cream_cooling") == 0.0)
	print("MEADOWS FOX COAT OK: shortcut, standing blink, registered masks, ink, blink, gait, leap, rider layer, reset")
	scene.queue_free()
	await process_frame
	quit(0)
