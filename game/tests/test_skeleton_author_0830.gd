extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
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
	root.push_input(event)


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

	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("§08.30: map input, old profile migration and durable overload escape")
	quit()
