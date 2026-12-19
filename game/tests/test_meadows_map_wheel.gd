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


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("POCKET_COMPACT") else Vector2i(1280,800)
	var scene = Entry.instantiate()
	root.add_child(scene)
	for i in 8:
		await physics_frame
	var hud = scene.hud
	# The map can consume the release of a Tab hold started in empty space.
	var point := root.get_visible_rect().size * Vector2(.61,.72)
	scene._aim_pointer = point
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab,true)
	assert(scene._tab_clock >= 0.0)
	_key(KEY_M)
	assert(hud.map_large)
	tab.pressed = false
	root.push_input(tab,true)
	_key(KEY_ESCAPE)
	scene.hold_step(scene.WAND_HOLD + .1)
	assert(not hud.surveying and scene._tab_clock < 0.0, "Tab leaked through the map")
	var tool: Vector2 = hud.tool_center()
	# Clicking the minimap must interrupt the same hold as the M shortcut.
	hud.map_visible = true
	scene._aim_pointer = point
	tab.pressed = true
	root.push_input(tab,true)
	assert(scene._tab_clock >= 0.0)
	var minimap: Vector2 = hud.map_rect().get_center()
	_mouse(minimap,true)
	_mouse(minimap,false)
	assert(hud.map_large)
	scene.hold_step(scene.WAND_HOLD + .1)
	assert(not hud.surveying and scene._tab_clock < 0.0, "Tab hold survived a minimap click")
	tab.pressed = false
	root.push_input(tab,true)
	_key(KEY_ESCAPE)
	assert(not hud.map_large)
	# The ring is also reachable by pointer while Tab is physically down.
	scene._aim_pointer = point
	tab.pressed = true
	root.push_input(tab,true)
	assert(scene._tab_clock >= 0.0)
	_mouse(tool,true)
	_mouse(tool,false)
	assert(hud.wheel_open)
	scene.hold_step(scene.WAND_HOLD + .1)
	assert(hud.wheel_open and not hud.surveying and scene._tab_clock < 0.0, "Tab hold leaked into the tool ring")
	tab.pressed = false
	root.push_input(tab,true)
	# Pressing Tab with an already open ring must not arm a future survey.
	scene._aim_pointer = point
	tab.pressed = true
	root.push_input(tab,true)
	assert(hud.wheel_open and not hud.surveying and scene._tab_clock < 0.0 and scene._target.is_empty())
	tab.pressed = false
	root.push_input(tab,true)
	_key(KEY_ESCAPE)
	assert(not hud.wheel_open)
	# Ordinary world input resumes and a fresh deliberate hold still works.
	scene._aim_pointer = point
	tab.pressed = true
	root.push_input(tab,true)
	assert(scene._tab_clock >= 0.0)
	scene.hold_step(scene.WAND_HOLD + .1)
	assert(hud.surveying)
	tab.pressed = false
	root.push_input(tab,true)
	_key(KEY_ESCAPE)
	assert(not hud.surveying)
	var hub: Vector2 = hud.wheel_center()
	var slot: int = hud.favorites.find("prism")
	assert(slot >= 0)
	var prism: Vector2 = hud.screen(hub)+(hud.wheel_slot(hub,slot)-hub)*hud.vitals_scale(root.get_visible_rect().size)
	var outside := root.get_visible_rect().size * Vector2(.27,.56)
	assert(hud.wheel_slot_at(outside) < 0 and not hud.wheel_center_hit(outside) and hud.hit(outside).is_empty())
	for primed in [false,true]:
		for release_on_map in [true,false]:
			_mouse(tool,true)
			if primed:
				_mouse(tool,false)
				_mouse(prism,true)
			_move(prism)
			assert(hud.wheel_open == primed)
			_key(KEY_M)
			assert(hud.map_large and not hud.wheel_open and not hud.tool_down)
			if release_on_map:
				_mouse(prism,false)
			_key(KEY_ESCAPE if release_on_map else KEY_M)
			if not release_on_map:
				_mouse(prism,false)
			assert(not hud.map_large and not hud.catalog_open and hud.active_tool() == "wand")
			_mouse(outside,true)
			_mouse(outside,false)
			assert(scene.fire.clock >= 0.0)
			scene.fire.cancel_windup()
	print("Map interruption OK")
	_mouse(tool,true)
	_move(outside)
	_mouse(outside,false)
	assert(not hud.wheel_open and not hud.tool_down and hud.active_tool() == "wand" and scene.fire.clock < 0.0)
	_mouse(outside,true)
	_mouse(outside,false)
	assert(scene.fire.clock >= 0.0)
	scene.fire.cancel_windup()
	_mouse(tool,true)
	_mouse(tool+Vector2(-12,0),false)
	assert(hud.wheel_open)
	_mouse(outside,true)
	_mouse(outside,false)
	assert(not hud.wheel_open and scene.fire.clock < 0.0)
	_mouse(tool,true)
	_mouse(tool,false)
	_mouse(prism,true)
	_mouse(prism,false)
	assert(not hud.wheel_open and hud.active_tool() == "prism")
	assert(hud.activate_tool("wand"))
	var tile: Rect2 = hud.catalog_tile(hud.available_tools.find("prism"))
	var card := _catalog_point(hud,tile.get_center())
	var star := _catalog_point(hud,hud.catalog_star(tile).get_center())
	var other := _catalog_point(hud,hud.catalog_tile(hud.available_tools.find("camera")).get_center())
	var favorites: Array = hud.favorites.duplicate()
	_mouse(tool,true)
	_mouse(tool,false)
	_mouse(hud.screen(hud.wheel_center()),true)
	_mouse(hud.screen(hud.wheel_center()),false)
	assert(hud.catalog_open)
	var close := _catalog_point(hud,hud.CATALOG_BOUNDS.position+Vector2(525,26))
	for pair in [[card,star],[star,card],[card,other],[outside,card],[card,outside],[card,close]]:
		_mouse(pair[0],true)
		_move(pair[1])
		_mouse(pair[1],false)
		assert(hud.catalog_open and hud.active_tool() == "wand" and hud.favorites == favorites)
	_mouse(star,true)
	scene.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_mouse(star,false)
	assert(hud.catalog_open and hud.favorites == favorites)
	_mouse(star,true)
	_mouse(star,false)
	assert(hud.catalog_open and not hud.favorites.has("prism"))
	_mouse(star,true)
	_mouse(star,false)
	assert(hud.favorites.has("prism"))
	_mouse(card,true)
	_mouse(card+Vector2(3,2),false)
	assert(not hud.catalog_open and hud.active_tool() == "prism")
	_mouse(tool,true)
	_mouse(tool,false)
	_mouse(hud.screen(hud.wheel_center()),true)
	_mouse(hud.screen(hud.wheel_center()),false)
	assert(hud.catalog_open)
	_mouse(outside,true)
	_mouse(outside,false)
	assert(not hud.catalog_open and hud.active_tool() == "prism" and scene.fire.clock < 0.0)
	_mouse(tool,true)
	_mouse(tool,false)
	_mouse(hud.screen(hud.wheel_center()),true)
	_mouse(hud.screen(hud.wheel_center()),false)
	assert(hud.catalog_open)
	_mouse(close,true)
	_mouse(close,false)
	assert(not hud.catalog_open)
	_key(KEY_M)
	assert(hud.map_large)
	Input.action_press("ui_right")
	var under_map: Vector2 = scene.actor.position
	var world_flow: float = scene._water_seconds
	for i in 45:
		await physics_frame
	var hidden_travel: float = scene.actor.position.distance_to(under_map)
	print("MEADOWS FULL MAP: hidden travel ",hidden_travel)
	assert(hidden_travel < 0.5,"Keyboard movement must not pass through the full-screen map.")
	assert(scene._water_seconds > world_flow,"The map blocks walking, not the living world.")
	var proof := OS.get_environment("MEADOWS_MAP_INPUT_PROOF")
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof)==OK)
	_key(KEY_ESCAPE)
	assert(not hud.map_large)
	for i in 18:
		await physics_frame
	Input.action_release("ui_right")
	assert(scene.actor.position.x > under_map.x+4.0,"Closing the map restores normal input.")
	scene.set_test_input(Vector2.RIGHT)
	var start: Vector2 = scene.actor.position
	for i in 12:
		await physics_frame
	assert(scene.actor.position.x > start.x+2.0)
	print("MEADOWS MAP WHEEL OK")
	scene.queue_free()
	await process_frame
	quit()
