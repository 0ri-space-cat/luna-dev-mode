extends SceneTree

const Entry = preload("res://scenes/meadows/stroll_entry.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var body = meadow.actor
	assert(body != null and body.motion.grounded)
	assert(meadow.entities.get_entity(body.entity_id) == body)
	assert(meadow._location_id() == body.location_id)
	assert(meadow.route.resolve_address(meadow.LevelID, 0, "from_east").get("ok"))
	for heading in meadow.moon.DIRECTIONS:
		assert(meadow.moon.palette.has_pose("empty/idle/%s" % heading, 0))
	for bank in meadow.moon._catalog:
		var clip0: Dictionary = meadow.moon._catalog[bank]
		for slot in clip0["frames"].size():
			assert(meadow.moon.palette.has_pose(bank, slot), "palette must cover every archived cel")
	assert(meadow.moon._scale_calibration.size() == 8)
	for heading in meadow.moon.DIRECTIONS:
		assert(float(meadow.moon._scale_calibration[String(heading)]["idle"]) > 0.97)
		for state in ["walk", "run"]:
			var key := "empty/%s/%s" % [state, heading]
			var clip: Dictionary = meadow.moon._catalog[key]
			var values: Array = meadow.moon._scale_calibration[String(heading)][state]
			if clip["status"] == "source":
				assert(values.size() == clip["frames"].size())
			else:
				assert(values.is_empty())
			for v in values:
				assert(float(v) >= meadow.moon.SCALE_MIN and float(v) <= meadow.moon.SCALE_MAX)
	assert(is_equal_approx(float(body.get_parameter("speed")), float(meadow.parameters.get_spec("player","speed")["default"])))

	# Actual arrow input path, with no autonomous movement when the action is released.
	var start: Vector2 = body.position
	Input.action_press("ui_right")
	await _frames(55)
	Input.action_release("ui_right")
	assert(body.position.x > start.x + 25.0)
	assert(meadow.moon.direction == &"east")
	assert(meadow.moon.source_key.is_empty(), "quarantined east-walk asset must not display")
	await _frames(16)
	var stopped: Vector2 = body.position
	await _frames(16)
	assert(body.position.is_equal_approx(stopped))

	var vectors := [Vector2.RIGHT, Vector2(1,1), Vector2.DOWN, Vector2(-1,1), Vector2.LEFT, Vector2(-1,-1), Vector2.UP, Vector2(1,-1)]
	for i in vectors.size():
		var initial: Vector2 = body.position
		meadow.set_test_input(vectors[i])
		await _frames(42)
		assert((body.position - initial).dot(vectors[i]) > 12.0, "all eight directions must move the shared actor")
		assert(meadow.moon.direction == meadow.moon.DIRECTIONS[i])
		assert(meadow.moon.flip_empty_motion_x == (i in [3,4,5]))
		if i != 0:
			assert(meadow.moon.source_key == "empty/walk/%s" % meadow.moon.direction)
	# Measure steady motion, not the Shift animation or acceleration transient.
	meadow.set_test_input(Vector2.RIGHT)
	await _frames(24)
	var sample: Vector2 = body.position
	await _frames(20)
	var walk_rate: float = (body.position.x - sample.x) * 3.0
	meadow.set_test_input(Vector2.RIGHT, true)
	await _frames(24)
	assert(body.sprinting)
	sample = body.position
	await _frames(20)
	var run_rate: float = (body.position.x - sample.x) * 3.0
	print("Meadows sprint check: %.1f px/s walk, %.1f px/s run; %.2fx" % [walk_rate, run_rate, run_rate / walk_rate])
	assert(walk_rate > 20.0 and run_rate > 1.95 * walk_rate)
	assert(is_equal_approx(float(body.get_parameter("speed")), float(meadow.parameters.get_spec("player","speed")["default"])))
	await _frames(465)
	assert(body.position.x > 1080.0 and body.position.x < 1140.0)
	assert(body.motion.grounded and body.recoveries == 0)
	var bound: Vector2 = body.position
	await _frames(35)
	assert(body.position.is_equal_approx(bound), "solid boundary stops traversal")
	assert(meadow.moon.visual_state == "idle", "no foot cycling against a wall")
	assert(meadow.cam.get_screen_center_position().x <= 1280.0)
	meadow.set_test_input(Vector2.LEFT, true)
	await _frames(430)
	assert(body.position.x < 195.0 and body.position.x > 162.0)
	assert(body.recoveries == 0)
	var before: int = meadow._fall_frames[0].frame
	await _frames(9)
	assert(meadow._fall_frames[0].frame != before)
	print("MEADOWS STAGE 1 OK: routed entry, shared body/registry, real arrow input, all 8 directions, stop at both walls, safe ground, animated falls, no review atlas")
	meadow.queue_free()
	await process_frame
	quit(0)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
