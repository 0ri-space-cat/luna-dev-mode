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
	var bases := OS.get_environment("LUNA_EDGE_BANKS").split(",",false)
	if bases.is_empty():
		bases = PackedStringArray(["idle","walk","run","cast"])
	var render_count := 0
	for index: int in range(8):
		var aim := Vector2.from_angle(index*PI/4.)
		var facing: StringName = luna.DIRECTIONS[index]
		if "idle" in bases:
			luna.show_pose(Vector2.ZERO,0.,false,0.,aim)
			await _save(vp,luna,dest.path_join("%d-idle.png" % index))
			render_count += 1
		for mode: String in ["walk","run"]:
			if mode not in bases:
				continue
			var bank := "empty/%s/%s" % [mode, facing]
			var clip: Dictionary = luna._verified_locomotion(bank)
			if clip.is_empty():
				continue
			var elapsed := 0.0
			for slot in clip.frames.size():
				luna._gait_bank = bank
				luna.gait_ms = elapsed + 65.0
				luna.show_pose(aim,.1,mode=="run",0.,aim)
				assert(luna.source_key == bank)
				await _save(vp,luna,dest.path_join("%d-%s%d.png" % [index,mode,slot]))
				elapsed += float(clip.frames[slot].ms)
				render_count += 1
		if "cast" in bases:
			for slot in range(4):
				luna.show_cast(facing,slot,0.)
				await _save(vp,luna,dest.path_join("%d-cast%d.png" % [index,slot]))
				render_count += 1
	if "interaction" in bases:
		luna.show_fox_carry(0.0, 0.0)
		await _save(vp,luna,dest.path_join("carry.png"))
		for progress: int in [0,1]:
			for facing: int in [0,1]:
				luna.show_fox_ride(Vector2(0,-26),bool(facing),1.0,Vector2(0,-26),float(progress))
				await _save(vp,luna,dest.path_join("ride%d-%d.png" % [progress,facing]))
		for slot: int in [1,2]:
			luna._hover_clock = 0.0
			luna.show_weightless(.15 if slot == 1 else .9, 0.0)
			await _save(vp,luna,dest.path_join("vortex%d.png" % slot))
		render_count += 7
	print("LUNA EDGE CAPTURE OK: %d active cels at %.2f game zoom." % [render_count,CAMERA_ZOOM])
	quit()

func _save(vp: SubViewport, luna: Node2D, path: String) -> void:
	luna._hide_contact = true
	luna.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(vp.get_texture().get_image().save_png(path) == OK)
