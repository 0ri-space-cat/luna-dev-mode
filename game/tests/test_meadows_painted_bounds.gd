extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var capture := OS.get_environment("MEADOWS_EDGES_CAPTURE")
var compact := OS.get_environment("MEADOWS_EDGES_COMPACT") == "1"


func _initialize() -> void:
	call_deferred("_test")


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check_framing(name: String) -> void:
	meadow.cam.force_update_scroll()
	var trans: Transform2D = root.get_canvas_transform()
	var visible_rect := root.get_visible_rect()
	var feet: Vector2 = meadow.actor.global_position
	for offset in [Vector2(-78,-228), Vector2(78,-228), Vector2(-78,6), Vector2(78,6)]:
		assert(visible_rect.grow(-6).has_point(trans * (feet + offset)),
			name + " clips the default Luna sprite: " + str(trans * (feet + offset)))
	var art := Rect2(meadow.CAMERA_ART)
	for corner in [visible_rect.position, visible_rect.end]:
		assert(art.grow(1).has_point(trans.affine_inverse() * corner),
			name + " exposes unpainted area")


func _edge(start: Vector2, drive: Vector2, passed: Vector2, name: String) -> void:
	var luna = meadow.actor
	meadow.set_test_input(Vector2.ZERO)
	luna.position = start
	luna.motion.reset_on_surface(start,0.0)
	meadow.cam.reset_smoothing()
	await _ticks(4)
	assert(luna.motion.grounded)
	meadow.set_test_input(drive)
	for i in 200:
		await physics_frame
		assert(meadow.Ground.contains(luna.position) and luna.motion.grounded and luna.recoveries == 0)
	var end: Vector2 = luna.position
	assert((end-passed).dot(drive) > 25.0, name + " is still cut off by the old box")
	var beyond := end + drive * 25.0
	assert(not meadow.Ground.contains(beyond), name + " stops away from the visible rim")
	assert(not luna._clear_step(beyond,0.0) and not meadow._can_drop_at(luna,beyond,0.0))
	assert(not luna.motion._has_support(beyond,0.0,meadow._decks,false))
	meadow.set_test_input(Vector2.ZERO)
	await _ticks(20)
	_check_framing(name)
	if not capture.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture.path_join(name+".png")) == OK)
	meadow.set_test_input(-drive)
	await _ticks(18)
	assert((luna.position-end).dot(-drive) > 8.0 and luna.motion.grounded)


func _test() -> void:
	root.size = Vector2i(1024,640) if compact else Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _ticks(3)
	meadow._fox.set_stowed(true)
	assert(not is_instance_valid(meadow.spawn_entity(
		{"id":"QA_RIVER_DROP","category":"food","label":"Пончик","material":"FABRIC"},Vector2(1030,145),0.0)))
	await _edge(Vector2(657,370),Vector2.UP,Vector2(657,325),"01-верх")
	await _edge(Vector2(950,323),Vector2.RIGHT,Vector2(1140,323),"02-право")
	await _edge(Vector2(410,500),Vector2.DOWN,Vector2(410,563),"03-низ")
	await _edge(Vector2(240,506),Vector2.LEFT,Vector2(162,506),"04-лево")
	print("MEADOWS PAINTED EDGES OK: cross the old cuts N/E/S/W, respect the rim, retreat, outside has no landing support")
	quit(0)
