extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var scene


func _initialize() -> void:
	call_deferred("_test")


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _capture(name: String) -> void:
	var directory := OS.get_environment("MEADOWS_UNDERSIDE_PROOF")
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png")) == OK)


func _input_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = down
	root.push_input(event,true)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from,true)
	if scene._tool_press_age >= 0.0:
		await _frames(34)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	_mouse(to,false)


func _move_to(point: Vector2) -> void:
	for i in 550:
		var delta: Vector2 = point - scene.actor.position
		if delta.length() < 3.0:
			break
		scene.set_test_input(delta.limit_length())
		await physics_frame
	scene.set_test_input(Vector2.ZERO)
	await _frames(4)
	assert(scene.actor.position.distance_to(point) < 4.0,str([scene.actor.position,point]))


func _test() -> void:
	root.size = Vector2i(1280,800)
	var normal = Entry.instantiate()
	root.add_child(normal)
	await _frames(3)
	assert(normal._underside_probe == null and normal.wand_pair != null and is_instance_valid(normal._underside_view))
	normal.queue_free()
	await process_frame
	scene = Entry.instantiate()
	scene.qa_underside_enabled = true
	root.add_child(scene)
	await _frames(5)
	var probe = scene._underside_probe
	assert(is_instance_valid(probe) and not probe.open)
	# Simulate a second retained world instance in another *logical* screen;
	# its proximity still counts on the continuous plane. No duplicate is
	# made by the regular Meadows entry.
	var region = scene._entity_location(scene.actor.position)
	assert(scene.wand_pair.duplicate_in_water(Vector2(747,363),"ET_NEIGHBOR_QA"))
	_input_key(KEY_I)
	var drop_world := Vector2(296,426)
	await _drag(scene.hud.tool_center(),root.get_canvas_transform() * drop_world)
	assert(not scene.projection.carried and scene.projection.ground_location_id == region)
	_input_key(KEY_I)
	await _move_to(Vector2(651,364))
	assert(scene.projection.is_underside_at(scene.actor.position,region))
	assert(not probe.open and probe.visible_support_mesh().get_surface_count() == 0)
	scene.set_test_input(Vector2.RIGHT)
	await _frames(44)
	assert(scene.actor.position.x < probe.SEAM["bounds"].position.x)
	assert(not scene.actor._clear_step(Vector2(727,364),0.0))
	scene.set_test_input(Vector2.ZERO)

	var second = scene.wand_pair.duplicate
	# Outside both fields at Luna's feet, but the second field still covers
	# the far end of the ledge. Show the real floor without offering a false path.
	assert(second.pick_up_from(second.ground_position,1.0,"ET_NEIGHBOR_QA"))
	assert(second.drop_at(Vector2(1020,364),"ET_NEIGHBOR_QA"))
	await _frames(8)
	var view = scene._underside_view
	assert(view.phase > 0.0 and view.phase < 1.0 and not probe.open)
	var first_radius: float = view.island_radius
	await _capture("01-переход")
	assert(not scene._surfaces.has(probe._support))
	assert(probe.visible_support_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() ==
		scene.get_node("PaintedMeadowEdge").get_child(0).shape.segments.size())

	# Reposition the second fixture to the far side of the shared coordinates.
	assert(second.pick_up_from(second.ground_position,1.0,"ET_NEIGHBOR_QA"))
	assert(second.drop_at(Vector2(1130,649),"ET_NEIGHBOR_QA"))
	await _frames(4)
	assert(probe.open and probe._seam.collision_layer == 0)
	assert(scene._surfaces.has(probe._support))
	var mesh: ArrayMesh = probe.visible_support_mesh()
	assert(mesh.get_surface_count() == 1 and mesh.surface_get_primitive_type(0) == Mesh.PRIMITIVE_LINES)
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bank: PackedVector2Array = scene.get_node("PaintedMeadowEdge").get_child(0).shape.segments
	assert(vertices.size() == bank.size() + 2 * probe.LEDGE_OUTLINE.size())
	for i in bank.size():
		assert(vertices[i] == Vector3(bank[i].x,0.0,bank[i].y))
	for i in range(bank.size(),vertices.size()):
		assert(vertices[i].y == probe.PROBE_HEIGHT)
	assert(scene.actor._clear_step(Vector2(727,364),0.0))
	await _frames(24)
	assert(view.phase > .99 and scene._underside_figure_active)
	assert(view.island_radius > 0.0 and view.island_radius < first_radius)
	# The accepted projection keeps the actual world-camera transform rather
	# than moving to a second, misleading view of a duplicated character.
	assert(view._world.transform.is_equal_approx(root.get_canvas_transform()))
	assert(view._figures["luna"].transform.is_equal_approx(scene.moon._sprite.global_transform))
	assert(view._figures["fox"].visible)
	assert(view.first_circle.z>0.0 and view.contains_screen(Vector2(view.first_circle.x,view.first_circle.y)))
	assert(not view.contains_screen(Vector2(30,30)))

	_input_key(KEY_SPACE)
	assert(not scene.actor.motion.grounded)
	await _move_to(Vector2(704,364))
	await _frames(40)
	assert(scene.actor.motion.grounded and is_equal_approx(scene.actor.motion.elevation,probe.PROBE_HEIGHT))
	await _capture("02-изнанка")

	# If projection returns with a foot in the seam, the high support retracts
	# but the ordinary obstruction waits until the actor walks clear.
	assert(second.pick_up_from(second.ground_position,1.0,"ET_NEIGHBOR_QA"))
	assert(second.drop_at(Vector2(747,363),"ET_NEIGHBOR_QA"))
	await _frames(32)
	assert(not probe.open and not scene._surfaces.has(probe._support))
	assert(probe._seam.collision_layer == 0)
	assert(scene.actor.motion.grounded and is_zero_approx(scene.actor.motion.elevation) and scene.actor.recoveries == 0)
	await _move_to(Vector2(647,364))
	assert(probe._seam.collision_layer != 0)
	await _move_to(drop_world + Vector2(-32,0))
	_input_key(KEY_I)
	var wand: Sprite2D = scene._ground_wand
	_drag(wand.get_global_transform_with_canvas().origin,scene.hud.tool_center())
	assert(scene.projection.carried and not scene._ground_wand.visible)
	await _frames(24)
	assert(not probe.open and is_zero_approx(view.phase) and not view._composite.visible)
	print("MEADOWS UNDERSIDE: real drop/return, overlapping fields, collision seam, polygon wire mesh, safe retreat.")
	quit()
