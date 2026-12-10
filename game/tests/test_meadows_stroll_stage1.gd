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
		if i != 0:
			assert(meadow.moon.source_key == "empty/walk/%s" % meadow.moon.direction)
	meadow.set_test_input(Vector2.RIGHT, true)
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
