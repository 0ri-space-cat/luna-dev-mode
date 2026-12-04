extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Finds = preload("res://scripts/skeleton/secret_finds_layout.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game = Scene.instantiate()
	game.profile_path = "user://luna_finds_%d.json" % OS.get_process_id()
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	assert(home.access.wand_mode == home.AccessState.ORDINARY)
	_place(home, Vector2(4550, 515))
	assert(not home._take_city_tool("GRAVITY_GUN"))
	_place(home, Finds.GRAVITY_ENTRY)
	assert(await _walk_to(home, Finds.GRAVITY_POINT))
	assert(home.actor.motion.grounded and is_equal_approx(home.actor.motion.elevation, Finds.GRAVITY_HEIGHT))
	assert(home.interact() and "GRAVITY_GUN" in home.city_tools.owned)
	assert(not home._take_city_tool("GRAVITY_GUN"))
	assert(await _walk_to(home, Finds.GRAVITY_ENTRY))
	_place(home, Vector2(1895, 125))
	assert(not home._take_flute())
	_place(home, Finds.FLUTE_ENTRY)
	assert(await _walk_to(home, Finds.FLUTE_POINT))
	assert(home.actor.motion.grounded and is_equal_approx(home.actor.motion.elevation, Finds.FLUTE_HEIGHT))
	assert(home.interact() and home.flute_owned)
	assert(await _walk_to(home, Finds.FLUTE_ENTRY))
	assert(home.actor.recoveries == 0 and home.access.wand_mode == home.AccessState.ORDINARY)
	assert(home.social.meetings.is_empty() and home.social.invitations.is_empty())
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	assert(home.flute_owned and "GRAVITY_GUN" in home.city_tools.owned)
	assert(await _great_tree_camera(game, home))
	# F2: shrink alone at ground level is insufficient; ordinary branch stairs provide height.
	_place(home, Island.FairyBranch.ENTRY)
	assert(home.perform_music(Island.Music.PHRASES["M03"]))
	assert(home._fairy_door_action().is_empty())
	assert(home.perform_music(Island.Music.PHRASES["M04"]))
	assert(await _walk_to(home, Island.FairyBranch.DOOR))
	assert(home.actor.motion.elevation == Island.FairyBranch.HEIGHT)
	assert(home._fairy_door_action().is_empty())
	assert(home.perform_music(Island.Music.PHRASES["M03"]))
	assert(home._use_fairy_door() and home.actor.location_id == Island.FairyBranch.ID)
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	assert(home.actor.location_id == Island.FairyBranch.ID and home.actor.body_size == 0.5)
	assert(home.entities.get_entity(Island.FairyBranch.RESIDENT) != null)
	assert(home._use_fairy_door() and home.actor.motion.elevation == Island.FairyBranch.HEIGHT)
	assert(await _walk_to(home, Island.FairyBranch.ENTRY))
	assert(home.perform_music(Island.Music.PHRASES["M04"]))
	assert(home.actor.recoveries == 0)
	assert(await _portal_shrink_at_fairy_house(game))
	var profile: String = game.profile_path
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".next", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("Independent elevated finds, physical approach and return, one original each and portal shrink at the fairy house passed")
	quit()


func _portal_shrink_at_fairy_house(game) -> bool:
	var home: Island = game.home
	var site := Island.FairyBranch
	var source: Vector2 = home._ordinary_arrival_points(Island.ForestBank.LOCATION_ID)[0]
	# Seed only late ownership and access. The room, stairs, settings and return
	# are the same physical features and interactions Adventure exposes.
	home.edge.portal_owned = true
	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))
	home._move_home_travelers(site.ENTRY, home._entity_location(site.ENTRY))
	assert(home.place_portal(1))
	home._move_home_travelers(source, home._entity_location(source))
	assert(home.place_portal(0))
	home._toggle_debug_editor(home.PORTAL_SETTINGS_ID)
	assert(home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "SIZE_B", 0.5))
	home._toggle_debug_editor()
	var original_size: float = home.actor.body_size
	assert(home.interact())
	home._tick_portal_journey(1.1)
	assert(home.actor.position == site.ENTRY and home.actor.body_size == 0.5)
	assert(home._fairy_door_action().is_empty())
	assert(await _walk_to(home, site.DOOR))
	assert(home.actor.motion.elevation == site.HEIGHT and home._fairy_door_action() == "Войти в домик феи")
	assert(home.interact() and home.actor.location_id == site.ID and home.actor.body_size == 0.5)
	assert(game.save_game() and game.load_game())
	assert(home.actor.location_id == site.ID and home.actor.body_size == 0.5)
	assert(home.interact() and home.actor.motion.elevation == site.HEIGHT)
	assert(await _walk_to(home, site.ENTRY))
	assert(home.interact())
	home._tick_portal_journey(1.1)
	assert(home.actor.position == source and is_equal_approx(home.actor.body_size, original_size))
	assert(home.actor.recoveries == 0)
	return true


func _place(home: Node, point: Vector2) -> void:
	home.actor.position = point
	home.actor.motion.reset_on_surface(point, 0.0)
	home.actor.location_id = home._entity_location(point)
	home.apply_player_input(Vector2.ZERO)


func _walk_to(home: Node, target: Vector2) -> bool:
	for tick in 220:
		var offset: Vector2 = target - home.actor.position
		if offset.length_squared() < 16.0:
			home.apply_player_input(Vector2.ZERO)
			for settle in 30:
				if home.actor.motion.grounded:
					return true
				await physics_frame
			return false
		home.apply_player_input(offset.normalized())
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	push_error("Find approach: %s at %s, Z=%s" % [target, home.actor.position, home.actor.motion.elevation])
	return false


func _great_tree_camera(game: Node, home: Island) -> bool:
	var city_before: Dictionary = home.city_tools.snapshot()
	var social_before: Dictionary = home.social.snapshot()
	var access_before: Dictionary = home.access.snapshot()
	var meadow := Island.Meadows.LOCATION_ID
	# Map and Bestiary accumulate observations during an ordinary walk, even
	# before their items are owned. Only local discoveries may be appended.
	var local_species: Array[String] = []
	for identity in home.entities.list_ids():
		var body = home.entities.get_entity(identity)
		if body != null and body.location_id == meadow and body.record.category in Island.CityTools.SPECIES:
			if body.record.category not in local_species:
				local_species.append(body.record.category)
	home._move_home_travelers(Vector2(1850, 350), meadow)
	assert(home._great_tree.visible and not home.highland.camera_owned)
	for point in [Vector2(1840, 320), Vector2(1840, 270)]:
		assert(await _walk_to(home, point))
	assert(not home._great_tree.visible and home.actor.body_size == 1.0 and not home.highland.camera_owned)
	var observations_before_save: Dictionary = home.city_tools.snapshot()
	assert(game.save_game() and game.load_game() and not home._great_tree.visible)
	assert(home.city_tools.snapshot() == observations_before_save, "Tree approach: observations changed on reload")
	for point in [Vector2(1840, 350), Vector2(1770, 345)]:
		assert(await _walk_to(home, point))
	assert(home._great_tree.visible)
	home.apply_player_input(Vector2.UP)
	for frame in 30:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(not Island.Mountain.TREE_POCKET.has_point(home.actor.position) and not home.highland.camera_owned)
	assert(not home._highland_action().contains("Камеру"))
	assert(home.perform_music(Island.Music.PHRASES["M03"]))
	assert(await _walk_to(home, Island.Mountain.CAMERA_POINT))
	assert(home._highland_action() == "Взять Камеру" and home.interact())
	assert(home.highland.camera_owned and not home._great_tree.visible)
	observations_before_save = home.city_tools.snapshot()
	assert(game.save_game() and game.load_game() and home.highland.camera_owned)
	assert(home.city_tools.snapshot() == observations_before_save, "Camera pocket: observations changed on reload")
	assert(home._highland_action().is_empty())
	assert(await _walk_to(home, Vector2(1770, 345)))
	assert(home.perform_music(Island.Music.PHRASES["M04"]))
	assert(home._great_tree.visible and home.actor.body_size == 1.0 and home.actor.recoveries == 0)
	assert(home.actor.location_id == meadow, "Camera return changed the meadow address")
	assert(home.social.snapshot() == social_before, "Camera route changed friendships")
	assert(home.access.snapshot() == access_before, "Camera route changed access")
	var city_after: Dictionary = home.city_tools.snapshot()
	var expected_visits: Array = city_before["visited"].duplicate()
	if meadow not in expected_visits:
		expected_visits.append(meadow)
	assert(city_after["visited"] == expected_visits, "Camera route must discover only its ordinary meadow address")
	var seen_before: Array = city_before["seen"]
	var seen_after: Array = city_after["seen"]
	assert(seen_after.size() >= seen_before.size(), "Camera route lost Bestiary observations")
	for index in seen_before.size():
		assert(seen_after[index] == seen_before[index], "Existing Bestiary observations changed")
	var observed: Array = seen_before.duplicate()
	for index in range(seen_before.size(), seen_after.size()):
		var species: String = seen_after[index]
		assert(species in local_species and species not in observed, "Unexpected Bestiary discovery: %s" % species)
		observed.append(species)
	# Yuki's autonomous normalization scans once per second throughout
	# Eternia, even when there are no generated cats. Its saved phase is
	# not a gameplay mutation caused by the Camera route.
	assert(city_before["cat_sizes"].is_empty() and city_after["cat_sizes"].is_empty())
	assert(Island.CityTools.number(city_before["cleanup"], 0.0, 1.0) and float(city_before["cleanup"]) < 1.0)
	assert(Island.CityTools.number(city_after["cleanup"], 0.0, 1.0) and float(city_after["cleanup"]) < 1.0, "Autonomous cleanup phase out of range")
	for key in city_before:
		if key not in ["seen", "visited", "cleanup"]:
			assert(city_after[key] == city_before[key], "Camera route changed unrelated city state: %s" % key)
	return true
