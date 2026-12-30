extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var studio = preload("res://studio.tscn").instantiate()
	root.add_child(studio)
	studio.set_process(false)
	var path = OS.get_environment("CAPTURE_DIR")
	if not path: path = OS.get_user_data_dir()
	for j in 3: await RenderingServer.frame_post_draw
	for frame in 150:
		var t = frame/30.
		var turn = smoothstep(2.2,3.8,t)
		var walk = smoothstep(.47,1.,t)*(1.-smoothstep(4.37,4.96,t))
		for i in 3:
			var actor = studio.mannequins[i]
			actor.rotation.y = [.35,PI/2.,PI+.54][i]+[-.73,-PI,-.86][i]*turn
			actor.pose(t,walk,t)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join("walk%03d.png"%frame))
	quit()
