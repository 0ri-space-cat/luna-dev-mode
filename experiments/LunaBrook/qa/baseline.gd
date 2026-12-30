extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var source = load("res://meadow.tscn")
	var path = OS.get_environment("CAPTURE_DIR")
	if not path: path = OS.get_user_data_dir()
	RenderingServer.set_default_clear_color(Color("e6f4df"))
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation.x=-.45559867
	cam.size=3.36
	cam.position=Vector3.UP*1.21 + cam.basis.z*32.
	var poses=[]
	for i in 3:
		var s=source.instantiate()
		root.add_child(s)
		s.set_process(false)
		s.zoom=cam.size
		s.view_center=Vector3.UP*1.21
		s.girl.position=Vector3((i-1)*1.79-.025,0,0)
		s.girl.rotation.y=[.35,PI/2.,PI+.54][i]
		s.update_ink()
		for o in s.get_children():
			if o in [s.girl,s.wand,s.cam]: continue
			if o is CanvasLayer:
				o.visible=i==0
				s.tip.hide()
			elif o is Node3D: o.hide()
		poses.append(s)
	cam.current=true
	for k in 2:
		for s in poses:
			s.cycle=.20*TAU
			s.speed=k*2.
			s.elapsed=0.
			s.animate(.0,false)
		for j in 3: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join("before%d.png"%k))
	quit()
