extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)


func _move(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)


func _catalog_point(hud, point: Vector2) -> Vector2:
	return root.get_visible_rect().size * .5 + (point-hud.DESIGN*.5) * hud.vitals_scale(root.get_visible_rect().size)


func _click(point: Vector2) -> void:
	_mouse(point,true)
	_mouse(point,false)


func _drag(source: Vector2, dest: Vector2) -> void:
	_mouse(source,true)
	_move(dest)
	_mouse(dest,false)


func _trial(id: String, other: String) -> void:
	var scene = Entry.instantiate()
	root.add_child(scene)
	for i in 8:
		await physics_frame
	var hud = scene.hud
	var tool: Vector2 = hud.tool_center()
	assert(hud.activate_tool(id))
	_key(KEY_I)
	var drop_world: Vector2 = scene.actor.position + Vector2(63,63)
	var drop: Vector2 = root.get_canvas_transform() * drop_world
	# Stand a real physics wall between Luna and the drop point, clear of both feet.
	var wall_point: Vector2 = scene.actor.position.lerp(drop_world,.5)
	var wall := {"bounds":Rect2(wall_point - Vector2(4,36),Vector2(8,72)),"height":180.0,"layer":1}
	scene._walls.append(wall)
	var collider: StaticBody2D = scene._build_wall(wall)
	await physics_frame
	await physics_frame
	assert(not scene.actor._clear_step(drop_world,0.0))
	_mouse(tool,true)
	for i in 34: await physics_frame
	_move(drop)
	_mouse(drop,false)
	assert(scene.tool_is_carried(id) and hud.active_tool() == id, "Drop cannot cross the wall")
	collider.collision_layer = 0
	await physics_frame
	await physics_frame
	_mouse(tool,true)
	for i in 34: await physics_frame
	_move(drop)
	_mouse(drop,false)
	assert(not scene.tool_is_carried(id))
	for i in 75:
		await physics_frame
	assert(hud.activate_tool(other))
	_click(tool)
	_click(hud.screen(hud.wheel_center()))
	assert(hud.catalog_open)
	var tile: Rect2 = hud.catalog_tile(hud.available_tools.find(id))
	_click(_catalog_point(hud,tile.get_center()))
	assert(hud.catalog_open and hud.active_tool() == other)
	_key(KEY_ESCAPE)
	_click(tool)
	var hub: Vector2 = hud.wheel_center()
	var slot: int = hud.favorites.find(id)
	assert(slot >= 0 and hud.wheel_open)
	_click(hud.screen(hub)+(hud.wheel_slot(hub,slot)-hub)*hud.vitals_scale(root.get_visible_rect().size))
	assert(not hud.wheel_open and hud.active_tool() == other and not scene.tool_is_carried(id))
	var potion: Vector2 = hud.slot_visual_rect(0).get_center()
	_click(potion)
	assert(hud.slot_selected == 0)
	var icon: Sprite2D = scene._ground_wand if id == "wand" else scene._showcase_ground[id]["icon"]
	var grab := icon.get_global_transform_with_canvas().origin
	collider.collision_layer = 1
	await physics_frame
	await physics_frame
	assert(not scene.actor._clear_step(drop_world,0.0))
	_mouse(grab,true)
	assert(scene._drag_id.is_empty(), "An unreachable tool must not enter the drag state")
	_move(tool)
	_mouse(tool,false)
	assert(not scene.tool_is_carried(id) and hud.active_tool() == other and hud.slot_selected == 0 and hud.items[0] == "HEALTH_POTION")
	scene._walls.erase(wall)
	scene._surfaces.pop_back()
	collider.queue_free()
	await physics_frame
	await physics_frame
	_mouse(grab,true)
	_move(tool)
	_key(KEY_ESCAPE)
	_mouse(tool,false)
	assert(not scene.tool_is_carried(id) and hud.active_tool() == other and hud.slot_selected == 0)
	_drag(grab,tool)
	assert(scene.tool_is_carried(id))
	print("Picked up ",id," active=",hud.active_tool()," slot=",hud.slot_selected)
	var point: Vector2 = root.get_canvas_transform() * (scene.actor.position + Vector2(-85,0))
	_click(point)
	if id == "wand":
		assert(scene.fire.clock < 0.0)
		var modifier:=InputEventKey.new()
		modifier.keycode=KEY_SHIFT
		modifier.physical_keycode=KEY_SHIFT
		modifier.pressed=true
		root.push_input(modifier,true)
		_key(KEY_Q)
		modifier.pressed=false
		root.push_input(modifier,true)
	else:_key(KEY_E)
	print("Potion=",hud.items[0]," cast=",scene.fire.clock," camera=",scene.utility_artifacts.camera_locked)
	assert(hud.active_tool() == id and hud.slot_selected == -1 and hud.items[0] == "HEALTH_POTION")
	assert(scene.fire.clock >= 0.0 if id == "wand" else scene.utility_artifacts.camera_locked)
	scene.fire.cancel_windup()
	_key(KEY_I)
	assert(not hud.bag_open and hud.activate_tool(other))
	_click(tool)
	_click(hud.screen(hud.wheel_center()))
	assert(hud.catalog_open)
	_click(_catalog_point(hud,tile.get_center()))
	assert(not hud.catalog_open and hud.active_tool() == id)
	var start: Vector2 = scene.actor.position
	scene.set_test_input(Vector2.RIGHT)
	for i in 12:
		await physics_frame
	assert(scene.actor.position.x > start.x+2.0)
	scene.queue_free()
	await process_frame


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("POCKET_COMPACT") else Vector2i(1280,800)
	await _trial("wand","camera")
	await _trial("camera","wand")
	quit()
