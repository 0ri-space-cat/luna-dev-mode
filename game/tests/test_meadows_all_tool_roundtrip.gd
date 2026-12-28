extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var scene: Node
var proof := OS.get_environment("LUNA_TOOL_ROUNDTRIP_PROOF")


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


func _grab(id: String) -> Vector2:
	var icon: Sprite2D = scene._ground_wand if id == "wand" else scene._showcase_ground[id]["icon"]
	return icon.get_global_transform_with_canvas().origin


func _floor_point(id: String) -> Vector2:
	return scene.projection.ground_position if id == "wand" else scene._showcase_ground[id]["point"]


func _shot(name: String) -> void:
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name + ".png")) == OK)


func _check_high_ledge(id: String) -> void:
	var actor = scene.actor
	var origin: Vector2 = actor.position
	var point := origin + Vector2(69,9)
	var slot: Vector2 = scene.hud.tool_center()
	assert(scene.hud.activate_tool(id))
	_button(slot,true)
	_move(_at(point))
	await _ticks(35)
	_button(_at(point),false)
	await _ticks(46)
	assert(not scene.tool_is_carried(id))
	# Use an independent support high above the same walkable ground.
	var deck := {"bounds":Rect2(origin-Vector2(45,45),Vector2(90,90)),"height":140.0}
	actor.surfaces.append(deck)
	actor.motion.reset_on_surface(origin,140.0)
	await _ticks(4)
	assert(actor.motion.grounded and is_equal_approx(actor.motion.elevation,140.0))
	var grab := _grab(id)
	var close_in_plane: bool = actor.position.distance_to(point) < 112.0
	assert(close_in_plane and scene.hud.hit(grab).is_empty())
	_button(grab,true)
	_move(slot)
	_button(slot,false)
	assert(not scene.tool_is_carried(id), "%s: an item far below should be out of reach." % id)
	await _shot("%s-high-ledge" % id)
	actor.surfaces.erase(deck)
	actor.motion.reset_on_surface(origin,0.0)
	await _ticks(4)
	grab = _grab(id)
	_button(grab,true)
	_move(slot)
	_button(slot,false)
	assert(scene.tool_is_carried(id) and scene.hud.active_tool() == id)
	print("LEDGE PICKUP OK: ",id)


func _test() -> void:
	root.size = Vector2i(1280,800)
	scene = Entry.instantiate()
	root.add_child(scene)
	await _ticks(8)
	scene.cam.position_smoothing_enabled = false
	scene.actor.position = Vector2(591,444)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene._fox.position = Vector2(830,401)
	scene._fox.motion.reset_on_surface(scene._fox.position,0.0)
	assert(scene._fox.set_parameter("behavior_mode","IDLE"))
	await _ticks(3)
	await _check_high_ledge("catalog")
	await _check_high_ledge("wand")
	if OS.has_environment("MEADOWS_TOOL_LEDGE_ONLY"):
		quit()
		return
	var slot: Vector2 = scene.hud.tool_center()
	var first := Vector2(660,453)
	var second := Vector2(540,493)
	var ids: Array = scene.hud.available_tools.duplicate()
	assert(ids.size() == 19 and not "lantern" in ids and "remote" in ids and "wand" in ids)
	for id: String in ids:
		assert(scene.hud.activate_tool(id))
		assert(not scene.hud.bag_open)
		_button(slot,true)
		assert(not scene.hud.wheel_open, "%s: no wheel flash on press." % id)
		_button(slot,false)
		if id=="time-button":
			# The time button's approved quick tap is a time action, not the
			# wheel. A stationary long hold still opens the same selector.
			assert(not scene.hud.wheel_open and scene.tool_is_carried(id))
			_button(slot,true)
			await _ticks(35)
			_button(slot,false)
		assert(scene.hud.wheel_open and scene.tool_is_carried(id),id)
		scene._cancel_pointer_gesture()
		_button(slot,true)
		_move(_at(first))
		await _ticks(12)
		assert(not scene.hud.dragged_item.is_empty() and not scene.hud.wheel_open)
		await _ticks(23)
		assert(not scene.hud.dragged_item.is_empty() and not scene.hud.wheel_open)
		_button(_at(first),false)
		assert(not scene.tool_is_carried(id) and not scene.hud.wheel_open, "%s: real drop." % id)
		await _ticks(46)
		assert(_floor_point(id).distance_to(first) < .3)
		var original_node: Node = scene._ground_wand if id == "wand" else scene._showcase_ground[id]["node"]
		var grab := _grab(id)
		_button(grab,true)
		_move(_at(second))
		_button(_at(second),false)
		await _ticks(46)
		assert(_floor_point(id).distance_to(second) < .3)
		assert(original_node == (scene._ground_wand if id == "wand" else scene._showcase_ground[id]["node"]))
		var other := "prism" if id == "wand" else "wand"
		assert(scene.hud.activate_tool(other))
		if id == "wand":
			await _shot("01-prism-equipped-wand-on-ground")
		grab = _grab(id)
		_button(grab,true)
		_move(slot)
		_button(slot,false)
		assert(scene.tool_is_carried(id) and scene.hud.active_tool() == id, "%s: activate recovered tool." % id)
		assert(scene.tool_is_carried(other) and scene.hud.available_tools == ids,
			"The old active item stays in the unchanged bank.")
		assert(scene._showcase_ground.is_empty() and scene.projection.carried)
		if id == "wand":
			await _shot("02-wand-equipped-prism-back-in-bank")
			_button(slot,true)
			_button(slot,false)
			assert(scene.hud.wheel_open)
			var prism: Vector2 = scene.hud.screen(scene.hud.wheel_slot(scene.hud.wheel_center(),scene.hud.favorites.find("prism")))
			_button(prism,true)
			_button(prism,false)
			assert(scene.hud.active_tool() == "prism" and scene.projection.carried,
				"The previous tool is selectable directly from the wheel after the swap.")
		await _ticks(2)

	assert(scene.hud.activate_tool("prism"))
	_button(slot,true)
	_move(_at(first))
	await _ticks(35)
	_button(_at(first),false)
	await _ticks(46)
	scene.actor.position = first - Vector2(35,0)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	await _ticks(3)
	scene.set_test_input(Vector2.RIGHT)
	await _ticks(33)
	scene.set_test_input(Vector2.ZERO)
	await _ticks(6)
	assert(_floor_point("prism").x > first.x+7.0,"Ordinary walking also nudges loose artifacts.")
	print("ALL TOOLS OK: %d real hold/drop/relocate/pickup round trips, no bag, old active tool retained, floor nudge" % ids.size())
	quit()
