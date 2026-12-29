extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var scene: Node
var proof := OS.get_environment("LUNA_WAND_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)


func _move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)


func _at(point: Vector2) -> Vector2:
	return root.get_canvas_transform() * point


func _shot(name: String) -> void:
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name + ".png")) == OK)


func _test() -> void:
	root.size = Vector2i(1280,800)
	scene = Entry.instantiate()
	root.add_child(scene)
	await _ticks(8)
	scene.cam.position_smoothing_enabled = false
	scene.actor.position = Vector2(590,444)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene._fox.position = Vector2(820,390)
	scene._fox.motion.reset_on_surface(scene._fox.position,0.0)
	assert(scene._fox.set_parameter("behavior_mode","IDLE"))
	await _ticks(6)
	var slot: Vector2 = scene.hud.tool_center()
	assert(not scene.hud.bag_open)
	_button(slot,true)
	assert(not scene.hud.wheel_open,"Press must not flash the wheel before the gesture is known.")
	_button(slot,false)
	assert(scene.hud.wheel_open and scene.projection.carried)
	await _shot("01-short-click-wheel")
	scene._cancel_pointer_gesture()

	var first := Vector2(655,450)
	_button(slot,true)
	_move(_at(first))
	await _ticks(12)
	assert(not scene.hud.dragged_item.is_empty() and not scene.hud.wheel_open)
	_button(_at(first),false)
	assert(not scene.projection.carried and not scene.hud.wheel_open)
	await _ticks(32)
	assert(scene._wand_drop_motion.grounded and scene.projection.ground_position.distance_to(first)<.3)
	_button(scene._ground_wand.get_global_transform_with_canvas().origin,true)
	_move(slot)
	_button(slot,false)
	assert(scene.projection.carried)
	_button(slot,true)
	await _ticks(35)
	_move(_at(first))
	assert(not scene.hud.wheel_open and not scene.hud.dragged_item.is_empty())
	await _shot("02-held-wand")
	_button(_at(first),false)
	assert(not scene.projection.carried and not scene.hud.wheel_open)
	await _ticks(32)
	assert(scene._wand_drop_motion.grounded and scene.projection.ground_position.distance_to(first)<.3)

	var second := Vector2(588,396)
	var grab: Vector2 = scene._ground_wand.get_global_transform_with_canvas().origin
	_button(grab,true)
	_move(_at(second))
	_button(_at(second),false)
	await _ticks(32)
	assert(scene.projection.ground_position.distance_to(second)<.3 and scene._wand_drop_motion.grounded)
	await _shot("03-relocated-wand")
	scene.actor.position = second-Vector2(35,0)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	await _ticks(3)
	scene.set_test_input(Vector2.RIGHT)
	await _ticks(32)
	scene.set_test_input(Vector2.ZERO)
	await _ticks(7)
	assert(scene.projection.ground_position.x > second.x+7.0,"Walking must move the wand and its field together.")
	grab = scene._ground_wand.get_global_transform_with_canvas().origin
	_button(grab,true)
	_move(slot)
	_button(slot,false)
	assert(scene.projection.carried and not scene._ground_wand.visible and not scene.hud.bag_open)
	await _shot("04-wand-back-in-slot")

	_button(slot,true)
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(slot,false)
	assert(not scene.hud.wheel_open and scene._drag_id.is_empty() and scene.projection.carried)
	print("MEADOWS WAND HOLD OK: tap wheel, .5 s drag, exact floor relocation, walking nudge, pickup and focus cancel")
	quit()
