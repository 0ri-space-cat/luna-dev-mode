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
		var idle_heading: String = meadow.moon._idle_fallback.get(String(heading), String(heading))
		assert(meadow.moon.palette.has_pose("empty/idle/%s" % idle_heading, 0))
		assert(meadow.moon._idle.get(idle_heading) != null)
	for bank in meadow.moon._catalog:
		var clip0: Dictionary = meadow.moon._catalog[bank]
		for slot in clip0["frames"].size():
			var palette_key: String = clip0.get("palette_key",bank)
			var palette_slot: int = slot if clip0.get("palette_per_cel",false) or not clip0.has("palette_key") else 0
			assert(meadow.moon.palette.has_pose(palette_key, palette_slot), "palette lookup must match the runtime clip")
		if clip0.get("status", "") == "review_hand_pose":
			assert(String(clip0.get("atlas","")).begins_with("review/"))
	for heading in ["east", "west"]:
		var atlas := "res://assets/meadows_slice/characters/luna/"
		var relative := "empty/run/%s.webp" % heading
		# Approved HD cels repacked without the old lossy archive's RGB noise.
		assert(FileAccess.get_sha256(atlas + relative) == "fede1ebc9a5f3432f1f76d2197339d9adba00b59c7866f3aca898339a8bb1981",
			"approved profile run must load the reviewed lossless atlas")
	assert(meadow.moon._verified_status == ["hand_verified", "playtest_f6"])
	assert(meadow.moon._scale_calibration.size() == 8)
	assert(is_equal_approx(float(body.get_parameter("speed")), float(meadow.parameters.get_spec("player","speed")["default"])))

	# Actual arrow input path, with no autonomous movement when the action is released.
	var start: Vector2 = body.position
	Input.action_press("ui_right")
	await _frames(55)
	Input.action_release("ui_right")
	assert(body.position.x > start.x + 25.0)
	assert(meadow.moon.direction == &"east")
	var east_walk: Dictionary = meadow.moon._catalog["empty/walk/east"]
	assert(meadow.moon.source_key == ("empty/walk/east" if meadow.moon._verified_status.has(east_walk["status"]) else ""))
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
		var key := "empty/walk/%s" % meadow.moon.direction
		var verified: bool = meadow.moon._verified_status.has(meadow.moon._catalog[key]["status"])
		assert(meadow.moon.source_key == (key if verified else ""))
		assert(not meadow.moon.flip_empty_motion_x) # Whole walking cels are facing-specific.

	# Measure steady motion, not the Shift animation or acceleration transient.
	meadow.set_test_input(Vector2.RIGHT)
	await _frames(24)
	var sample: Vector2 = body.position
	await _frames(20)
	var walk_rate: float = (body.position.x - sample.x) * 3.0
	meadow.set_test_input(Vector2.RIGHT, true)
	await _frames(24)
	assert(body.sprinting)
	var run_bank: Dictionary = meadow.moon._catalog["empty/run/east"]
	assert(meadow.moon.source_key == ("empty/run/east" if run_bank["status"] == "hand_verified" else ""))
	sample = body.position
	await _frames(20)
	var run_rate: float = (body.position.x - sample.x) * 3.0
	print("Meadows sprint check: %.1f px/s walk, %.1f px/s run; %.2fx" % [walk_rate, run_rate, run_rate / walk_rate])
	assert(walk_rate > 20.0 and run_rate > 1.95 * walk_rate)
	assert(is_equal_approx(float(body.get_parameter("speed")), float(meadow.parameters.get_spec("player","speed")["default"])))
	await _frames(465)
	assert(body.position.x > 1100.0 and body.position.x < 1268.0 and meadow.Ground.contains(body.position))
	assert(body.motion.grounded and body.recoveries == 0)
	var bound: Vector2 = body.position
	await _frames(35)
	# Curved banks may guide Luna along an edge instead of stopping instantly.
	assert(body.position.distance_to(bound) < 38.0 and meadow.Ground.contains(body.position))
	assert(not body.motion.elevation < 0.0 and body.motion.grounded)
	assert(meadow.cam.get_screen_center_position().x <= 1280.0)
	meadow.set_test_input(Vector2.LEFT, true)
	await _frames(540)
	assert(body.position.x < 230.0 and meadow.Ground.contains(body.position))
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
