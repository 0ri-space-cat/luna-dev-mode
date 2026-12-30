extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _mouse(scene: Node, world_point: Vector2) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = scene.get_viewport().get_canvas_transform() * world_point
	assert(scene.hud.hit(mouse.position).is_empty())
	scene._input(mouse)


func _test() -> void:
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var origin := Vector2(560,450)
	scene.actor.position = origin
	scene.actor.motion.reset_on_surface(origin,0.0)
	var fox = scene.entities.get_entity("MEADOWS_FOX")
	var target := Vector2(760,450)
	fox.position = target
	fox.motion.reset_on_surface(target,0.0)
	fox.set_parameter("ai_enabled",false)
	# Cursor east, but the west input chooses the actual walk bank.
	scene.set_test_input(Vector2.LEFT)
	for i in 12:
		await physics_frame
		_mouse(scene,target-Vector2(0,39))
	assert(scene.actor.position.x < origin.x-6.0 and scene.moon.direction == &"west")
	assert(scene.moon.source_key == "empty/walk/west")
	var before: float = scene.moon.gait_ms
	await physics_frame
	assert(scene.moon.gait_ms > before,"The west walk must advance through its normal cel order.")
	var cast_point: Vector2 = scene.get_viewport().get_canvas_transform() * (target-Vector2(0,39))
	assert(scene.request_cast_at(cast_point))
	# Aim pointer may change during windup, but release holds its original aim.
	var saw_charge := false
	var saw_flight := false
	for i in 48:
		await physics_frame
		if i<10:
			_mouse(scene, Vector2(480,450))
		if scene.moon.cast_pose_frame >= 0:
			assert(scene.moon.direction == &"east")
		if scene.fire.fx.drawable and scene.fire.fx.flight <= 0.0 and scene.fire.fx.charge > .1:
			var bank: Dictionary = scene.moon._catalog[scene.moon.cast_bank(&"east")]
			# The authored aim controller can choose middle/lower even when
			# the logical phase is CAST_LEVEL. Check the actually displayed cel.
			var frame: Dictionary = bank["frames"][scene.moon.cast_pose_frame]
			var tip: Array = frame["tip"]
			var foot: Array = frame["foot"]
			var wand_star: Vector2 = scene.actor.position + Vector2(tip[0]-foot[0],tip[1]-foot[1]) * scene.moon._sprite.scale
			assert(scene.fire.fx.start.distance_to(wand_star)<5.0)
			saw_charge = true
		if scene.fire.fx.drawable and is_instance_valid(scene.fire.shot):
			assert(scene.fire.fx._root.is_equal_approx(scene.fire._visual_muzzle))
			saw_flight = true
	assert(saw_charge and saw_flight and scene.fire.last_receiver == &"MEADOWS_FOX")
	assert(scene.actor.position.x < origin.x-24.0,"Casting did not steal WASD movement.")
	scene.set_test_input(Vector2.ZERO)
	_mouse(scene,target-Vector2(0,39))
	await physics_frame
	assert(scene.moon.direction == &"west","After the cast, idle follows the last movement, not the mouse.")

	scene.queue_free()
	await process_frame
	print("MEADOWS CURSOR CAST OK: movement-first forward gait, fixed wand attachment, locked cast, and restored travel-facing idle.")
	quit()
