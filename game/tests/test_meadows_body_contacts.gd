extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var world
var fox
var luna
var proof := OS.get_environment("MEADOWS_CONTACT_PROOF")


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


func _shot(name: String) -> void:
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name+".png")) == OK)


func _test() -> void:
	root.size = Vector2i(1280,800)
	world = Entry.instantiate()
	root.add_child(world)
	await _ticks(4)
	fox = world._fox
	luna = world.actor
	world.cam.position_smoothing_enabled = false
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","PLAYER"))
	assert(luna.set_parameter("control_source","NONE"))
	# Ordinary fox and Luna both weigh one, so they share the pressure.
	var equal := await _push(Vector2(545,390),Vector2(569,390),17)
	assert(equal.x > 4 and equal.y > 4 and equal.y/equal.x > .55 and equal.y/equal.x < 1.6,str(equal))
	var giant_size: float = world.parameters.GIANT_SIZE
	var gap: float = fox.foot_radius() * giant_size + luna.foot_radius() + 6.0
	_place(fox,Vector2(550,390))
	_place(luna,Vector2(550,390) + Vector2(gap,14))
	await _ticks(2)
	assert(fox.set_parameter("size",giant_size))
	await _ticks(4)
	await _shot("01-до-толчка")
	# The larger fox walks slower at the same dial value; compare pressure over a similar stride.
	var giant := await _push(fox.position,luna.position,42)
	assert(giant.x > 10 and giant.y > equal.y*1.55 and giant.y/giant.x > .52 and luna.position.y > 404.0,
		str({"ordinary": equal, "giant": giant}))
	await _shot("02-после-толчка")
	assert(fox.set_parameter("control_source","NONE") and luna.set_parameter("control_source","PLAYER"))
	var pinned: Vector2 = fox.position
	world.set_test_input(Vector2.LEFT)
	await _ticks(30)
	world.set_test_input(Vector2.ZERO)
	assert(fox.position.distance_to(pinned) < 1.5,"Luna cannot bulldoze the giant back.")
	assert(fox.set_parameter("control_source","PLAYER") and luna.set_parameter("control_source","NONE"))
	assert(fox.set_parameter("size",1.0))
	# Ordinary bodies also push one another against the actual lower bank.
	var turtle = world.spawn_entity({"id":"QA_TURTLE","category":"turtle","label":"Черепашка","material":"FABRIC"},Vector2(407,658),0.0)
	assert(is_instance_valid(turtle))
	assert(turtle.set_parameter("ai_enabled",false))
	_place(fox,Vector2(407,635))
	_place(luna,Vector2(590,435))
	var from: Vector2 = turtle.position
	world.set_test_input(Vector2.DOWN)
	await _ticks(115)
	world.set_test_input(Vector2.ZERO)
	assert(turtle.position.y > from.y+3.0 and turtle.position.y < 680.0,str([from,turtle.position,fox.position,turtle.visible]))
	assert(world.Ground.contains(turtle.position) and turtle.motion.grounded and turtle.recoveries == 0)
	assert(fox.position.distance_to(turtle.position) >= fox.foot_radius()+turtle.foot_radius()-1.5)
	var damage := []
	var bolt = world.fire.electric
	bolt.home = world
	for size in [.5,1.0,giant_size]:
		_place(fox,Vector2(550,390))
		_place(luna,Vector2(756,405))
		assert(fox.set_parameter("size",size))
		fox.electric_charge = {}
		fox.record.parameters["health"] = 100
		bolt.pulse(fox,fox.position,null,20)
		damage.append(100-int(fox.get_parameter("health")))
	assert(damage[0] > damage[1] and damage[1] == 20 and damage[2] > 0 and damage[2] <= 7,str(damage))
	print("MEADOWS BODY CONTACT: ordinary %s, giant %s, real lightning HP tiny/normal/giant %s" % [equal,giant,damage])
	quit(0)


func _push(source: Vector2, dest: Vector2, count: int) -> Vector2:
	_place(fox,source)
	_place(luna,dest)
	world.set_test_input(Vector2.RIGHT)
	for i in count:
		var old: Vector2 = luna.position
		await physics_frame
		assert(luna.position.distance_to(old) <= 5.2,"Body contact is not a teleport.")
		assert(luna.motion.grounded and luna.recoveries == 0 and world.Ground.contains(luna.position))
	world.set_test_input(Vector2.ZERO)
	await _ticks(2)
	return Vector2(fox.position.x-source.x,luna.position.x-dest.x)
