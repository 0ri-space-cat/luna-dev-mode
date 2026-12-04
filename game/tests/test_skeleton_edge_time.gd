extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Anomaly = preload("res://scripts/runtime2d/edge_anomaly_2d.gd")
const Edge = preload("res://scripts/skeleton/forgotten_edge_layout.gd")


func _initialize() -> void:
	call_deferred("_run")


func _place(home, body, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)
	body.location_id = home._entity_location(point)


func _collapse_and_reopen(game) -> bool:
	var home: Island = game.home
	var approach := Vector2(3710, 1285)
	var crossing := Vector2(3710, 1355)
	home._move_home_travelers(approach, Edge.SERVICE)
	home.edge.elapsed = Edge.INTACT_SECONDS - 1.0
	home._tick_edge(0.0)
	assert(Edge.collapse_progress(home.edge.elapsed) > 0.0)
	assert(await _walk_to(home, crossing))
	assert(home._surfaces.has(Edge.CYCLE_SPAN))
	var saved_phase := home.edge.elapsed
	assert(game.save_game() and game.load_game())
	assert(home.edge.elapsed == saved_phase and home.actor.position.distance_to(crossing) <= 4.0)
	assert(home._surfaces.has(Edge.CYCLE_SPAN))
	assert(game.system_pause.begin(game.SystemPause.EDITOR, home, home.actor))
	for frame in 20:
		await physics_frame
	assert(home.edge.elapsed == saved_phase and home._surfaces.has(Edge.CYCLE_SPAN))
	game.system_pause.finish()
	var recoveries := home.actor.recoveries
	for frame in 90:
		await physics_frame
		if home.actor.recoveries > recoveries:
			break
	assert(home.actor.recoveries == recoveries + 1 and Edge.D4.has_point(home.actor.position))
	assert(home.actor.motion.grounded and not home._surfaces.has(Edge.CYCLE_SPAN))
	assert(not home.edge.time_owned)
	assert(game.save_game() and game.load_game())
	assert(not home._surfaces.has(Edge.CYCLE_SPAN) and Edge.D4.has_point(home.actor.position))
	assert(await _retreat_from_collapsed_span(game))
	# Let the same local simulation restore the bridge on its own.
	for frame in 265:
		await physics_frame
		if home._surfaces.has(Edge.CYCLE_SPAN):
			break
	assert(home._surfaces.has(Edge.CYCLE_SPAN) and Edge.collapse_progress(home.edge.elapsed) == 0.0)
	assert(await _walk_to(home, Edge.DESK))
	assert(home.interact() and home.edge.time_owned)
	assert(await _walk_to(home, approach))
	assert(game.save_game() and game.load_game() and home.edge.time_owned)
	return true


func _walk_to(home: Island, point: Vector2) -> bool:
	for frame in 100:
		var offset: Vector2 = point - home.actor.position
		if offset.length() <= 5.0:
			home.apply_player_input(Vector2.ZERO)
			if home.actor.motion.grounded:
				break
		else:
			home.apply_player_input(offset.normalized())
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return home.actor.position.distance_to(point) <= 5.0 and home.actor.motion.grounded


func _retreat_from_collapsed_span(game: Node) -> bool:
	var home := game.home as Island
	var head := Vector2(3780, 1295)
	var shelf := Vector2(3780, 1361)
	assert(await _walk_to(home, head))
	assert(await _walk_to(home, shelf))
	assert(home.actor.motion.elevation == -18.0 and home.actor.location_id == Edge.SERVICE)
	assert(game.save_game() and game.load_game())
	assert(home.actor.motion.elevation == -18.0 and not home._surfaces.has(Edge.CYCLE_SPAN))
	assert(await _walk_to(home, head) and home.actor.motion.elevation == 0.0)
	return await _walk_to(home, Vector2(3710, 1285)) and not home.edge.time_owned


func _sky_portal_returns_to_ordinary_world(game) -> bool:
	var home: Island = game.home
	var luna := home.actor
	assert(not home.shoot_portal_at_sky())
	home._move_home_travelers(Edge.PORTAL_GUN, Edge.ID, Edge.WORKSHOP_SHELF["height"])
	assert(home.interact() and home.edge.portal_owned)
	home._move_home_travelers(Edge.ENTRY, Edge.ID)
	assert(home.place_portal(0) and home.place_portal(1, Edge.FALL_ENTRY))
	var saved_pair: Dictionary = home.edge.snapshot()
	var shell := home.entities.get_entity(Island.Life.SHELL_ID) as Island.EntityBody
	home._place_friend(shell, Edge.ENTRY + Vector2(23, 0), 0.0)
	assert(home.interact_with_attachment(shell.entity_id) and luna._rider == shell)
	var shot := InputEventKey.new()
	shot.keycode = KEY_F11
	shot.ctrl_pressed = true
	shot.pressed = true
	home.keyboard = true
	root.push_input(shot, true)
	home.keyboard = false
	assert(home._portal_journey.stage == home.PortalJourney.Stage.SKY_TRANSIT)
	assert(not luna.visible and not shell.visible and not game.save_game())
	assert(not home.shoot_portal_at_sky() and not home.place_portal(1))
	var unavailable := home._portal_journey.destination
	var blocker := home.entities.get_entity(Island.Life.STONE_ID) as Island.EntityBody
	home._place_friend(blocker, unavailable, 0.0)
	for frame in 45:
		await physics_frame
		if home._portal_journey.stage == home.PortalJourney.Stage.SKY_DESCENT:
			break
	assert(home._portal_journey.stage == home.PortalJourney.Stage.SKY_DESCENT)
	assert(home.actor == luna and luna.visible and shell.visible and luna._rider == shell)
	assert(luna.position != unavailable and luna.location_id in home._ordinary_public_addresses())
	assert(luna.location_id != Edge.ID and not home._room_bounds_at(luna.position).has_area())
	assert(luna.motion.elevation > 0.0 and not luna.motion.grounded and not game.save_game())
	for frame in 45:
		await physics_frame
		if home._portal_journey.stage == home.PortalJourney.Stage.SKY_LANDING:
			break
	assert(home._portal_journey.stage == home.PortalJourney.Stage.SKY_LANDING)
	assert(luna.motion.grounded and luna.motion.elevation == 0.0 and luna.recoveries == 0)
	for frame in 30:
		await physics_frame
		if not home.sky_portal_active():
			break
	assert(not home.sky_portal_active() and not game._away)
	assert(home.edge.portal_a == saved_pair["portal_a"] and home.edge.portal_b == saved_pair["portal_b"])
	var arrival: Vector2 = luna.position
	assert(game.save_game() and game.load_game())
	assert(home.actor.position == arrival and home.actor._rider.entity_id == Island.Life.SHELL_ID)
	assert(home.edge.portal_a == saved_pair["portal_a"] and home.edge.portal_b == saved_pair["portal_b"])
	return true


func _scaled_portal_pair_is_reversible(game) -> bool:
	var home: Island = game.home
	var source := Edge.ENTRY
	var destination := Edge.FALL_ENTRY
	var legacy: Dictionary = home.make_snapshot()
	legacy["edge"].erase("portal_settings")
	assert(home.apply_snapshot(legacy) and home.edge.portal_settings == home.EdgeState.DEFAULT_PORTAL_SETTINGS)
	home._move_home_travelers(source, Edge.ID)
	assert(home.get_wand_editor_tabs(home.PORTAL_SETTINGS_ID).is_empty())
	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))
	assert(home._pointing_at_portable_portal(source - Vector2(0, 15)))
	assert(not home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "SIZE_B", 1.25))
	home._toggle_debug_editor(home.PORTAL_SETTINGS_ID)
	assert(home.get_wand_editor_tabs(home.PORTAL_SETTINGS_ID)["Портал-ган"].size() == 4)
	assert(home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "SIZE_B", 1.25))
	assert(home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "COLOR_A", 2))
	assert(home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "COLOR_B", 3))
	assert(not home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "SIZE_A", 0.4))
	assert(not home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "COLOR_B", 99))
	home._toggle_debug_editor()
	var bad: Dictionary = home.make_snapshot()
	bad["edge"]["portal_settings"][1]["scale"] = 0.0
	assert(not home.apply_snapshot(bad))
	assert(home.edge.portal_settings[1]["scale"] == 1.25)
	var luna_size: float = home.actor.get_parameter("size")
	var shell_size: float = home.actor._rider.get_parameter("size")
	assert(home.actor._rider.entity_id == Island.Life.SHELL_ID)
	var blocker := home.entities.get_entity(Island.Life.STONE_ID) as Island.EntityBody
	var narrow := destination + Vector2(19, 0)
	var clear := destination + Vector2(55, 0)
	home._place_friend(blocker, narrow, 0.0)
	assert(home._ordinary_arrival_is_safe(Edge.ID, destination))
	assert(not home.interact() and home.actor.position == source and home.actor.body_size == luna_size)
	home._place_friend(blocker, clear, 0.0)
	assert(home.interact())
	home._place_friend(blocker, narrow, 0.0)
	home._tick_portal_journey(1.1)
	assert(home.actor.visible and home.actor.position == source)
	assert(home.actor.body_size == luna_size and home.actor._rider.body_size == shell_size)
	home._place_friend(blocker, clear, 0.0)
	home.actor._impulse_velocity = Vector2(12, 0)
	assert(home.interact())
	home._tick_portal_journey(1.1)
	assert(home.actor.position == destination and home.actor._impulse_velocity == Vector2(12, 0))
	assert(is_equal_approx(home.actor.body_size, luna_size * 1.25))
	assert(is_equal_approx(home.actor._rider.body_size, shell_size * 1.25))
	assert(game.save_game() and game.load_game())
	assert(is_equal_approx(home.actor.body_size, luna_size * 1.25))
	assert(is_equal_approx(home.actor._rider.body_size, shell_size * 1.25))
	assert(home.edge.portal_settings == [{"scale": 1.0, "color": 2}, {"scale": 1.25, "color": 3}])
	assert(home.interact())
	home._tick_portal_journey(1.1)
	assert(home.actor.position == source)
	assert(is_equal_approx(home.actor.body_size, luna_size) and is_equal_approx(home.actor._rider.body_size, shell_size))
	home._toggle_debug_editor(home.PORTAL_SETTINGS_ID)
	assert(home.request_wand_parameter_edit(home.PORTAL_SETTINGS_ID, "SIZE_A", 0.5))
	home._toggle_debug_editor()
	assert(not home.interact() and home.actor.position == source)
	var settings: Array = home.edge.portal_settings.duplicate(true)
	assert(home.clear_portals() and home.edge.portal_a.is_empty() and home.edge.portal_b.is_empty())
	assert(home.edge.portal_settings == settings)
	return true


func _run() -> void:
	Engine.time_scale = 3.0
	var game = Scene.instantiate()
	game.profile_path = "user://luna_anomaly_test_%d.json" % OS.get_process_id()
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	var fox = home.entities.get_entity(Anomaly.FOX)
	var cat = home.entities.get_entity(Anomaly.CAT)
	var rabbit = home.entities.get_entity(Anomaly.RABBIT)
	assert(fox != null and cat != null and rabbit != null)
	_place(home, fox, Anomaly.FOX_ROUTE[0])
	home.anomalies.fox_index = 1
	home.anomalies.fox_elapsed = 0.0
	var prior: Vector2 = fox.position
	home._tick_anomalies(1.6)
	assert(fox.position != prior and home.anomalies.fox_echo == prior)
	assert(home.entities.get_entity(Anomaly.FOX) == fox)
	_place(home, cat, Anomaly.CAT_ROUTE[1])
	home.anomalies.cat_delay = 2
	home.anomalies.cat_history.assign([Anomaly.CAT_ROUTE[0], Anomaly.CAT_ROUTE[0], Anomaly.CAT_ROUTE[1], Anomaly.CAT_ROUTE[1]])
	home.anomalies.cat_elapsed = 0.0
	home._tick_anomalies(0.5)
	assert(cat.position == Anomaly.CAT_ROUTE[0])
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	assert(home.apply_snapshot(snapshot) and home.anomalies.cat_delay == 2)
	assert(home.entities.get_entity(Anomaly.FOX) != null)
	assert(not home.start_time_forward() and not home.rewind_local_time())
	assert(await _collapse_and_reopen(game))
	_place(home, home.actor, Edge.FALL_ENTRY)
	home._tick_local_time(0.1)
	for i in range(8):
		home._tick_local_time(0.25)
	_place(home, home.actor, Edge.FALL_ENTRY + Vector2(45, 0))
	for i in range(4):
		home._tick_local_time(0.25)
	assert(home.rewind_local_time(2.0))
	assert(home.actor.position == Edge.FALL_ENTRY and home.edge.time_owned)
	assert(home.start_time_forward() and not home.actor.accepts_player_input())
	var forward_save: Dictionary = home.make_snapshot()
	assert(home.apply_snapshot(forward_save) and home.actor.accepts_player_input())
	assert(home.start_time_forward())
	home._tick_local_time(6.0)
	assert(home.actor.accepts_player_input())
	assert(await _sky_portal_returns_to_ordinary_world(game))
	assert(_scaled_portal_pair_is_reversible(game))
	var profile: String = game.profile_path
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".next", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("M3.186–195: anomalous fauna, local rewind, bounded autonomy, safe public sky drop and reversible portal sizes")
	quit()
