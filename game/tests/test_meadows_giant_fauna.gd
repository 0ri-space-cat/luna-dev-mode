extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const GIANT := preload("res://scripts/meadows/meadow_parameters.gd").GIANT_SIZE
var world
var fox
var captures := OS.get_environment("MEADOWS_GIANT_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _edit_size(raw: float) -> void:
	# Aim at the visible feet, not the giant's off-screen head.
	var point: Vector2 = root.get_canvas_transform() * fox.global_position
	assert(world._open_ordinary_item(point) and world._target == fox.entity_id)
	world.editor.submitted.emit(fox.entity_id,{"size":raw})
	assert(not world.editor.visible,str(world.editor.validation_error))


func _capture(name: String) -> void:
	if not captures.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(captures.path_join(name+".png")) == OK)


func _test() -> void:
	root.size = Vector2i(1280,800)
	world = Entry.instantiate()
	root.add_child(world)
	await _ticks(4)
	fox = world._fox
	var luna = world.actor
	assert(fox.set_parameter("behavior_mode","IDLE"))
	fox.position = Vector2(550,390)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(764,395)
	luna.motion.reset_on_surface(luna.position,0.0)
	world.cam.position_smoothing_enabled = false
	await _ticks(5)
	var original_radius: float = fox.foot_radius()
	var original_scale: float = world._fox_cel.scale.x
	assert(fox.can_set_size(GIANT),"A giant must fit on the actual central bank.")
	_edit_size(1000000.0)
	await _ticks(100)
	assert(fox.get_parameter("size") == GIANT and fox.recoveries == 0 and fox.motion.grounded)
	assert(is_equal_approx(fox.foot_radius()/original_radius,GIANT),"The giant owns a real footprint.")
	assert(is_equal_approx(world._fox_cel.scale.x/original_scale,GIANT),"Its art and footprint agree.")
	var art: Sprite2D = world._fox_cel
	var painted := art.get_global_transform_with_canvas() * art.get_rect()
	var feet: Vector2 = root.get_canvas_transform() * fox.global_position
	assert(painted.position.y < -400.0 and root.get_visible_rect().has_point(feet))
	await _capture("01-гигант-лапы")

	var before: Vector2 = fox.position
	assert(fox.set_parameter("target_group","LUNA"))
	assert(fox.set_parameter("behavior_mode","CHASE"))
	for i in 55:
		var step: Vector2 = fox.position
		await physics_frame
		assert(fox.position.distance_to(step) < 6.0 and fox.motion.grounded and fox.recoveries == 0)
		assert(world.Ground.contains(fox.position))
	assert(fox.position.x > before.x + 4.0)
	assert(fox.position.distance_to(luna.position) >= fox.foot_radius()+luna.foot_radius())
	assert(fox.set_parameter("behavior_mode","IDLE"))
	await _capture("02-гигант-шаг")
	_edit_size(1.0)
	await _ticks(100)
	assert(fox.get_parameter("size") == 1.0 and is_equal_approx(fox.foot_radius(),original_radius))
	await _capture("03-лиса-снова-обычная")
	print("MEADOWS GIANT FAUNA OK: maximum size has a real footprint, is deliberately cropped, can walk and shrink again")
	quit(0)
