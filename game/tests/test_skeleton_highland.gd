extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Mountain = preload("res://scripts/skeleton/mountain_layout.gd")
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
	assert(not home.actor.fits_walls_at(Vector2(1770, 312), 0.0, 11.0))
	assert(home.actor.fits_walls_at(Vector2(1770, 312), 0.0, 5.5))
	_place(home, home.actor, Mountain.CAMERA_POINT)
	assert(home.interact() and home.highland.camera_owned)
	_place(home, home.actor, Mountain.COMPASS)
	assert(home.interact() and home.highland.compass_owned)
	assert(home.cycle_compass() and home.actor.world_gravity_multiplier == 0.5)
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
	await create_timer(0.25).timeout
	game.queue_free()
	await process_frame
	print("M3.162–173 mountain geography, camera, compass, wind, ray and saved observer")
	quit()

func _walk_to(body: Node, destination: Vector2, ticks: int) -> bool:
	for tick in ticks:
		if body.motion.grounded and body.position.distance_to(destination) < 12.0:
			return true
		await physics_frame
	return false
