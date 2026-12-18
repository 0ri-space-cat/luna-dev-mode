extends SceneTree
const ENTRY = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _test() -> void:
	var meadow = ENTRY.instantiate()
	root.add_child(meadow)
	meadow.set_test_input(Vector2.ZERO)
	await _frames(20)
	var moon = meadow.moon
	var pose: Sprite2D = moon._sprite
	var origin := meadow.actor.position as Vector2
	var placement := pose.position
	var scale_before := pose.scale
	var phase: float = moon.idle_time
	await _frames(15)
	assert(moon.idle_time > phase and moon.visual_state == "idle")
	assert(pose.position == placement and pose.scale == scale_before)
	assert(meadow.actor.position == origin)
	assert(is_equal_approx(float(moon.palette.pose_material.get_shader_parameter("idle_weight")), 1.0))
	moon.idle_time = 1.74
	await _frames(2)
	assert(pose.texture == moon.SOUTH_BLINK and pose.texture.get_size() == moon._cel.get_size())
	var open_img: Image = moon._cel.get_image()
	var closed_img: Image = moon.SOUTH_BLINK.get_image()
	var changed := 0
	for y in open_img.get_height():
		for x in open_img.get_width():
			var a := open_img.get_pixel(x, y)
			var b := closed_img.get_pixel(x, y)
			assert(a.a == b.a)
			if a.a > 0.0 and a != b:
				assert(Rect2i(60, 69, 41, 19).has_point(Vector2i(x, y)))
				changed += 1
	assert(changed > 100)
	moon.idle_time = 1.84
	await _frames(2)
	assert(pose.texture == moon._cel)
	var empty: Vector2 = meadow.get_viewport_rect().size * Vector2(0.61, 0.72)
	assert(meadow.press_tab(empty))
	meadow.hold_step(3.1)
	assert(meadow.open_target("MINIMAP"))
	var frozen: float = moon.idle_time
	await _frames(20)
	assert(moon.idle_time == frozen)
	meadow.close_target()
	await _frames(15)
	assert(moon.idle_time > frozen)
	meadow.set_test_input(Vector2.RIGHT)
	await _frames(12)
	assert(moon.visual_state == "walk")
	assert(float(moon.palette.pose_material.get_shader_parameter("idle_weight")) == 0.0)
	meadow.set_test_input(Vector2.ZERO)
	await _frames(25)
	assert(moon.direction == &"east" and moon.visual_state == "idle" and pose.texture != moon.SOUTH_BLINK)
	for i in 8:
		moon.show_pose(Vector2.ZERO,0.,false,0.,Vector2.from_angle(i * PI / 4.0))
		assert(moon.palette.pose_material.get_shader_parameter("edge_clarity") == moon.IDLE_FINISH.x)
		assert(pose.texture == moon._cel)
		moon.idle_time = 1.74
		moon.advance_idle(.01,true)
		var mat: ShaderMaterial = moon.palette.pose_material
		assert((mat.get_shader_parameter("lens_a").z > 0) == (i in [0,1,3,4]))
		assert((mat.get_shader_parameter("lens_b").z > 0) == (i in [1,3]))
		moon.advance_idle(.01,false)
		assert(mat.get_shader_parameter("lens_a") == Vector4.ZERO)
		assert(mat.get_shader_parameter("lens_b") == Vector4.ZERO)
	print("MEADOWS LUNA IDLE OK: eye-only blink, fixed anchor, world freeze/resume, original gait")
	quit()
