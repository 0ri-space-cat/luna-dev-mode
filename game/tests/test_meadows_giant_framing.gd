extends SceneTree
const Session = preload("res://scenes/meadows/meadow_session.tscn")
var host: Node
var world: Node
var hz := 60

func _initialize():
	call_deferred("_test")

func frames(count: int):
	for i in count: await physics_frame
	await process_frame


func place(body: Node, at: Vector2):
	body.position = at
	body.motion.reset_on_surface(at,0.)
	body._sync_projection()

func _test():
	hz = 30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second = hz
	root.size = Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host = Session.instantiate()
	host.profile_path = "user://giant_frame_%d.json" % OS.get_process_id()
	host.display_path = "user://giant_frame_%d.cfg" % OS.get_process_id()
	root.add_child(host)
	current_scene = host
	await frames(12)
	world = host.world
	var actor: Node = world.actor
	var fox: Node = world._fox
	var tools: Node = world.utility_artifacts
	assert(fox.set_parameter("behavior_mode","IDLE"))
	var camera: Camera2D = world.cam
	var normal := camera.zoom
	for y in [390,460,520]:
		place(fox,Vector2(550,y))
		place(actor,Vector2(795,y+5))
		await frames(5)
		assert(fox.set_parameter("size",world.parameters.GIANT_SIZE))
		await frames(hz*2)
		var art: Sprite2D = world._fox_cel
		var painted := art.get_global_transform_with_canvas()*art.get_rect()
		var view: Rect2 = host.game_viewport.get_visible_rect()
		var sky: float = camera.get_screen_center_position().y - view.size.y*.5/camera.zoom.y
		assert(camera.zoom.x < normal.x)
		assert(view.has_point(actor.get_global_transform_with_canvas().origin))
		assert(view.has_point(fox.get_global_transform_with_canvas().origin))
		assert(sky >= world.CAMERA_ART.position.y - 1.)
		if y==390:
			# The head extends beyond the artwork. Use all the available sky.
			assert(absf(sky-world.CAMERA_ART.position.y)<1.,str(sky))
		else:
			assert(view.encloses(painted),str([view,painted]))
		assert(tools.configure_camera("LOCKED",""))
		var locked := camera.position
		var wide := camera.zoom
		assert(fox.set_parameter("size",1.))
		await frames(hz)
		assert(camera.position.is_equal_approx(locked) and camera.zoom.is_equal_approx(wide))
		assert(tools.configure_camera("FOLLOW",""))
		await frames(hz)
		assert(camera.zoom.is_equal_approx(normal) and camera.position.y>locked.y)
	print("PASS F6 giant framing ",root.size," @",hz)
	quit()
