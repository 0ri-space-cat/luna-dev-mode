extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Store = preload("res://scripts/runtime2d/save_store_2d.gd")

var game: Adventure
var profile := "user://luna_author_0830_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _open() -> void:
	game = Scene.instantiate()
	game.profile_path = profile
	root.add_child(game)


func _press(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _run() -> void:
	_open()
	await physics_frame
	var home := game.home
	assert(home.city_tools.owned.is_empty() and home._mini_map.visible)
	_press(KEY_M)
	await process_frame
	assert(home._world_map.visible and home._world_map.discovered == [home.ISLAND_ID])
	_press(KEY_ESCAPE)
	await process_frame
	assert(not home._world_map.visible and not paused)

	var old_save := home.make_snapshot()
	var old_tools: Dictionary = old_save["city_tools"]
	old_tools["owned"] = ["BESTIARY", "PIXEL_GLOBE", "LUNA_ROOM_DOOR"]
	old_tools["seen"] = ["fox"]
	old_tools["visited"] = [home.ISLAND_ID, home.Meadows.LOCATION_ID, home.City.CAFE_ID]
	assert(home.apply_snapshot(old_save))
	home._refresh_eternia_maps()
	assert(home.city_tools.owned == ["BESTIARY", "LUNA_ROOM_DOOR"])
	assert(home.city_tools.seen == ["fox"] and home.city_tools.visited == old_tools["visited"])
	assert(home._world_map.discovered == [home.ISLAND_ID, home.Meadows.LOCATION_ID])
	assert(home._mini_map.discovered == home._world_map.discovered)
	assert(not home.city_tools.acquire("PIXEL_GLOBE"))
	assert(game.save_game())

	game.system_pause.keyboard = false
	home.keyboard = false
	# Make the scheduled wand reset eligible without waiting for two other
	# presentations. The third overload is the actual event-bus overflow.
	for count in 2:
		assert(game.journal.accept("Previous overload", true))
		game.journal.acknowledge()
	assert(game.demonstrate_overload() and game.journal.pending["action"] == game.Journal.RESET_WAND)
	assert(game._recovery_view.active and game.RecoveryView.DURATION >= 9.0)
	assert(game._recovery_view.get_node("Message").text.contains("Incident recorded"))
	var clock := home.world_clock.snapshot()
	for count in 3:
		assert(game.system_pause.resist(Vector2.RIGHT))
	assert(game.system_pause.freed)
	# The start-island bridge remains closed. Walk toward the left edge instead.
	home.actor.direction = Vector2.LEFT
	for tick in 230:
		if game._away:
			break
		await physics_frame
	assert(game._away and game.outer.current_address == game.OuterRoutes.BLACK_VOID)
	assert(game.outer.hosted_entry == game.OuterRoutes.OVERLOAD_ENTRY)
	assert(game.journal.applied == 0 and game.journal.history.back()["escaped"])
	assert(game.journal.history.back()["overload"] and game.journal.history.back()["action"].is_empty())
	assert(game.journal.instability >= 59.0 and home.world_clock.snapshot() == clock)

	game.queue_free()
	await process_frame
	_open()
	assert(game._profile_valid and game._away and game.outer.hosted_entry == game.OuterRoutes.OVERLOAD_ENTRY)
	assert(game.journal.serial == 3 and game.journal.applied == 0)
	assert(not game.white_discovered and not game.meta.merged)
	assert(game.outer._return_to_safe_point())
	assert(game.home.actor.position.is_equal_approx(game.home.SPAWN))
	assert(game.home.city_tools.owned == ["BESTIARY", "LUNA_ROOM_DOOR"])
	assert(game.load_game() and game.journal.history.back()["escaped"])
	assert(await _exercise_cursor())

	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("§08.30: map input, old profile migration, durable overload escape and cursor permissions")
	quit()


func _mouse(point: Vector2, pressed: bool, double_click: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = pressed
	event.double_click = double_click
	root.push_input(event, true)


func _drag(start: Vector2, end: Vector2) -> void:
	_mouse(start, true)
	var event := InputEventMouseMotion.new()
	event.position = end
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)
	_mouse(end, false)


func _screen(home, point: Vector2) -> Vector2:
	return home.get_global_transform_with_canvas() * point


func _map_point(map, region: String) -> Vector2:
	return map.get_global_transform_with_canvas() * map.point_for(region)


func _exercise_cursor() -> bool:
	var home := game.home
	var near := _screen(home, home.actor.position - Vector2(0, 12))
	assert(not home._try_open_cursor_editor(near))
	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))
	assert(not home._try_open_cursor_editor(Vector2(6, 12)))
	assert(home._try_open_cursor_editor(near) and game.system_pause.mode == game.SystemPause.EDITOR)
	assert(not game.white_discovered)
	for toggle in home._debug_editor.find_children("*", "CheckBox", true, false):
		toggle.button_pressed = true
	for field in home.CURSOR_FIELDS:
		assert(home._cursor_flags.get(field, false))
	_press(KEY_ESCAPE)
	assert(game.system_pause.mode.is_empty())

	var start := home.actor.position
	var height: float = home.actor.body_height() * 0.35
	_drag(_screen(home, start - Vector2(0, height)), _screen(home, start + Vector2(35, -height)))
	assert(home.actor.position.distance_to(start + Vector2(35, 0)) < 1.0)
	var portrait := home.get_node("Interface/ProfilePortrait") as Control
	_mouse(portrait.get_global_rect().get_center(), true, true)
	assert(home._profile_panel.visible)
	_press(KEY_ESCAPE)

	_press(KEY_M)
	var large := home._world_map
	_drag(_map_point(large, home.ISLAND_ID), _map_point(large, home.Meadows.LOCATION_ID))
	assert(home._entity_location(home.actor.position) == home.Meadows.LOCATION_ID)
	assert(not large.point_for(game.OuterRoutes.WHITE_ADDRESS).is_finite())
	_press(KEY_M)
	var small := home._mini_map
	_drag(_map_point(small, home.Meadows.LOCATION_ID), _map_point(small, home.ISLAND_ID))
	assert(home._entity_location(home.actor.position) == home.ISLAND_ID)

	assert(game.save_game() and game.load_game())
	await physics_frame
	assert(home._cursor_flags.size() == home.CURSOR_FIELDS.size())
	assert(home.access.set_wand_mode(home.AccessState.ORDINARY))
	_drag(_map_point(small, home.ISLAND_ID), _map_point(small, home.Meadows.LOCATION_ID))
	assert(home._entity_location(home.actor.position) == home.ISLAND_ID)

	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))
	var cat := home.entities.get_entity(home.City.CAT) as Island.EntityBody
	home._move_home_travelers(cat.position + Vector2(0, 50), home.City.CITY_ID)
	home._camera.force_update_scroll()
	var cat_origin := cat.position
	var cat_projection := Vector2(0, cat.motion.elevation + cat.body_height() * 0.35)
	_drag(_screen(home, cat_origin - cat_projection), _screen(home, cat_origin - cat_projection + Vector2(30, 0)))
	assert(cat.position.distance_to(cat_origin + Vector2(30, 0)) < 1.0)
	var resident := home.entities.get_entity(home.PASSERBY) as Island.EntityBody
	assert(not home._cursor_body_allowed(resident))
	return not game.white_discovered and not game.meta.merged
