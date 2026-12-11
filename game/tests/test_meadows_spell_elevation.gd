extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _fixture(element: int, ledge: bool, height: float, expected_pose: int = 3) -> void:
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var fox = scene.entities.get_entity("MEADOWS_FOX")
	fox.set_parameter("ai_enabled",false)
	scene.actor.position = Vector2(510,450)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene.moon.direction = &"east"
	fox.position = Vector2(738,450)
	fox.motion.reset_on_surface(fox.position,height)
	# F6 is currently one traversable floor. Add a real independent support
	# here; with a rock face in the ray it must not be possible to hit through it.
	fox.surfaces.append({"bounds":Rect2(708,395,118,110),"height":height})
	scene._surfaces.append({"bounds":Rect2(708,395,118,110),"height":height})
	if ledge:
		var wall := {"bounds":Rect2(671,406,10,96),"height":height + 14.0,"layer":1}
		scene._walls.append(wall)
		scene._build_wall(wall)
	scene.cam.position_smoothing_enabled = false
	for i in 4:
		await physics_frame
	assert(fox.motion.grounded and is_equal_approx(fox.motion.elevation,height))
	var world_cursor: Vector2 = fox.position - Vector2(0,height+fox.body_height()*.48)
	var click: Vector2 = scene.get_viewport().get_canvas_transform() * world_cursor
	var hp: int = fox.get_parameter("health")
	var foot: Vector2 = fox.position
	assert(scene.magic.select(element))
	assert(scene.request_cast_at(click),"The raised creature is targetable even behind a wall.")
	var lowered := false
	var extended := false
	for i in 60:
		await physics_frame
		if scene.moon.cast_pose_frame == expected_pose:
			extended = true
		if scene.moon.cast_pose_frame == scene.moon.CAST_LOWER:
			lowered = true
	assert(scene.fire.releases == 1 and extended and lowered)
	if element == 3:
		assert(scene.fire.terminal == &"gust" and fox.position.is_equal_approx(foot))
	elif ledge:
		assert(scene.fire.terminal == &"wall" and scene.fire.last_receiver.is_empty() and fox.get_parameter("health") == hp)
	else:
		assert(scene.fire.terminal == &"body" and scene.fire.last_receiver == &"MEADOWS_FOX",
			"A true 3D shot reaches an elevated target when line of fire is clear.")
	scene.queue_free()
	await process_frame


func _test() -> void:
	for element in 3:
		await _fixture(element,false,210.0)
	await _fixture(0,true,210.0)
	await _fixture(0,false,118.0,1)
	await _fixture(3,false,210.0)
	print("MEADOWS SPELL ELEVATION OK: three direct shots reach high fox, solid ledge blocks, floor wind leaves high fox alone")
	quit()
