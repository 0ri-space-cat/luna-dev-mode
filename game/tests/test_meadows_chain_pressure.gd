extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _trial(mass: float, speed: float, side: float, swap := false) -> void:
	var meadow = Entry.instantiate()
	meadow.qa_turtle_enabled = true
	root.add_child(meadow)
	await physics_frame
	var fox = meadow._fox
	var luna = meadow.actor
	var turtle = meadow._turtle
	assert(fox.set_parameter("ai_enabled",false))
	assert(turtle.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("mass",mass))
	assert(luna.set_parameter("speed",speed))
	luna.position = Vector2(646-155*side,410)
	var middle = turtle if swap else fox
	var front = fox if swap else turtle
	middle.position = Vector2(646-66*side,410)
	front.position = Vector2(646-36*side,410)
	for body in [luna,fox,turtle]:
		body.motion.reset_on_surface(body.position,0.0)
	var wall := {"bounds":Rect2(640,350,12,120),"height":180.0,"layer":1}
	meadow._walls.append(wall)
	meadow._build_wall(wall)
	meadow.set_test_input(Vector2.RIGHT*side,true)
	var required := Vector2(luna.foot_radius()+middle.foot_radius(),middle.foot_radius()+front.foot_radius())
	var min_gap := Vector2(INF,INF)
	var edge := 646.0 - 6.0*side
	var held := Vector3.ZERO
	var jitter := 0.0
	for i in 150:
		var old_middle: Vector2 = middle.position
		var old_front: Vector2 = front.position
		await physics_frame
		assert((edge-front.position.x)*side >= front.foot_radius()-.02)
		assert(middle.position.distance_to(old_middle) <= 5.01 and front.position.distance_to(old_front) <= 5.01)
		for body in [luna,fox,turtle]:
			assert(body.motion.grounded and body.recoveries == 0)
		var gap := Vector2(middle.position.x-luna.position.x,front.position.x-middle.position.x)*side
		min_gap = min_gap.min(gap)
		var positions := Vector3(luna.position.x,middle.position.x,front.position.x)
		if i == 120:
			held = positions
		elif i > 120:
			jitter = maxf(jitter,held.distance_to(positions))
	meadow.set_test_input(Vector2.ZERO)
	for i in 20:
		await physics_frame
		var delta := held.distance_to(Vector3(luna.position.x,middle.position.x,front.position.x))
		jitter = maxf(jitter,delta)
	print("mass ",mass," speed ",speed," side ",side," gaps ",min_gap," swap ",swap," drift ",jitter)
	assert(min_gap.x >= required.x-.7 and min_gap.y >= required.y-.7, "Pressure compressed the chain")
	assert((edge-front.position.x)*side < front.foot_radius()+.5)
	assert(jitter < .1, "Jitter under pressure or rebound on release")
	meadow.set_test_input(Vector2.LEFT*side)
	for i in 12:
		await physics_frame
	assert((held.x-luna.position.x)*side > 5.0)
	assert(absf(middle.position.x-held.y) < .1 and absf(front.position.x-held.z) < .1)
	meadow.queue_free()
	await process_frame


func _test() -> void:
	for mass in [.5,4.0]:
		await _trial(mass,1.0,1.0)
		await _trial(mass,2.7,1.0)
		await _trial(mass,2.7,-1.0)
		await _trial(mass,1.0,1.0,true)
		await _trial(mass,2.7,-1.0,true)
	quit()
