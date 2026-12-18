extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	root.size = Vector2i(1280,800)
	if not OS.get_environment("HACK_QA_OUT").is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var point: Vector2 = meadow.get_viewport_rect().size * Vector2(0.61,0.72)
	assert(meadow.press_tab(point))
	meadow.hold_step(3.1)
	assert(meadow.open_target("LUNA"))
	var editor: Control = meadow.editor
	assert(editor.size == Vector2(318,410))
	var dir := OS.get_environment("HACK_QA_OUT")
	if not dir.is_empty():
		await RenderingServer.frame_post_draw
		var editor_bounds := editor.get_global_rect()
		var scene := root.get_texture().get_image()
		assert(scene.save_png(dir+"/godot-hack-luna.png") == OK)
		# Compare the unchanged header/footer/shell, not the live target fields.
		for child in editor.get_children():
			if child != editor.get_child(0):
				child.hide()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(dir+"/godot-hack-chrome.png") == OK)
		editor.hide()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(dir+"/godot-hack-under.png") == OK)
		print("HACK_VISUAL_RECT ", editor_bounds.position, " ", editor_bounds.size, " FRAME ", scene.get_size())
	for edge in [Vector2(3,240),Vector2(1277,240),Vector2(600,790),Vector2(580,4)]:
		editor.place_near(edge,Vector2(1280,800))
		assert(Rect2(Vector2.ZERO,Vector2(1280,800)).encloses(editor.get_global_rect()))
	assert(not meadow.commit_target("LUNA",{"health":30}))
	editor.show_tab("Физика")
	editor.controls["speed"].value=1.5
	assert(is_equal_approx(float(editor.pending["speed"]),1.5))
	assert(meadow.commit_target("LUNA",editor.pending))
	assert(is_equal_approx(float(meadow.actor.get_parameter("speed")),1.5))
	assert(meadow.pause_world.mode.is_empty())
	print("MEADOWS NEON HACK OK — real edit, protected field, four edges, resume")
	meadow.queue_free()
	await process_frame
	quit(0)
