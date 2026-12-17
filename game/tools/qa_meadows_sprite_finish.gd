extends SceneTree
# Run with the GL renderer and LUNA_PROOF set to a writable directory.
# Captures the production Sprite2D/material with one camera scale and foot anchor.
const Visual = preload("res://scripts/meadows/luna_stroll_visual.gd")

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(320,266)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.size = vp.size
	bg.color = Color("98b453")
	vp.add_child(bg)
	var luna = Visual.new()
	vp.add_child(luna)
	luna.position = Vector2(158,247)
	var dest := OS.get_environment("LUNA_PROOF")
	if dest.is_empty() or DisplayServer.get_name() == "headless":
		push_error("A graphics renderer and LUNA_PROOF are required")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(dest) != OK:
		push_error("Cannot create LUNA_PROOF directory")
		quit(1)
		return
	for i in 8:
		var facing: StringName = luna.DIRECTIONS[i]
		var aim := Vector2.from_angle(i * PI/4.0)
		luna.show_pose(Vector2.ZERO,0.,false,0.,aim)
		_check_finish(luna, "empty/idle/%s" % facing)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dest.path_join("%d-idle.png" % i))
		for k in 4:
			luna.gait_ms = 0.0
			luna._gait_bank = "empty/walk/%s" % facing
			var clip: Dictionary = luna._catalog[luna._gait_bank]
			for j in k:
				luna.gait_ms += float(clip.frames[j].ms)
			luna.show_pose(aim,.1,false,0.,aim)
			_check_finish(luna, "empty/walk/%s" % facing)
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png(dest.path_join("%d-walk%d.png" % [i,k]))
		for k in 4:
			luna.show_cast(facing,k,0.0)
			_check_finish(luna, luna.cast_bank(facing))
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png(dest.path_join("%d-cast%d.png" % [i,k]))
		if i == 0 or i == 4:
			for k in 4:
				luna.gait_ms = 0.0
				luna._gait_bank = "empty/run/%s" % facing
				var clip: Dictionary = luna._catalog[luna._gait_bank]
				for j in k:
					luna.gait_ms += float(clip.frames[j].ms)
				luna.show_pose(aim,.1,true,0.,aim)
				_check_finish(luna, "empty/run/%s" % facing)
				await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_png(dest.path_join("%d-run%d.png" % [i,k]))
	luna.show_fox_carry(0.0, 0.0)
	_check_finish(luna, "")
	luna.show_fox_ride(Vector2.ZERO, false, 1.0, Vector2.ZERO, 1.0)
	_check_finish(luna, "")
	vp.queue_free()
	await process_frame
	print("LUNA EDGE FINISH OK: 80 renders; pose-local uniforms, linear filtering and atlas bounds checked.")
	quit()

func _check_finish(luna, key: String) -> void:
	var expected: Vector2 = Visual.EDGE_FINISH.get(key, Vector2.ZERO)
	var mat: ShaderMaterial = luna.palette.pose_material
	assert(is_equal_approx(float(mat.get_shader_parameter("edge_clarity")), expected.x))
	assert(is_equal_approx(float(mat.get_shader_parameter("line_relief")), expected.y))
	assert(is_equal_approx(float(mat.get_shader_parameter("outline_taper")), float(Visual.OUTLINE_TAPER.get(key, 0.0))))
	assert(is_equal_approx(float(mat.get_shader_parameter("walk_profile_clarity")), float(Visual.WALK_PROFILE_CLARITY.get(key, 0.0))))
	assert(luna._sprite.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR)
	var bounds: Vector4 = mat.get_shader_parameter("cel_uv_bounds")
	if expected != Vector2.ZERO and luna._sprite.texture is AtlasTexture:
		var texture: AtlasTexture = luna._sprite.texture
		assert(is_equal_approx(bounds.x,texture.region.position.x/texture.atlas.get_width()))
		assert(is_equal_approx(bounds.y,texture.region.position.y/texture.atlas.get_height()))
	else:
		assert(bounds == Vector4(0,0,1,1))
