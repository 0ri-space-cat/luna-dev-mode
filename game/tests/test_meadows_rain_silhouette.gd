extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Rain = preload("res://scripts/meadows/pink_rain.gd")
var capture := OS.get_environment("MEADOWS_RAIN_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw


func _test() -> void:
	root.size = Vector2i(1280,800)
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var fox = meadow._fox
	var luna = meadow.actor
	assert(fox.set_parameter("behavior_mode","IDLE"))
	fox.position = Vector2(525,470)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(650,506)
	luna.motion.reset_on_surface(luna.position,0.0)
	meadow.cam.position_smoothing_enabled = false
	for i in 12: await physics_frame
	await physics_frame
	var scene_art: Sprite2D = meadow._fox_cel
	assert(meadow._open_ordinary_item(meadow._hack_pick_rect(fox).get_center()))
	await process_frame
	await process_frame
	assert(meadow._edit_size_outline.visible and scene_art.material.get_shader_parameter("rain_inking") != true)
	assert(meadow.commit_target(fox.entity_id, {"size": 1.25}))
	assert(scene_art.material.get_shader_parameter("rain_inking") != true)
	luna.position = fox.position + Vector2(70,0)
	luna.motion.reset_on_surface(luna.position,0.0)
	for i in 12: await physics_frame
	assert(meadow.hud.activate_tool("remote"))
	var remote = meadow.remote
	var pointer := scene_art.get_global_transform_with_canvas() * scene_art.get_rect().get_center()
	assert(remote.open_fox(pointer))
	var active_rain: Rain = remote.fx
	active_rain.set_process(false)
	active_rain.advance(1.0)
	assert(scene_art.material.get_shader_parameter("rain_inking") != true)
	if not capture.is_empty():
		for i in 40: await process_frame
		await _frame()
		assert(root.get_texture().get_image().save_png(capture.path_join("01-контур.png")) == OK)
	for band: Vector4 in Rain.RAIN:
		assert(band.y + band.z + Rain.RECOLOR_SETTLE < active_rain.paint_time())
	remote._apply_fox(.6)
	assert(active_rain.elapsed == 0.0 and not active_rain.selecting)
	active_rain.advance(.43)
	assert(scene_art.material.get_shader_parameter("rain_inking") != true)
	assert(scene_art.coat_palette == &"original")
	if not capture.is_empty():
		await _frame()
		assert(root.get_texture().get_image().save_png(capture.path_join("02-падают.png")) == OK)
	# The wave is already visible while later bands are still airborne,
	# and the new palette only commits when the silhouette is fully covered.
	active_rain.advance(.19)
	assert(scene_art.material.get_shader_parameter("rain_inking") == true)
	var early_rows: Vector2 = scene_art.material.get_shader_parameter("rain_rows")
	var first_row := active_rain._art_rect.position.y / scene_art.texture.get_height()
	var last_row := active_rain._art_rect.end.y / scene_art.texture.get_height()
	assert(early_rows.x > first_row and early_rows.x < last_row)
	assert(scene_art.coat_palette == &"original" and not active_rain.committed)
	active_rain.advance(.19)
	var later_rows: Vector2 = scene_art.material.get_shader_parameter("rain_rows")
	assert(later_rows.x < early_rows.x and later_rows.x > first_row)
	if not capture.is_empty():
		await _frame()
		assert(root.get_texture().get_image().save_png(capture.path_join("02-б-волна.png")) == OK)
	active_rain.advance(active_rain.paint_time() - active_rain.elapsed + .01)
	assert(scene_art.material.get_shader_parameter("rain_inking") == true)
	var ink_full: Color = scene_art.material.get_shader_parameter("rain_ink")
	assert(ink_full == Rain.INKS[0] and ink_full.a == 1.0, "Original full-strength palette")
	assert(scene_art.coat_palette == &"glacier")
	if not capture.is_empty():
		await _frame()
		assert(root.get_texture().get_image().save_png(capture.path_join("03-печать.png")) == OK)
	active_rain.advance(1.0)
	await process_frame
	assert(not is_instance_valid(active_rain))
	assert(scene_art.material.get_shader_parameter("rain_inking") != true)
	if not capture.is_empty():
		await _frame()
		assert(root.get_texture().get_image().save_png(capture.path_join("04-готово.png")) == OK)
	if capture.is_empty():
		quit(0)
		return

	# A transparent isolated view makes the registered animated alpha
	# measurable, without grass or pause distortion contaminating the readout.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640,640)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var art := Sprite2D.new()
	art.position = Vector2(320,335)
	art.scale = Vector2.ONE * 1.15
	art.texture = scene_art.texture
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.material = scene_art.material.duplicate()
	art.material.set_shader_parameter("tail_phase",PI*.5)
	art.material.set_shader_parameter("tail_amount",1.0)
	art.material.set_shader_parameter("sniff",0.9)
	viewport.add_child(art)
	await _frame()
	var before := viewport.get_texture().get_image()
	var rain := Rain.new()
	rain.hold_editor([Color("#ed78c4"),Color("#ed78c4")])
	rain.bind_sprite(art)
	art.add_child(rain)
	rain.set_process(false)
	rain.advance(1.0)
	await _frame()
	var ink := viewport.get_texture().get_image()
	var mismatched := 0
	var dark_ink := 0
	var reference_alpha_pixels := 0
	for y in ink.get_height():
		for x in ink.get_width():
			var base := before.get_pixel(x,y)
			var color := ink.get_pixel(x,y)
			if absf(base.a-color.a) > 1.0/255.0:
				mismatched += 1
			if color.a > .65:
				reference_alpha_pixels += 1
				if color.r < .75*color.a:
					dark_ink += 1
	assert(reference_alpha_pixels > 5000 and mismatched == 0 and dark_ink == 0,
		"Same animated outline; no dark base pixels under the ink: %s %s %s" % [reference_alpha_pixels,mismatched,dark_ink])
	rain.release_editor()
	rain.advance(.11)
	await _frame()
	var reveal := viewport.get_texture().get_image()
	for y in reveal.get_height():
		for x in reveal.get_width():
			assert(absf(before.get_pixel(x,y).a-reveal.get_pixel(x,y).a)<=1.0/255.0)
	rain.advance(1.0)
	await _frame()
	await _frame()
	assert(before.get_data() == viewport.get_texture().get_image().get_data(),"Restore the original art exactly.")
	print("MEADOWS COLOR RAIN OK: animated alpha unchanged, no dark fringe on hold, full reveal restores the original")
	quit(0)
