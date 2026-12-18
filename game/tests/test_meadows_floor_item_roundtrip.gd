extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var scene: Node
var proof := OS.get_environment("LUNA_FLOOR_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _place(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point,0.0)
	body._sync_projection()


func _drag(source: Vector2, target: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.position = source
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press,true)
	var travel := InputEventMouseMotion.new()
	travel.position = target
	travel.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(travel,true)
	var release := InputEventMouseButton.new()
	release.position = target
	release.button_index = MOUSE_BUTTON_LEFT
	root.push_input(release,true)


func _screen(point: Vector2) -> Vector2:
	return root.get_canvas_transform() * point


func _grab(body: Node) -> Vector2:
	return body.get_meta(&"loose_art").get_global_transform_with_canvas().origin


func _shot(name: String) -> void:
	if proof.is_empty():
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name + ".png")) == OK)


func _test() -> void:
	root.size = Vector2i(1280,800)
	scene = Entry.instantiate()
	root.add_child(scene)
	await _ticks(6)
	scene.cam.position_smoothing_enabled = false
	_place(scene._fox,Vector2(806,391))
	assert(scene._fox.set_parameter("behavior_mode","IDLE"))
	_place(scene.actor,Vector2(580,445))
	scene.hud.bag_open = true
	await _ticks(5)
	var donut: Node = scene.entities.get_entity("DONUT")
	var a := Vector2(635,438)
	var b := Vector2(575,395)
	_drag(scene.hud.slot_visual_rect(1).get_center(),_screen(a))
	await _ticks(35)
	assert(not donut.stowed and donut.motion.grounded and donut.position.distance_to(a) < .3,
		"The first legal throw must land under the cursor.")
	await _shot("01-first-drop")

	_place(scene.actor,Vector2(610,460))
	scene.cam.zoom *= 1.2
	await _ticks(4)
	assert(_screen(b).distance_to(b) > 5.0,"Exercise a genuinely shifted canvas.")
	_drag(_grab(donut),_screen(b))
	await _ticks(35)
	assert(donut.position.distance_to(b) < .3,
		"A ground item must move to the second valid spot after a camera transform.")
	await _shot("02-moved-on-floor")

	# Ordinary walking, not a scripted item teleport. Push from both sides.
	_place(scene.actor,b-Vector2(36,0))
	scene.set_test_input(Vector2.RIGHT)
	await _ticks(42)
	scene.set_test_input(Vector2.ZERO)
	await _ticks(8)
	var pushed: Vector2 = donut.position
	assert(pushed.x > b.x+8.0,"Walking should push the donut right: %s" % pushed)
	_place(scene.actor,pushed+Vector2(36,0))
	scene.set_test_input(Vector2.LEFT)
	await _ticks(42)
	scene.set_test_input(Vector2.ZERO)
	await _ticks(8)
	assert(donut.position.x < pushed.x-8.0, "A second push must move it back, not snap to the old anchor.")
	await _shot("03-after-pushes")
	_drag(_grab(donut),scene.hud.slot_visual_rect(1).get_center())
	assert(donut.stowed and scene.backpack.items.count("DONUT") == 1)
	await _shot("04-back-in-bag")
	var target: Vector2 = scene.actor.position+Vector2(25,-44)
	_drag(scene.hud.slot_visual_rect(1).get_center(),_screen(target))
	await _ticks(35)
	assert(scene.entities.get_entity("DONUT") == donut and not donut.stowed)
	assert(donut.position.distance_to(target) < .3 and scene.backpack.items.count("DONUT") == 0)
	print("MEADOWS FLOOR ITEM OK: exact drops across camera change, ground drag, pushes both ways and same instance back in bag")
	quit()
