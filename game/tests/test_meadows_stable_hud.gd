extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var origin := Vector2(640,450)
	scene.actor.position = origin
	scene.actor.motion.reset_on_surface(origin,0.0)
	scene.cam.position_smoothing_enabled = false
	for i in 4:
		await physics_frame
	var old_camera: Vector2 = scene.cam.position
	var hud_transform: Transform2D = scene.hud.get_global_transform_with_canvas()
	var hud_center: Vector2 = scene.hud.tool_center()
	var atlas: String = scene.moon._catalog["wand/aim/south_east"]["sheet"]
	assert(atlas.ends_with("south-east-whole-cels.webp"))
	for k in 4:
		scene.moon.show_cast(&"south_east",k,0.0)
		var clip: Dictionary = scene.moon._catalog["wand/aim/south_east"]
		var frame: Dictionary = clip["frames"][k]
		var fit: Vector2 = scene.moon.palette.pose_material.get_shader_parameter("head_scale")
		assert(is_equal_approx(fit.x,153.0 / (139.0 if k < 2 else 140.0)))
		assert(float(frame["tip"][1]) >= 117.0 and float(frame["grip"][1]) >= 117.0)
	scene.moon.show_pose(Vector2.ZERO,0.0,false,0.0,Vector2(1,1))
	assert(scene.moon.palette.pose_material.get_shader_parameter("head_scale")==Vector2.ONE)
	scene.set_test_input(Vector2.LEFT)
	for i in 58:
		await physics_frame
		assert(scene.hud.get_global_transform_with_canvas().is_equal_approx(hud_transform))
		assert(scene.hud.tool_center().is_equal_approx(hud_center))
	assert(scene.cam.position.distance_to(old_camera)>12.0, "Test actually pans the world camera.")
	print("MEADOWS SCREEN-STABLE HUD OK: camera pans; HUD is fixed; SE head registration only applies to the cast bank.")
	scene.queue_free()
	await process_frame
	quit()
