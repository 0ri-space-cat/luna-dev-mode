extends SceneTree
## Desktop rendering smoke test. Run on a real display, without --headless.
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var hud


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int = 2) -> void:
	for i in n:
		await process_frame


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _tap(code: Key) -> void:
	_key(code, true)
	await _frames()
	_key(code, false)
	await _frames()


func _button(id: MouseButton, point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = id
	event.pressed = down
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	Input.parse_input_event(event)


func _click(point: Vector2, id: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	root.warp_mouse(point)
	await _frames()
	_button(id, point, true)
	await _frames()
	_button(id, point, false)
	await _frames()


func _move(point: Vector2) -> void:
	root.warp_mouse(point)
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(event)
	await _frames()


func _world(offset: Vector2) -> Vector2:
	return root.get_canvas_transform() * (meadow.actor.position + offset)


func _slot(i: int) -> Vector2:
	return hud.screen(hud.slot_rect(i).get_center())


func _run() -> void:
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _frames(8)
	hud = meadow.hud
	var bag: Vector2 = hud.screen(hud.bag_rect().get_center())
	assert(root.get_visible_rect().encloses(hud.clock_rect()), "MINIMAP_CLOCK_FIT")
	var before: Vector2 = meadow.actor.position
	_key(KEY_D, true)
	await _frames(15)
	_key(KEY_D, false)
	await _frames(14)
	assert(meadow.actor.position.x > before.x + 5.0 and meadow.moon.direction == &"east", "MOVE_WITH_KEYBOARD")

	await _click(hud.spell_center(0))
	assert(meadow.fire.releases == 0 and meadow.fire.clock < 0.0, "HUD_CLICK_DOES_NOT_CAST")
	await _click(_world(Vector2(160, 0)), MOUSE_BUTTON_WHEEL_DOWN)
	assert(meadow.magic.selected == 1, "WHEEL_CHANGES_SPELL")

	await _tap(KEY_ENTER)
	assert(meadow.tool_window.visible, "ENTER_OPENS_TOOL")
	var original_size := root.size
	root.size = Vector2i(842, 616)
	await _frames(8)
	assert(root.get_visible_rect().encloses(meadow.tool_window.get_global_rect()), "TOOL_STAYS_VISIBLE_WHEN_RESIZED")
	root.size = original_size
	await _frames(8)
	var wind := meadow.tool_window._slots.get_child(3) as Button
	await _click(wind.get_global_rect().get_center())
	assert(meadow.tool_window.visible and meadow.magic.selected == 3, "GUI_BUTTON_ACTUALLY_SELECTS_WIND")
	await _tap(KEY_ESCAPE)
	assert(not meadow.tool_window.visible, "ESC_CLOSES_TOOL")
	await _click(hud.spell_center(0))

	var aim := _world(Vector2(160, 0))
	root.warp_mouse(aim)
	await _frames(4)
	assert(root.get_mouse_position().distance_to(aim) < 4.0, "REAL_AIM_POINTER")
	await _tap(KEY_E)
	for i in 28:
		if meadow.fire.releases == 1:
			break
		await _frames(1)
	assert(meadow.fire.releases == 1 and meadow.mana < 100.0, "KEY_E_LAUNCHES")
	await _frames(80)
	await _click(aim)
	for i in 28:
		if meadow.fire.releases == 2:
			break
		await _frames(1)
	assert(meadow.fire.releases == 2, "LEFT_CLICK_LAUNCHES")
	await _frames(40)

	await _click(bag)
	assert(hud.bag_open, "CLICK_OPENS_BAG")
	meadow.actor.take_nonlethal_damage(50)
	await _click(_slot(0))
	assert(meadow.actor.get_parameter("health") == 50 and hud.slot_selected == 0, "POTION_SELECTS_WITHOUT_USING")
	await _tap(KEY_E)
	assert(meadow.actor.get_parameter("health") >= 75 and hud.items[0].is_empty(), "POTION_REAL_USE")
	var donut = meadow.entities.get_entity("DONUT")
	var land := _world(Vector2(76, 8))
	_button(MOUSE_BUTTON_LEFT, _slot(2), true)
	await _move(land)
	assert(hud.dragged_item == "DONUT", "DRAG_HAS_FEEDBACK")
	_button(MOUSE_BUTTON_LEFT, land, false)
	await _frames()
	assert(not donut.stowed and hud.items[2].is_empty(), "DRAG_SPAWNS_SAME_ITEM_ON_GROUND")
	await _tap(KEY_TAB)
	assert(meadow.editor.visible and meadow._target == "DONUT", "TAB_NEAR_FRONT_ITEM")
	var water: float = meadow._water_seconds
	await _frames(8)
	assert(is_equal_approx(meadow._water_seconds, water), "HACK_STOPS_WATER")
	await _tap(KEY_ESCAPE)
	assert(not meadow.editor.visible and meadow._water_seconds > water, "ESC_RESUMES_WORLD")
	await _tap(KEY_ESCAPE)
	assert(not hud.bag_open, "ESC_CLOSES_BAG")
	await _tap(KEY_M)
	assert(hud.map_large, "M_OPENS_MAP")
	await _tap(KEY_ESCAPE)
	assert(not hud.map_large, "ESC_CLOSES_MAP")
	_button(MOUSE_BUTTON_LEFT, hud.tool_center(), true)
	await _frames()
	assert(not hud.wheel_open and not hud.tool_down and meadow._tool_press_age >= 0.0)
	meadow.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not hud.wheel_open and not hud.tool_down, "NO_STUCK_WHEEL_ON_LOST_FOCUS")
	_button(MOUSE_BUTTON_LEFT, hud.tool_center(), false)
	await _frames()
	var viewport := root.get_visible_rect().size
	print("MEADOWS GUI OK, window ",root.size,", viewport ", viewport, ": movement, HUD, wheel, Enter GUI, E/LMB, potion, drag, Tab pause, Esc, map")
	meadow.queue_free()
	await _frames(3)
	Input.set_custom_mouse_cursor(null)
	await _frames(2)
	quit()
