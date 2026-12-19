extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

var _contacts := 0

func _initialize() -> void:
	call_deferred("_test")


func _pace(scene, size: float, speed := 1.4, ticks := 55) -> Dictionary:
	var fox = scene._fox
	var luna = scene.actor
	assert(fox.set_parameter("behavior_mode","IDLE"))
	luna.position = Vector2(785,415)
	luna.motion.reset_on_surface(luna.position,0.0)
	fox.position = Vector2(480,415)
	fox.motion.reset_on_surface(fox.position,0.0)
	assert(fox.set_parameter("size",size))
	assert(fox.set_parameter("speed",speed))
	for i in 15:
		await physics_frame
		assert(is_zero_approx(scene.cam.offset.y))
	var hud_pose: Transform2D = scene.hud.get_global_transform_with_canvas()
	var start: Vector2 = fox.position
	_contacts = 0
	assert(fox.set_parameter("behavior_mode","CHASE"))
	var peak := 0.0
	var walked := false
	for i in ticks:
		await physics_frame
		peak = maxf(peak, absf(scene.cam.offset.y * scene.cam.zoom.y))
		walked = walked or scene._fox_cel.pose == "walk"
		assert(fox.motion.grounded and fox.recoveries == 0)
		assert(scene.hud.get_global_transform_with_canvas().is_equal_approx(hud_pose))
	var distance: float = fox.position.distance_to(start)
	var contacts := _contacts
	assert(is_equal_approx(fox.get_parameter("speed"),speed) and contacts > 0, str([fox.get_parameter("speed"), contacts, distance]))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	var stopped: Vector2 = fox.position
	for i in 20:
		await physics_frame
	assert(_contacts == contacts and stopped.distance_to(fox.position) < .1)
	assert(is_zero_approx(scene.cam.offset.y))
	print("Fox size ",size,": ",distance," px, ",contacts," planted steps, peak ",peak," screen px")
	return {"distance":distance,"peak":peak,"walked":walked}


func _test() -> void:
	root.size = Vector2i(1280,800)
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	assert(scene._fox.set_parameter("target_group","LUNA"))
	scene._fox_cel.paw_contact.connect(func(_foot, _size): _contacts += 1)
	var normal := await _pace(scene,1.0)
	var giant_size: float = scene.parameters.GIANT_SIZE
	var giant := await _pace(scene,giant_size)
	var restored := await _pace(scene,1.0)
	assert(giant.distance < normal.distance * .8 and giant.distance > normal.distance * .65)
	assert(is_zero_approx(normal.peak) and giant.peak > 3.0 and giant.peak <= scene.FOX_TREMOR_MAX_PX,
		"Giant footsteps must clear the former shake cap, while normal steps stay still.")
	assert(absf(restored.distance - normal.distance) < .1 and is_zero_approx(restored.peak))
	var slow := await _pace(scene,1.0,.46,85)
	var heavy_walk := await _pace(scene,5.0,.46,85)
	assert(slow.walked and heavy_walk.walked)
	assert(heavy_walk.distance < slow.distance * .93 and heavy_walk.distance > slow.distance * .85)
	assert(heavy_walk.peak > .1 and heavy_walk.peak < giant.peak)
	assert(scene._fox.set_parameter("speed",1.4))
	# Camera tool must keep a steady composition even while the fox takes steps.
	assert(scene._fox.set_parameter("size",giant_size))
	assert(scene.hud.activate_tool("camera"))
	assert(scene.utility_artifacts.toggle_camera())
	assert(scene._fox.set_parameter("behavior_mode","CHASE"))
	var before_lock := _contacts
	for i in 45:
		await physics_frame
		assert(is_zero_approx(scene.cam.offset.y))
	assert(_contacts > before_lock)
	scene.utility_artifacts.return_camera()
	# Moving in the air doesn't count as a footfall.
	scene._fox._take_off(185.0)
	var before_air := _contacts
	for i in 8:
		await physics_frame
		assert(not scene._fox.motion.grounded and is_zero_approx(scene.cam.offset.y))
	assert(_contacts == before_air)
	scene.queue_free()
	await process_frame
	quit()
