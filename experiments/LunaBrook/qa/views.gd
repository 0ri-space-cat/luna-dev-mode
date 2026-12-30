extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var scene = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var path = OS.get_environment("CAPTURE_DIR")
	if not path: path = OS.get_user_data_dir()
	for i in 3:
		scene.view=i+1
		scene.clock=1.22+.78*i
		scene._process(0.)
		for j in 3: await RenderingServer.frame_post_draw
		var file=["brook.png","close.png","side.png"][i]
		root.get_texture().get_image().save_png(path.path_join(file))
	quit()
