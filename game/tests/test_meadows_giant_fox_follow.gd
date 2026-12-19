extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var fox
var luna
var proof := OS.get_environment("MEADOWS_GIANT_FOX_PROOF")

func _initialize() -> void:
	call_deferred("_test")

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func _place(body, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point,0.0)
	body._impulse_velocity = Vector2.ZERO
	body.direction = Vector2.ZERO

func _click_edit(values: Dictionary) -> void:
	var rect: Rect2 = meadow._hack_pick_rect(fox)
	assert(rect.has_area(), "Fox must be visible to open the real wand window")
	var motion := InputEventMouseMotion.new()
	motion.position = rect.get_center().clamp(Vector2(335,165),Vector2(940,680))
	meadow._input(motion)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = motion.position
	event.pressed = true
	meadow._input(event)
	assert(meadow._target == fox.entity_id and meadow.editor.visible, "Click must select the fox")
	assert(meadow.commit_target(fox.entity_id,values), "Commit through the wand editor failed")
	event.pressed = false
	meadow._input(event)

func _test() -> void:
	root.size = Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _ticks(4)
	fox = meadow._fox
	luna = meadow.actor
	meadow.cam.position_smoothing_enabled = false
	meadow.set_test_input(Vector2.ZERO)
	_place(fox,Vector2(520,410))
	_place(luna,Vector2(637,410))
	await _ticks(2)
	_click_edit({"behavior_mode":"CHASE","target_group":"LUNA"})
	await _ticks(100)
	assert(absf(fox.position.distance_to(luna.position)-fox.pursuit_clearance(luna))<1.0,
		"Ordinary chase must still settle at the normal gap")
	_place(fox,Vector2(550,390))
	_place(luna,Vector2(758,405))
	await _ticks(2)
	var largest: float = meadow.parameters.GIANT_SIZE
	# Keep the requested following gap shorter than the physical footprint.
	assert(fox.set_parameter("follow_distance", 1.0))
	_click_edit({"size":largest,"mass":4.0,"speed":2.7,"behavior_mode":"FOLLOW","target_group":"LUNA"})
	assert(fox.get_parameter("behavior_mode") == "FOLLOW" and is_equal_approx(fox.body_size,largest))
	var original: Vector2 = luna.position
	var fox_start: Vector2 = fox.position
	var required_gap: float = fox.pursuit_clearance(luna)
	assert(required_gap > float(fox.get_parameter("follow_distance"))*fox.brain.PIXELS_PER_UNIT)
	for i in 115:
		await physics_frame
		assert(luna.motion.grounded and luna.recoveries == 0)
	print("GIANT FOLLOW: drift ",luna.position.distance_to(original)," gap ",fox.position.distance_to(luna.position)," required ",required_gap)
	assert(luna.position.distance_to(original)<.2, "A stationary Luna was shoved by her follower")
	assert(fox.position.distance_to(fox_start)>5.0, "Follower did not approach at all")
	assert(absf(fox.position.distance_to(luna.position)-required_gap)<1.0, "Follower did not stop outside contact")
	# Walking away re-engages following; it does not switch back to attacking.
	meadow.set_test_input(Vector2.DOWN)
	await _ticks(15)
	meadow.set_test_input(Vector2.ZERO)
	var stopped: Vector2 = luna.position
	await _ticks(100)
	assert(fox.brain.last_resolved_mode=="FOLLOW")
	assert(luna.position.distance_to(stopped)<.2)
	assert(absf(fox.position.distance_to(luna.position)-required_gap)<1.0)
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof)==OK)
	print("PASS giant fox follows a moving Luna and stops with clearance after mouse edits")
	quit()
