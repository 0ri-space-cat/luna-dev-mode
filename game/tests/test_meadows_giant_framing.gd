extends SceneTree
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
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
		place(actor,Vector2(795,mini(y+5,465)))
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
		assert(actor.motion.grounded and world.native_perimeter_clear(actor.position,0.,actor.foot_radius(),true))
		if y==520:
			tools.portals.aim_scale = .82
			assert(world.save_meadow_profile())
		assert(tools.configure_camera("FOLLOW",""))
		await frames(hz)
		assert(camera.zoom.is_equal_approx(normal) and camera.position.y>locked.y)
		if y==520:
			var snapshot := Profile.Store.new().read_snapshot(world.profile_path)
			assert(not snapshot.is_empty())
			for invalid in [{"meadow_zoom_ratio":0.},{"meadow_zoom_ratio":NAN},{"portal_aim_scale":99.}]:
				var broken := snapshot.duplicate(true)
				broken.merge(invalid,true)
				assert(not world.restore_meadow_profile(broken))
				assert(world.actor==actor and not tools.camera_locked)
			tools.portals.aim_scale=1.25
			assert(world.restore_meadow_profile(snapshot))
			await frames(4)
			assert(tools.camera_locked and camera.position.is_equal_approx(locked))
			assert(camera.zoom.is_equal_approx(wide),str([camera.zoom,wide]))
			assert(is_equal_approx(tools.portals.aim_scale,.82))
			snapshot.erase("portal_aim_scale")
			snapshot.erase("meadow_zoom_ratio")
			assert(world.restore_meadow_profile(snapshot))
			assert(camera.zoom.is_equal_approx(normal) and tools.portals.aim_scale==1.)
	assert(tools.configure_camera("FOLLOW",""))
	assert(host.set_display_mode("WINDOWED"))
	await frames(4)
	assert(world._fox.set_parameter("size",world.parameters.GIANT_SIZE))
	await frames(hz*2)
	assert(tools.configure_camera("LOCKED",""))
	var window_zoom := camera.zoom
	var window_center := camera.position
	assert(host.set_display_mode("FULLSCREEN"))
	await frames(5)
	var extent := Vector2(host.game_viewport.size)/camera.zoom
	assert(extent.x<=world.CAMERA_ART.size.x+.1 and extent.y<=world.CAMERA_ART.size.y+.1,str([extent,window_zoom,camera.zoom]))
	assert(is_equal_approx(Profile.make(world).meadow_zoom_ratio*world.MEADOW_ZOOM,window_zoom.x))
	assert(host.set_display_mode("WINDOWED"))
	await frames(5)
	assert(camera.position.is_equal_approx(window_center) and camera.zoom.is_equal_approx(window_zoom))
	print("PASS F6 giant framing ",root.size," @",hz)
	quit()
