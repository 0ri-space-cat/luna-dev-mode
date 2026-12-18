extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _trial(mass: float, speed: float, side: float) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var fox = meadow._fox
	var luna = meadow.actor
	assert(fox.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("mass",mass))
	assert(luna.set_parameter("speed",speed))
	luna.position = Vector2(646-136*side,410)
	luna.motion.reset_on_surface(luna.position,0.0)
	fox.position = Vector2(646-36*side,410)
	fox.motion.reset_on_surface(fox.position,0.0)
	var wall := {"bounds":Rect2(640,350,12,120),"height":180.0,"layer":1}
	meadow._walls.append(wall)
	meadow._build_wall(wall)
	meadow.set_test_input(Vector2.RIGHT*side,true)
	var min_gap := INF
	var edge := 646.0 - 6.0*side
	var held := Vector2.ZERO
	for i in 100:
		var previous: Vector2 = fox.position
		await physics_frame
		min_gap = minf(min_gap,(fox.position.x-luna.position.x)*side)
		assert((edge-fox.position.x)*side >= fox.foot_radius()-.02)
		assert(fox.position.distance_to(previous) <= 5.01, "A sprint must not increase the push limit")
		assert(fox.motion.grounded and luna.motion.grounded and fox.recoveries == 0 and luna.recoveries == 0)
		if i == 80:
			held = Vector2(luna.position.x,fox.position.x)
		elif i > 80:
			assert(held.distance_to(Vector2(luna.position.x,fox.position.x)) < .1, "Jitter under pressure")
	print("mass ",mass," speed ",speed," side ",side," minimum separation ",min_gap)
	assert(min_gap >= luna.foot_radius()+fox.foot_radius()-0.7, "Runner overlapped or crossed the pinned fox")
	assert((edge-fox.position.x)*side < fox.foot_radius()+.5)
	meadow.set_test_input(Vector2.ZERO)
	for i in 20:
		await physics_frame
		assert(held.distance_to(Vector2(luna.position.x,fox.position.x)) < .1, "Drift after release")
	meadow.set_test_input(Vector2.LEFT*side)
	for i in 12:
		await physics_frame
	assert((held.x-luna.position.x)*side > 5.0 and absf(fox.position.x-held.y) < .1)
	meadow.queue_free()
	await process_frame


func _test() -> void:
	for mass in [.5,4.0]:
		await _trial(mass,1.0,1.0)
		await _trial(mass,2.7,1.0)
		await _trial(mass,2.7,-1.0)
	quit()
