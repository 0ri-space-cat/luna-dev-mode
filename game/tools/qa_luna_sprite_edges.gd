extends SceneTree
# Real production Sprite2D/material, one foot anchor in transparent viewport.
# Run with GL (not --headless), and set LUNA_EDGE_CAPTURE to an output folder.
const Visual = preload("res://scripts/meadows/luna_stroll_visual.gd")
const CAMERA_ZOOM := 1.24

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var dest := OS.get_environment("LUNA_EDGE_CAPTURE")
	if dest.is_empty() or DisplayServer.get_name() == "headless":
		push_error("A graphics renderer and LUNA_EDGE_CAPTURE are required.")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(dest) != OK:
		push_error("Can't create the sprite measurement folder.")
		quit(1)
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(430,370)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var luna = Visual.new()
	vp.add_child(luna)
	luna.position = Vector2(214.0,319.0)
	luna.scale = Vector2.ONE * CAMERA_ZOOM
	for index: int in [0,4]:
		var aim := Vector2.RIGHT if index == 0 else Vector2.LEFT
		luna.show_pose(Vector2.ZERO,0.,false,0.,aim)
		await _save(vp,luna,dest.path_join("%d-idle.png" % index))
		var bank := "empty/run/%s" % luna.DIRECTIONS[index]
		var clip: Dictionary = luna._catalog[bank]
		var elapsed := 0.0
		for slot in clip.frames.size():
			luna._gait_bank = bank
			luna.gait_ms = elapsed
			luna.show_pose(aim,.1,true,0.,aim)
			assert(luna.source_key == bank)
			await _save(vp,luna,dest.path_join("%d-run%d.png" % [index,slot]))
			elapsed += float(clip.frames[slot].ms)
	print("LUNA EDGE CAPTURE OK: two idles and eight active sprint frames at %.2f game zoom." % CAMERA_ZOOM)
	quit()

func _save(vp: SubViewport, luna: Node2D, path: String) -> void:
	luna._hide_contact = true
	luna.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(vp.get_texture().get_image().save_png(path) == OK)
