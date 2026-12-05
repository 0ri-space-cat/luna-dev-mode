extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Mountain = preload("res://scripts/skeleton/mountain_layout.gd")
const H7 = preload("res://scripts/skeleton/mountain_h7_2d.gd")
const Routes = preload("res://scripts/skeleton/friend_routes_2d.gd")


func _initialize() -> void:
	call_deferred("_run")


func _place(home, body, point: Vector2, height: float = 0.0) -> void:
	body.position = point
	body.motion.reset_on_surface(point, height)
	body.location_id = home._entity_location(point)


func _run() -> void:
	var game = Scene.instantiate()
	game.profile_path = "user://luna_highland_test_%d.json" % OS.get_process_id()
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	assert(home._entity_location(Mountain.ENTRY) == Mountain.MOUNTAIN)
	assert(home._entity_location(Vector2(1725, 880)) == Island.Valley.LOCATION_ID)
	assert(not Mountain.H2.intersects(Island.MiaLab.DEEP))
	assert(not home.toggle_camera_lock() and not home.cycle_compass())
	var before_sky: Dictionary = home.make_snapshot()
	assert(await _ordinary_sky_ride(home))
	assert(home.apply_snapshot(before_sky))
	assert(not home.actor.fits_walls_at(Vector2(1770, 312), 0.0, 11.0))
	assert(home.actor.fits_walls_at(Vector2(1770, 312), 0.0, 5.5))
	_place(home, home.actor, Mountain.CAMERA_POINT)
	assert(home.interact() and home.highland.camera_owned)
	_place(home, home.actor, Mountain.COMPASS)
	assert(home._highland_action() != "Взять Гравитационный компас" and not home.cycle_compass())
	# A pre-transfer profile with an already acquired original must keep its
	# ownership and current gravity, without spawning a second original.
	var legacy: Dictionary = home.make_snapshot()
	legacy.erase("guardian_reward_layout")
	legacy["entities"] = legacy["entities"].filter(func(entry): return entry["id"] != Island.WaterfallGuardian.COMPASS_ID)
	legacy["highland"]["compass_owned"] = true
	legacy["highland"]["gravity_index"] = 1
	assert(home.apply_snapshot(legacy) and home.highland.compass_owned)
	assert(home.entities.get_entity(Island.WaterfallGuardian.COMPASS_ID) == null)
	assert(home.actor.world_gravity_multiplier == 0.5)
	assert(home.apply_snapshot(home.make_snapshot()) and home.highland.gravity_index == 1)
	assert(home.actor.get_parameter("gravity_scale") == 1.0)
	_place(home, home.actor, Mountain.WIND.get_center())
	home._sync_highland_forces()
	assert(home.actor.environmental_wind.z > 0.0)
	var ray = home.entities.get_entity(Mountain.RAY_ID)
	assert(ray != null and ray.can_fly() and ray.get_parameter("rideable"))
	_place(home, home.actor, Vector2(1945, 1610), 18.0)
	home._update_local_camera()
	home._camera.reset_smoothing()
	home._sync_mountain_bridge()
	assert(not home._surfaces.has(Mountain.CAMERA_BRIDGE))
	home.set_luna_eyes(false)
	home._sync_mountain_bridge()
	assert(not home._surfaces.has(Mountain.CAMERA_BRIDGE))
	_place(home, home.actor, Mountain.ENTRY)
	home._update_local_camera()
	home._camera.reset_smoothing()
	assert(home.toggle_camera_lock())
	home.highland.camera_lock = Vector2(900, 350)
	home._update_local_camera()
	home._camera.reset_smoothing()
	_place(home, home.actor, Vector2(1945, 1610), 18.0)
	home._sync_mountain_bridge()
	assert(home._surfaces.has(Mountain.CAMERA_BRIDGE) and home.actor.accepts_player_input())
	var state: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	assert(home.apply_snapshot(state) and home.highland.camera_mode == "LOCKED")
	assert(home.return_to_luna() and home.highland.camera_mode == "FOLLOW")
	assert(not home._surfaces.has(Mountain.CAMERA_BRIDGE))
	_place(home, home.actor, Vector2(2100, 1890))
	assert(not home.social.prism_owned and not home.prism_active)
	assert(home._highland_action() == "Рассмотреть старые рисунки" and home.interact())
	assert(home.get_node("Interface/SaveNotice").text.contains("две перекрывающиеся"))
	assert(not home.social.prism_owned and not home.prism_active)
	# Oracle needs a real available entity, not only its position.
	var oracle = home.entities.get_entity(Mountain.ORACLE_ID)
	_place(home, home.actor, oracle.position + Vector2(-15, 0), oracle.motion.elevation)
	assert(home._highland_action() == "Поговорить с Оракулом")
	assert(oracle.set_parameter("ai_enabled", false))
	assert(home._highland_action() != "Поговорить с Оракулом")
	assert(oracle.set_parameter("ai_enabled", true))
	_place(home, home.actor, Vector2(2100, 1890))
	home.flute_owned = true
	assert(home.perform_music("DULRDU") and home._mountain_echo > 0.0)
	var bad: Dictionary = state.duplicate(true)
	bad["highland"]["camera_owned"] = false
	assert(not home.apply_snapshot(bad))
	# RE44: take the normal mountain road down and back, never spawn a copy.
	# Restore normal gravity and camera so the visit requires no secret tools.
	home.highland.gravity_index = 0
	home._sync_highland_forces()
	_place(home, home.actor, Island.SPAWN)
	oracle = home.entities.get_entity(Mountain.ORACLE_ID)
	assert(oracle.set_parameter("speed", 2.5))
	assert(home.world_clock.set_time_of_day(Routes.ORACLE_WALK_START))
	var count_before: int = home.entities.list_ids().size()
	var social_before: Dictionary = home.social.snapshot()
	assert(await _walk_to(oracle, Routes.ORACLE_PATH[2], 600), "Oracle ridge: %s Z=%s" % [oracle.position, oracle.motion.elevation])
	assert(home.entities.get_entity(Mountain.ORACLE_ID) == oracle)
	assert(oracle.set_parameter("ai_enabled", false))
	var stopped: Vector2 = oracle.position
	for tick in 15:
		await physics_frame
	assert(oracle.position.distance_to(stopped) < 1.0)
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	oracle = home.entities.get_entity(Mountain.ORACLE_ID)
	assert(not oracle.get_parameter("ai_enabled") and oracle.position.distance_to(stopped) < 1.0)
	assert(oracle.set_parameter("ai_enabled", true))
	assert(await _walk_to(oracle, Routes.ORACLE_PATH[-1], 900), "Oracle meadow: %s Z=%s" % [oracle.position, oracle.motion.elevation])
	assert(oracle.location_id == Island.Meadows.LOCATION_ID and is_zero_approx(oracle.motion.elevation))
	_place(home, home.actor, oracle.position + Vector2(-32, 0))
	assert(home._highland_action() == "Поговорить с Оракулом")
	assert(home._interact_highland() and home.get_node("Interface/SaveNotice").text.contains("ветер"))
	assert(home.social.snapshot() == social_before and home.entities.list_ids().size() == count_before)
	assert(not game._has_confirmed_overload(game.journal))
	_place(home, home.actor, Island.SPAWN)
	assert(home.world_clock.set_time_of_day(9 * 60))
	assert(await _walk_to(oracle, Mountain.ORACLE_POINT, 1200), "Oracle shrine: %s Z=%s" % [oracle.position, oracle.motion.elevation])
	assert(is_equal_approx(oracle.motion.elevation, 18.0) and oracle.location_id == Mountain.ORACLE)
	assert(home.entities.get_entity(Mountain.ORACLE_ID) == oracle and home.entities.list_ids().size() == count_before)
	_place(home, home.actor, oracle.position + Vector2(-32, 0), 18.0)
	assert(home._highland_action() == "Поговорить с Оракулом")
	Engine.time_scale = 2.0
	assert(await _arch_overlook(game, home))
	assert(await _personal_gaze_route(game, home))
	assert(await _field_route(game, home))
	await create_timer(0.25).timeout
	game.queue_free()
	await process_frame
	print("Highland: ordinary road, wind, camera, Oracle, H2 arch and both independent H7 branches passed")
	quit()


func _ordinary_sky_ride(home: Island) -> bool:
	Engine.time_scale = 2.0
	# A legacy unmodified ray must be strong enough for the same ride.
	var previous: Dictionary = home.make_snapshot()
	previous["highland_layout"] = 1
	for entry in previous["entities"]:
		if entry["id"] == Mountain.RAY_ID:
			entry["dynamics"]["mass"] = 1.2
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(previous))))
	var ray := home.entities.get_entity(Mountain.RAY_ID) as Island.EntityBody
	assert(is_equal_approx(float(ray.get_parameter("mass")), Mountain.RAY_MASS))
	var edited: Dictionary = previous.duplicate(true)
	for entry in edited["entities"]:
		if entry["id"] == Mountain.RAY_ID:
			entry["dynamics"]["mass"] = 2.4
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(edited))))
	assert(is_equal_approx(float(home.entities.get_entity(Mountain.RAY_ID).get_parameter("mass")), 2.4))
	assert(home.apply_snapshot(previous))
	ray = home.entities.get_entity(Mountain.RAY_ID) as Island.EntityBody
	var approach := Mountain.RAY_POINT + Vector2(-40, 0)
	home._move_home_travelers(approach, Mountain.SKY)
	assert(home.world_clock.set_time_of_day(539.0))
	# Watch the original resident actually rise and bank before approaching.
	for frame in 130:
		if ray.motion.elevation > 25.0 and ray.position.x > Mountain.RAY_POINT.x + 40.0:
			break
		await physics_frame
	assert(ray.motion.elevation > 25.0 and ray.position.x > Mountain.RAY_POINT.x + 40.0)
	assert(home.world_clock.set_time_of_day(544.0))
	assert(await _walk_to(ray, Mountain.RAY_POINT, 150))
	assert(await _walk_h7(home, [Mountain.RAY_POINT + Vector2(-23, 0)]))
	assert(home.interact_with_attachment() and home.actor.is_riding())
	# These are the same vertical and horizontal inputs as Space and WASD.
	home.actor.swim_intent = 1.0
	for frame in 100:
		if ray.motion.elevation >= 67.0:
			break
		await physics_frame
	assert(ray.motion.elevation >= 67.0 and ray.has_passenger(), "Mounted H3 rise: %s (%s)" % [ray.motion.elevation, ray._load_factor()])
	var shelf := Mountain.HIGH_SHELF_VIEW
	for frame in 200:
		var offset := shelf - ray.position
		if offset.length() <= 4.0:
			break
		home.apply_player_input((offset / 14.0).limit_length())
		home.actor.swim_intent = 1.0 if ray.motion.elevation + ray.motion.vertical_speed * 0.45 < 84.0 else 0.0
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	home.actor.swim_intent = 0.0
	assert(ray.position.distance_to(shelf) <= 4.0 and ray.motion.elevation > 48.0, "H4 arrival: %s, %s" % [ray.position, ray.motion.elevation])
	# Save the real rider and carrier on the same airborne trajectory.
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	ray = home.entities.get_entity(Mountain.RAY_ID) as Island.EntityBody
	assert(ray.has_passenger() and home.actor.is_riding())
	for frame in 90:
		if ray.motion.grounded:
			break
		await physics_frame
	assert(ray.motion.grounded and is_equal_approx(ray.motion.elevation, 48.0))
	assert(home.interact_with_attachment() and not home.actor.is_riding())
	assert(await _walk_h7(home, [Vector2(2020, 1890), Vector2(1972, 1880), Vector2(1958, 1815)]))
	assert(home.actor.recoveries == 0 and not home.highland.compass_owned and not home.flute_owned)
	Engine.time_scale = 1.0
	print("H3 RAY PASS: ordinary boarding, steered flight, air save and landing on the H4 shelf")
	return true


func _arch_overlook(game: Node, home: Island) -> bool:
	var public_path := Vector2(1730, 1533)
	home._move_home_travelers(public_path, Mountain.MOUNTAIN)
	await process_frame
	assert(home.mountain_h7._arch_cover.visible)
	assert(await _walk_h7(home, [Vector2(1730, 1475)]))
	assert(not home.mountain_h7._arch_cover.visible and home.wand_pair.original.carried)
	assert(home.actor.location_id == Mountain.MOUNTAIN and not home.mountain_h7.open)
	assert(game.save_game() and game.load_game())
	assert(await _walk_h7(home, [public_path]))
	return home.mountain_h7._arch_cover.visible


func _personal_gaze_route(game: Node, home: Island) -> bool:
	var approach := Vector2(1790, 1745)
	home._move_home_travelers(approach, Mountain.SKY)
	home.crystal_observer.facing = Vector2.LEFT
	home.set_luna_eyes(true)
	assert(not home._surfaces.has(H7.WIND_BRIDGE) and home._walls.has(H7.EYE_DOOR))
	home.crystal_observer.facing = Vector2.RIGHT
	home.set_luna_eyes(true)
	assert(home._surfaces.has(H7.WIND_BRIDGE) and home._walls.has(H7.EYE_DOOR))
	assert(home.wand_pair.original.carried and not home.mountain_h7.open)
	home.set_luna_eyes(false)
	assert(home._surfaces.has(H7.WIND_BRIDGE) and not home._walls.has(H7.EYE_DOOR))
	assert(await _walk_h7(home, [Vector2(1732, 1745)]))
	assert(game.save_game() and game.load_game() and not home.crystal_observer.luna_eyes_open)
	assert(await _walk_h7(home, [Vector2(1691, 1745)]))
	home.set_luna_eyes(true)
	assert(home._walls.has(H7.EYE_DOOR))
	assert(await _walk_h7(home, [Vector2(1691, 1796)]))
	assert(home.actor.motion.elevation == -24.0)
	assert(await _walk_h7(home, [Vector2(1807, 1796), Vector2(1840, 1770)]))
	return home.actor.motion.elevation == 0.0 and home.actor.recoveries == 0


func _field_route(game: Node, home: Island) -> bool:
	var approach := Vector2(1855, 1832)
	var span := Vector2(1855, 2038)
	assert(await _walk_h7(home, [approach]))
	var route := home.mountain_h7
	assert(not route.open and route.action().is_empty() and home._walls.has(H7.CLIFF))
	home.apply_player_input(Vector2.DOWN)
	for frame in 22:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.y < H7.CLIFF["bounds"].position.y)

	home._move_home_travelers(Vector2(1515, 1430), Mountain.MOUNTAIN)
	assert(home.wand_pair.duplicate_in_water(Vector2(1950, 1810), Mountain.SKY))
	home.wand_magic.sync_pair(home.wand_pair.retained, true)
	home.wand_pair.duplicate.radius = 80.0
	assert(home.drop_held_wand())
	home._move_home_travelers(approach, Mountain.SKY)
	await process_frame
	assert(not route.open and home.wand_pair.outside_all_on_plane(approach))
	home.wand_pair.duplicate.radius = 28.0
	await process_frame
	assert(route.open and await _walk_h7(home, [H7.OUTSIDE[0]]))
	assert(home.interact() and H7.BALCONY.has_point(home.actor.position))
	assert(await _walk_h7(home, [span]))
	assert(home.actor.motion.elevation == 0.0 and game.save_game() and game.load_game())
	assert(await _walk_h7(home, [Vector2(1855, 2091)]))
	home.wand_pair.duplicate.radius = 100.0
	await process_frame
	assert(not route.open and not home._surfaces.has(H7.SKY_BRIDGE))
	assert(game.save_game() and game.load_game() and H7.SHELF.has_point(home.actor.position))
	assert(await _walk_h7(home, [span]) and home.actor.motion.elevation == -24.0)
	assert(await _walk_h7(home, [Vector2(1903, 2046), Vector2(1903, 1988), H7.INSIDE[0]]))
	assert(home.actor.motion.elevation == 0.0 and home.interact() and H7.NICHE.has_point(home.actor.position))
	assert(route.action().is_empty() and await _walk_h7(home, [approach]))
	assert(home._walls.has(H7.CLIFF) and home.actor.location_id == Mountain.SKY)
	return home.actor.recoveries == 0


func _walk_h7(home: Island, destinations: Array) -> bool:
	for point: Vector2 in destinations:
		for frame in 240:
			var gap: Vector2 = point - home.actor.position
			if gap.length_squared() < 9.0 and home.actor.motion.grounded:
				break
			home.apply_player_input((gap / 12.0).limit_length())
			await physics_frame
		home.apply_player_input(Vector2.ZERO)
		if home.actor.position.distance_to(point) >= 3.0 or not home.actor.motion.grounded:
			push_error("H7 approach %s stopped at %s, Z=%s" % [point, home.actor.position, home.actor.motion.elevation])
			return false
		await physics_frame
	return true


func _walk_to(body: Node, destination: Vector2, ticks: int) -> bool:
	for tick in ticks:
		if body.motion.grounded and body.position.distance_to(destination) < 12.0:
			return true
		await physics_frame
	return false
