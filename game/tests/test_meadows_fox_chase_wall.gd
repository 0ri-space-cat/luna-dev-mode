extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _trial(exit_direction: Vector2, speed: float) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var fox = meadow._fox
	var luna = meadow.actor
	meadow.set_test_input(Vector2.ZERO)
	fox.position = Vector2(525,410)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(690,410)
	luna.motion.reset_on_surface(luna.position,0.0)
	assert(fox.set_parameter("speed",speed))
	assert(fox.set_parameter("target_group","LUNA"))
	assert(fox.set_parameter("behavior_mode","CHASE"))
	var bounds := Rect2(610,360,12,100)
	var wall := {"bounds":bounds,"height":180.0,"layer":1}
	meadow._walls.append(wall)
	meadow._build_wall(wall)
	for i in 90:
		await physics_frame
	var stop: Vector2 = fox.position
	assert(stop.x > 540 and stop.x < bounds.position.x)
	for i in 45:
		await physics_frame
		assert(fox.position.distance_to(stop) < .1 and fox.direction.is_zero_approx())
	# Luna walks past either end while the direct diagonal is still blocked.
	var start: Vector2 = luna.position
	meadow.set_test_input(exit_direction)
	for i in 270:
		var previous: Vector2 = fox.position
		await physics_frame
		if (luna.position - start).dot(exit_direction) >= 110.0:
			meadow.set_test_input(Vector2.ZERO)
		var step: Vector2 = fox.position - previous
		assert(step.length() < 6.0 and step.x >= -.01 and step.dot(exit_direction) >= -.01)
		assert(fox.motion.grounded and fox.recoveries == 0 and meadow.Ground.contains(fox.position))
		assert(fox.position.distance_to(fox.position.clamp(bounds.position,bounds.end)) >= fox.foot_radius() - .1)
	var gap: float = fox.position.distance_to(luna.position)
	print("Wall exit ",exit_direction," speed ",speed," final gap ",gap)
	assert(absf(gap - fox.pursuit_clearance(luna)) < 1.0, "Fox stayed blocked after Luna cleared the wall")
	var settled: Vector2 = fox.position
	for i in 45:
		await physics_frame
		assert(fox.position.distance_to(settled) < .1)
	meadow.queue_free()
	await process_frame


func _test() -> void:
	await _trial(Vector2.UP,1.0)
	await _trial(Vector2.DOWN,2.7)
	quit()
