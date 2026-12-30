extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var scene = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var path = OS.get_environment("CAPTURE_DIR")
	if not path: path = OS.get_user_data_dir()
	for j in 3: await RenderingServer.frame_post_draw
	for frame in 376:
		scene.walk = frame>=24 and frame<353
		scene.view = 1 if frame<84 or frame>=304 else (3 if frame<162 else 2)
		scene._process(1./24.)
		if frame>=353:
			scene.girl.rotation.y=lerp_angle(scene.girl.rotation.y,.35,.21)
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		img.save_jpg(path.path_join("brook%03d.jpg"%frame),.97)
	quit()
