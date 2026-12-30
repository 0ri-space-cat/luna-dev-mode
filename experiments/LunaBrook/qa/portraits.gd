extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var studio = preload("res://studio.tscn").instantiate()
	root.add_child(studio)
	studio.set_process(false)
	var path = OS.get_environment("CAPTURE_DIR")
	if not path: path = OS.get_user_data_dir()
	for k in 3:
		if k==2:
			studio.mannequins[0].rotation.y=0.
			studio.mannequins[1].rotation.y=-1.
			studio.mannequins[2].rotation.y=PI
		for actor in studio.mannequins:
			actor.pose(.20,float(k==1),0.)
		for j in 3: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join("after%d.png"%k))
	quit()
