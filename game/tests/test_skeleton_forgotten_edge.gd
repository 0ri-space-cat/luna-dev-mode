extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Outer = preload("res://scripts/skeleton/outer_routes_fixture.gd")
const Edge = preload("res://scripts/skeleton/forgotten_edge_layout.gd")
const City = preload("res://scripts/skeleton/luma_city_layout.gd")


func _initialize() -> void:
	call_deferred("_run")


func _place(home, point: Vector2) -> void:
	home.actor.position = point
	home.actor.motion.reset_on_surface(point, 0.0)
	home.actor.location_id = home._entity_location(point)
	home.actor.direction = Vector2.ZERO


func _run() -> void:
	var game = Scene.instantiate()
	game.profile_path = "user://luna_edge_test_%d.json" % OS.get_process_id()
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	var player = home.actor
	assert(Edge.ID not in home._ordinary_public_addresses())
	assert(home._entity_location(Edge.FALL_ENTRY) == Edge.ID)
	# The already implemented public frame break is now connected to L4.
	_place(home, City.MEADOWS_STATION)
	assert(home.interact() and game._away)
	assert(game.outer.current_address == Outer.BUFFER)
	var guest = game.outer
	guest.actor.position.y = Outer.FRAME.position.y - 2.0
	guest._tick_frame(Outer.OUTWARD_SECONDS, Vector2.UP)
	assert(guest.cracking)
	guest._tick_frame(Outer.CRACK_SECONDS, Vector2.ZERO)
	assert(guest.current_address == Outer.SUBSPACE)
	guest.actor.motion.reset_on_surface(guest.actor.position, 0.0)
	guest._physics_process(0.0)
	assert(not game._away and home.actor == player and player.location_id == Edge.ID)
	# Reach the ordinary exit by walking from the actual P01 landing.
	assert(await _walk_to(home, Edge.RETURN))
	assert(not home.highland.camera_owned and not home.edge.time_owned)
	assert(home.interact() and player.location_id == Island.Coast.LOCATION_ID)
	# R08 known address accepts the real edge; no public route catalogue entry.
	_place(home, Island.AncientConsole.RETURN_POINT)
	home.access.set_wand_mode("PLAYFUL")
	assert(home.teleport_known_location(Edge.ID))
	assert(player.position.distance_to(Edge.ENTRY) < 1.0)
	assert(await _walk_to(home, Vector2(3480, 1138)))
	assert(await _walk_to(home, Edge.FALL_ENTRY))
	assert(await _walk_to(home, Edge.RETURN))
	assert(home.interact() and player.location_id == Island.Coast.LOCATION_ID)
	print("EDGE STAGE: P01 physical return and known address passed")
	assert(await _walk_r07(home))
	print("EDGE STAGE: R07 failed approach, physical retreat and intentional crossing passed")
	# Camera observation and personal gaze remain different.
	_place(home, Edge.REFUGE_APPROACH.get_center())
	home._update_local_camera()
	home._camera.reset_smoothing()
	home._sync_mountain_bridge()
	assert(not home._surfaces.has(Edge.BRIDGE))
	home.set_luna_eyes(false)
	home._sync_mountain_bridge()
	assert(not home._surfaces.has(Edge.BRIDGE))
	home.highland.camera_owned = true
	home.highland.camera_mode = "LOCKED"
	home.highland.camera_lock = Vector2(900, 350)
	home._update_local_camera()
	home._camera.reset_smoothing()
	home._sync_mountain_bridge()
	assert(home._surfaces.has(Edge.BRIDGE) and home._surfaces.has(Edge.R07))
	# The permanent clue exists without Oni, prism, cafe or the main refuge.
	_place(home, Edge.ONI_RECORD)
	assert(home._edge_action() == "Рассмотреть рисунок" and home.interact())
	assert(not home.get_node("Interface/SaveNotice").text.contains("META_WHITE_VOID"))
	var oni = home.entities.get_entity(Island.Visits.ONI_ID)
	# Seed at her ordinary cape stop; the extension must be walked.
	home._place_friend(oni, Island.Visits.CAPE, 0.0)
	home.oni_route_index = Island.Visits.CAPE_INDEX
	assert(oni.set_parameter("speed", 2.5))
	assert(home.world_clock.set_time_of_day(23 * 60))
	assert(await _reach(oni, Island.Visits.EDGE_SPOT, 540), "Oni edge arrival %s index %s" % [oni.position, home.oni_route_index])
	assert(home.entities.get_entity(Island.Visits.ONI_ID) == oni and oni.location_id == Edge.ID)
	_place(home, Island.Visits.EDGE_SPOT + Vector2(0, 28))
	assert(home._edge_action() == "Поговорить с Они" and home.interact())
	assert(home.get_node("Interface/SaveNotice").text.contains("иначе выглядела"))
	var actual_meta: Callable = home.meta_merged
	home.meta_merged = func(): return true
	assert(home.interact() and not home.get_node("Interface/SaveNotice").text.contains("иначе выглядела"))
	home.meta_merged = actual_meta
	assert(not home.social.prism_owned and home.social.meetings.is_empty())
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	oni = home.entities.get_entity(Island.Visits.ONI_ID)
	assert(oni.location_id == Edge.ID and home._oni_edge_near())
	# A daytime return follows the same physical span and leaves the drawing.
	assert(home.world_clock.set_time_of_day(12 * 60))
	assert(await _reach(oni, Island.Visits.CAPE, 540), "Oni cape return %s index %s" % [oni.position, home.oni_route_index])
	_place(home, Edge.ONI_RECORD)
	assert(home._edge_action() == "Рассмотреть рисунок" and home.interact())
	player = home.actor
	print("EDGE STAGE: camera bridge, permanent clue and Oni round trip passed")
	assert(await _walk_cycle_during_world_pause(game))
	assert(home.interact() and home.edge.time_owned)
	assert(await _walk_time_ruin(game))
	player = home.actor
	print("EDGE STAGE: world pause and time ruin passed")
	# The stationary rings work before Luna owns the portable artifact.
	assert(await _send_loose_body_through_rings(game))
	player = home.actor
	_place(home, Edge.PORTAL_A)
	# A grounded body on a different Z plane cannot use the floor portal
	# solely because its projected XY location matches.
	player.motion.elevation = 18.0
	assert(home._edge_action() != "Пройти через стационарный портал")
	player.motion.reset_on_surface(Edge.PORTAL_A, 0.0)
	player._impulse_velocity = Vector2(12, 0)
	assert(home.interact() and player.position.distance_to(Edge.PORTAL_B_EXIT) < 1.0)
	assert(player._impulse_velocity.distance_to(Vector2(0, 12)) < 0.1)
	print("EDGE STAGE: stationary rings and rotated impulse passed")
	assert(await _walk_workshop_launch(game))
	print("EDGE STAGE: workshop redirected launch passed")
	assert(await _send_body_through_portable_pair(game))
	player = home.actor
	assert(home.edge.portal_owned)
	home._move_home_travelers(Edge.ENTRY, Edge.ID)
	assert(home.place_portal(0))
	var fixed: Array = home.edge.portal_a.duplicate()
	var candidate := Edge.FALL_ENTRY + Vector2(45, -14)
	assert(home.highland.camera_mode == "LOCKED" and not home.place_portal(1, candidate))
	assert(home.toggle_camera_lock() and home.place_portal(1, candidate) and home.edge.portal_a == fixed)
	assert(not home.place_portal(1, Edge.ENTRY + Vector2(0, -100)))
	assert(not home.place_portal(1, Edge.ENTRY + Vector2(0, 25)))
	assert(not home.place_portal(1, Edge.D5.get_center()))
	assert(home.edge.portal_b == [candidate.x, candidate.y])
	assert(home.place_portal(1, Edge.FALL_ENTRY))
	assert(game.save_game() and game.load_game())
	assert(home.edge.portal_a == fixed and home.edge.portal_b == [Edge.FALL_ENTRY.x, Edge.FALL_ENTRY.y])
	assert(await _walk_to(home, Vector2(3480, 1138)) and await _walk_to(home, Edge.FALL_ENTRY))
	player = home.actor
	player.motion.elevation = 18.0
	assert(home._edge_action() != "Пройти через переносной портал")
	var entry: Vector2 = player.position
	player.motion.reset_on_surface(entry, 0.0)
	player._impulse_velocity = Vector2(12, 0)
	assert(home.interact() and player.position == entry)
	home._tick_portal_journey(0.8)
	assert(player.position == entry)
	home._tick_portal_journey(0.21)
	assert(player.position.distance_to(Edge.ENTRY) < 1.0)
	assert(player._impulse_velocity.distance_to(Vector2(12, 0)) < 0.1)
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	assert(home.apply_snapshot(snapshot) and home.edge.portal_owned and home.edge.time_owned)
	player = home.actor
	await _portal_fall(game, false)
	await _portal_fall(game, true)
	_portal_fall_without_safe_hub(game)
	player = home.actor
	print("EDGE STAGE: portable portal, save and interrupted falls passed")
	# P04 is voluntary, separate from P01 and administrative exile.
	_place(home, City.MEADOWS_STATION)
	home.world_clock.set_time_of_day(home.WorldClock.NIGHT_MINUTE)
	home.flute_owned = true
	assert(home.perform_music("URULDR") and not game._away)
	_place(home, home._ghost_point())
	assert(home.interact() and game._away and game.outer.current_address == Outer.BLACK_VOID)
	assert(game.outer.actor == player and game.outer.hosted_entry == Outer.GHOST_ENTRY)
	assert(game.save_game())
	assert(game.outer.apply_snapshot(game.outer.make_snapshot()))
	assert(game._return_to_home() and not game._away and home.actor == player)
	await create_timer(0.25).timeout
	game.queue_free()
	await process_frame
	print("Edge: P01, independent P04, restored ruin, D8 redirected launch, portable transit, interrupted M01 and safe return")
	quit()


func _walk_workshop_launch(game) -> bool:
	var home: Island = game.home
	var shelf: Rect2 = Edge.WORKSHOP_SHELF["bounds"]
	var level: float = Edge.WORKSHOP_SHELF["height"]
	var before: Dictionary = home.make_snapshot()
	before["edge"].erase("workshop_aimed")
	assert(home.apply_snapshot(before) and not home.edge.workshop_aimed)
	assert(not home.edge.portal_owned)
	_place(home, Edge.PORTAL_GUN)
	assert(home._edge_action() != "Взять Портал-ган")
	_place(home, Edge.WORKSHOP_CONTROL)
	assert(home._edge_action() == Edge.WORKSHOP_REAIM and home.interact())
	assert(game.save_game() and game.load_game() and home.edge.workshop_aimed)
	var invalid: Dictionary = home.make_snapshot()
	invalid["edge"]["workshop_aimed"] = 1
	assert(not home.apply_snapshot(invalid) and home.edge.workshop_aimed)
	# Entering on foot redirects the exit without granting extra vertical momentum.
	_place(home, Edge.PORTAL_A)
	assert(home.interact() and home.actor.position == Edge.WORKSHOP_LAUNCH)
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 0.0)
	assert(home.interact() and home.actor.position == Edge.PORTAL_A_EXIT)
	assert(await _walk_to(home, Edge.PORTAL_A))
	assert(home.interact() and home.actor.position == Edge.WORKSHOP_LAUNCH)
	var jump_start := Vector2(3360, 1320)
	var upper_point := Vector2(3360, 1270)
	assert(await _walk_to(home, Vector2(3458, 1310)))
	assert(await _walk_to(home, jump_start))
	home.apply_player_input(Vector2.UP, true)
	for frame in 100:
		var offset: Vector2 = upper_point - home.actor.position
		home.apply_player_input(offset.limit_length(3.0) / 3.0)
		await physics_frame
		if home.actor.motion.grounded and home.actor.motion.elevation == Edge.WORKSHOP_DROP["height"]:
			break
	assert(home.actor.motion.grounded and home.actor.motion.elevation == Edge.WORKSHOP_DROP["height"])
	# Walk off the high edge over the inbound mouth. The game supplies the fall.
	for frame in 100:
		var offset: Vector2 = Edge.PORTAL_A - home.actor.position
		home.apply_player_input(offset.limit_length(3.0) / 3.0)
		await physics_frame
		if home.actor.position.x > Edge.WORKSHOP_LAUNCH.x - 3.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.x > Edge.WORKSHOP_LAUNCH.x - 3.0 and home.actor.motion.vertical_speed > 0.0)
	assert(home.actor._impulse_velocity.x > 0.0 and not home.actor.motion.grounded)
	var impulse: Vector2 = home.actor._impulse_velocity
	var upward: float = home.actor.motion.vertical_speed
	assert(game.save_game() and game.load_game() and home.edge.workshop_aimed)
	assert(home.actor._impulse_velocity.is_equal_approx(impulse))
	assert(not home.actor.motion.grounded and is_equal_approx(home.actor.motion.vertical_speed, upward))
	for frame in 115:
		await physics_frame
		if home.actor.motion.grounded:
			break
	assert(home.actor.motion.grounded and home.actor.motion.elevation == level and shelf.has_point(home.actor.position))
	assert(await _walk_to(home, Edge.PORTAL_GUN))
	assert(home.interact() and home.edge.portal_owned)
	assert(home._edge_action() != "Взять Портал-ган")
	# The shelf also has an ordinary safe drop to the same workshop.
	home.apply_player_input(Vector2.DOWN)
	for frame in 80:
		await physics_frame
		if home.actor.motion.grounded and home.actor.motion.elevation == 0.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 0.0 and Edge.D8.has_point(home.actor.position))
	assert(await _walk_to(home, Edge.WORKSHOP_CONTROL))
	assert(home._edge_action() == Edge.WORKSHOP_RESET and home.interact())
	assert(not home.edge.workshop_aimed and home.edge.portal_owned)
	assert(game.save_game() and game.load_game() and home.edge.portal_owned)
	return true


func _send_body_through_portable_pair(game) -> bool:
	var home: Island = game.home
	var initial: Dictionary = home.make_snapshot()
	var source := Edge.FALL_ENTRY
	var destination := Edge.DESK
	home._move_home_travelers(destination, Edge.SERVICE)
	assert(home.place_portal(1))
	home._move_home_travelers(source, Edge.ID)
	assert(home.place_portal(0))
	home.edge.portal_settings[1]["scale"] = 1.25
	var shell := home.entities.get_entity(Island.Life.SHELL_ID) as Island.EntityBody
	var original_size := shell.body_size
	var blocker := home.entities.get_entity(Island.Life.STONE_ID) as Island.EntityBody
	home._place_friend(blocker, destination, 0.0)
	var start := source - Vector2(33, 0)
	var caster := source - Vector2(75, 0)
	home._move_home_travelers(caster, Edge.ID)
	home._place_friend(shell, start, 0.0)
	shell._impulse_velocity = Vector2.ZERO
	assert(home.select_wand_spell(3) and home.cast_wand_spell(shell.position))
	for frame in 65:
		await physics_frame
	assert(shell.position.x > start.x + 16.0 and shell.location_id == Edge.ID and shell.body_size == original_size)
	assert(home.actor.position == caster and home.entities.get_entity(Island.Life.SHELL_ID) == shell)
	home._place_friend(blocker, destination + Vector2(45, 0), 0.0)
	home._place_friend(shell, start, 0.0)
	shell._impulse_velocity = Vector2.ZERO
	assert(home.cast_wand_spell(shell.position))
	for frame in 50:
		await physics_frame
		if shell.location_id == Edge.SERVICE:
			break
	assert(shell.location_id == Edge.SERVICE and shell.position.distance_to(destination) < 10.0)
	assert(shell._impulse_velocity.x > 0.0 and home.actor.position == caster)
	assert(game.save_game() and game.load_game())
	shell = home.entities.get_entity(Island.Life.SHELL_ID) as Island.EntityBody
	assert(shell.location_id == Edge.SERVICE and shell._impulse_velocity.x > 0.0)
	assert(is_equal_approx(shell.body_size, original_size * 1.25))
	for frame in 65:
		if home.wand_magic.cooldowns[3] <= 0.0:
			break
		await physics_frame
	caster = destination + Vector2(70, 0)
	home._move_home_travelers(caster, Edge.SERVICE)
	home._place_friend(shell, destination + Vector2(30, 0), 0.0)
	shell._impulse_velocity = Vector2.ZERO
	assert(home.select_wand_spell(3) and home.cast_wand_spell(shell.position))
	for frame in 50:
		await physics_frame
		if shell.location_id == Edge.ID:
			break
	assert(shell.position.distance_to(source) < 10.0 and shell.location_id == Edge.ID)
	assert(shell._impulse_velocity.x < 0.0 and home.actor.position == caster and is_equal_approx(shell.body_size, original_size))
	assert(home.apply_snapshot(initial))
	return true


func _send_loose_body_through_rings(game) -> bool:
	var home: Island = game.home
	var shell_id := Island.Life.SHELL_ID
	var shell := home.entities.get_entity(shell_id) as Island.EntityBody
	assert(shell != null and not home.edge.portal_owned)
	var initial: Dictionary = home.make_snapshot()
	var before_count := home.entities.count_live()
	var west := Edge.PORTAL_A - Vector2(30, 0)
	# An occupied exit rejects the loose body even though the entrance is open.
	home._move_home_travelers(Edge.PORTAL_B_EXIT, Edge.ID)
	home._place_friend(shell, west, 0.0)
	shell._impulse_velocity = Vector2.ZERO
	assert(shell.apply_impulse(Vector2(40, 0)))
	for frame in 30:
		await physics_frame
	assert(shell.position.x > west.x + 14.0 and shell.position.x < 3480.0)
	assert(home.actor.position == Edge.PORTAL_B_EXIT)
	# With the exit clear, use the ordinary wand's Wind to send the same shell.
	var caster_east := Edge.PORTAL_A + Vector2(65, 0)
	home._move_home_travelers(caster_east, Edge.ID)
	home._place_friend(shell, Edge.PORTAL_A + Vector2(30, 0), 0.0)
	shell._impulse_velocity = Vector2.ZERO
	assert(home.select_wand_spell(3) and home.cast_wand_spell(shell.position))
	for frame in 45:
		await physics_frame
		if shell.position.x > 3480.0:
			break
	assert(absf(shell.position.x - Edge.PORTAL_B_EXIT.x) < 1.0)
	assert(shell._impulse_velocity.y < 0.0 and absf(shell._impulse_velocity.x) < 1.0)
	assert(home.entities.get_entity(shell_id) == shell and home.entities.count_live() == before_count)
	assert(game.save_game() and game.load_game())
	shell = home.entities.get_entity(shell_id) as Island.EntityBody
	assert(shell.position.x > 3480.0 and not home.edge.portal_owned)
	for frame in 80:
		if home.wand_magic.cooldowns[3] <= 0.0:
			break
		await physics_frame
	var caster_west := Edge.PORTAL_B - Vector2(65, 0)
	home._move_home_travelers(caster_west, Edge.ID)
	home._place_friend(shell, Edge.PORTAL_B - Vector2(30, 0), 0.0)
	shell._impulse_velocity = Vector2.ZERO
	assert(home.select_wand_spell(3) and home.cast_wand_spell(shell.position))
	for frame in 45:
		await physics_frame
		if shell.position.x < 3480.0:
			break
	assert(absf(shell.position.x - Edge.PORTAL_A_EXIT.x) < 1.0, str(shell.position))
	assert(shell._impulse_velocity.y < 0.0 and absf(shell._impulse_velocity.x) < 1.0)
	assert(home.actor.position == caster_west)
	assert(home.apply_snapshot(initial))
	return true


func _walk_cycle_during_world_pause(game: Node) -> bool:
	var home := game.home as Island
	var north := Vector2(3710, 1285)
	var span: Vector2 = Edge.CYCLE_SPAN["bounds"].get_center()
	_place(home, north)
	home.edge.elapsed = Edge.INTACT_SECONDS - 2.0
	home._tick_edge(0.0)
	assert(await _walk_to(home, span))
	assert(game.save_game() and game.load_game() and home.actor.motion.grounded)
	var incompatible: Dictionary = home.make_snapshot()
	incompatible["edge"]["elapsed"] = Edge.INTACT_SECONDS + 1.0
	assert(not home.apply_snapshot(incompatible), "D4: a collapsed floor cannot load a grounded body on the span")
	assert(home._surfaces.has(Edge.CYCLE_SPAN) and home.actor.motion.grounded)
	assert(home.actor.position.distance_to(span) < 4.0)
	# A world pause preserves the actual phase, while Luna can free her own
	# movement with the common pause law. The local spell remains separate.
	var pause: Node = game.system_pause
	pause.keyboard = false
	assert(pause.begin(pause.EDITOR, home, home.actor))
	for press in pause.BREAKOUT_ATTEMPTS:
		assert(pause.resist(Vector2.DOWN))
	var phase: float = home.edge.elapsed
	assert(await _walk_to(home, Edge.DESK))
	assert(home.edge.elapsed == phase and home._surfaces.has(Edge.CYCLE_SPAN))
	pause.finish()
	for frame in 150:
		if not home._surfaces.has(Edge.CYCLE_SPAN):
			break
		await physics_frame
	assert(not home._surfaces.has(Edge.CYCLE_SPAN))
	assert(game.save_game() and game.load_game())
	assert(not home._surfaces.has(Edge.CYCLE_SPAN) and home.actor.motion.grounded)
	assert(home.actor.recoveries == 0)
	assert(pause.begin(pause.EDITOR, home, home.actor))
	for press in pause.BREAKOUT_ATTEMPTS:
		assert(pause.resist(Vector2.UP))
	phase = home.edge.elapsed
	for frame in 100:
		if home.actor.recoveries > 0:
			break
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.edge.elapsed == phase and not home._surfaces.has(Edge.CYCLE_SPAN))
	assert(home.actor.recoveries == 1 and Edge.D4_DESK.has_point(home.actor.position))
	pause.finish()
	return home._edge_action() == "Взять Кнопку времени" and not home.edge.time_owned


func _walk_r07(home: Island) -> bool:
	# A wrong first step must stop at a real lower shelf on the coast.
	assert(not home.highland.camera_owned)
	assert(await _walk_to(home, Vector2(3046, 1085)), "R07 lower landing at %s, Z=%s" % [home.actor.position, home.actor.motion.elevation])
	assert(is_equal_approx(home.actor.motion.elevation, -24.0))
	assert(home.actor.location_id == Island.Coast.LOCATION_ID and home.actor.recoveries == 0)
	for point in [Vector2(3028, 1115), Vector2(2997, 1115), Vector2(2967, 1115), Edge.COAST_RETURN]:
		assert(await _walk_to(home, point), "R07 shore retreat at %s, Z=%s" % [home.actor.position, home.actor.motion.elevation])
	assert(is_zero_approx(home.actor.motion.elevation) and home.actor.recoveries == 0)

	# Take the real Camera, hold the familiar coast in view, then leave that frame.
	_place(home, Island.Mountain.CAMERA_POINT)
	assert(home.interact() and home.highland.camera_owned)
	_place(home, Island.Coast.ENTRY)
	assert(home.toggle_camera_lock())
	for point in [Vector2(2440, 805), Island.Coast.BEACH_ENTRY, Vector2(2750, 940),
			Vector2(2770, 1040), Edge.COAST_RETURN, Vector2(3028, 1085)]:
		assert(await _walk_to(home, point), "R07 crossing at %s" % home.actor.position)
	assert(home._surfaces.has(Edge.R07) and is_zero_approx(home.actor.motion.elevation))
	# A schema-21 profile assigned this near part of the bridge to the Edge.
	var old: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	old["address_schema"] = 21
	for entry in old["entities"]:
		if entry["id"] == Island.ENTITY_ID:
			entry["location_id"] = Edge.ID
	assert(home.apply_snapshot(old) and home.actor.location_id == Island.Coast.LOCATION_ID)
	assert(await _walk_to(home, Vector2(3216, 1085)) and home.actor.location_id == Edge.ID)
	assert(await _walk_to(home, Edge.RETURN) and home.interact())
	assert(home.actor.location_id == Island.Coast.LOCATION_ID and home.actor.recoveries == 0)
	assert(home.return_to_luna())
	return true


func _walk_to(home: Island, point: Vector2) -> bool:
	for frame in 180:
		var offset: Vector2 = point - home.actor.position
		if offset.length() <= 4.0:
			break
		home.apply_player_input(offset.normalized())
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return home.actor.position.distance_to(point) <= 4.0 and home.actor.motion.grounded


func _reach(body: Node, point: Vector2, ticks: int) -> bool:
	for tick in ticks:
		if body.motion.grounded and body.position.distance_to(point) < 4.0:
			return true
		await physics_frame
	return false


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func _portal_fall(game, has_flute: bool) -> void:
	var home = game.home
	var origin := Edge.ENTRY
	_place(home, Edge.FALL_ENTRY)
	assert(home.place_portal(1))
	_place(home, origin)
	assert(home.place_portal(0))
	home.flute_owned = has_flute
	assert(not home.perform_music("UUDDLRLL"))
	home.keyboard = true
	assert(home.interact())
	_key(KEY_DELETE)
	assert(home.edge.portal_a.is_empty() and home.edge.portal_b.is_empty())
	var stage = home._portal_journey
	assert(stage.stage == Island.PortalJourney.Stage.DISCONNECTED)
	var start_time: float = game.journal.active_seconds
	await process_frame
	await process_frame
	assert(game.journal.active_seconds > start_time and home.get_node("Interface").visible)
	home._tick_portal_journey(6.0)
	assert(stage.stage == Island.PortalJourney.Stage.FALL and stage.singing == not has_flute)
	assert(not home.get_node("Interface").visible)
	# A saved interrupted route restarts safely at the real entry, with both
	# endpoints still removed. It never loads an inescapable fall.
	assert(game.save_game() and game.load_game())
	assert(home.actor.position.is_equal_approx(origin) and home.get_node("Interface").visible)
	assert(stage.stage == Island.PortalJourney.Stage.IDLE)
	assert(home.edge.portal_a.is_empty() and home.edge.portal_b.is_empty())
	assert(home.place_portal(0))
	_place(home, Edge.FALL_ENTRY)
	assert(home.place_portal(1))
	_place(home, origin)
	assert(home.interact())
	_key(KEY_DELETE)
	home._tick_portal_journey(6.0)
	home._tick_portal_journey(75.0)
	for key in [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT]:
		_key(key)
	assert(home.actor.location_id == Island.MusicPavilion.ID and home.flute_owned == has_flute)
	assert(home.get_node("Interface").visible and not game.white_discovered and not game.meta.merged)
	_place(home, Island.MusicPavilion.EXIT)
	assert(home.interact() and home.actor.position.is_equal_approx(origin))
	home.keyboard = false


func _portal_fall_without_safe_hub(game) -> void:
	var home = game.home
	var origin := Edge.ENTRY
	_place(home, Edge.FALL_ENTRY)
	assert(home.place_portal(1))
	_place(home, origin)
	assert(home.place_portal(0))
	var spare := origin + Vector2(0, 40)
	var blocker = home.spawn_entity({"id": "TEST_PORTAL_ORIGIN_STONE", "category": "prop",
		"label": "Камень", "material": "STONE"}, spare, 0.0)
	assert(blocker != null)
	home.keyboard = true
	assert(home.interact())
	_key(KEY_DELETE)
	# While Luna is absent, a real body takes her old place. Temporarily
	# remove the hub's safe deck from the landing query: no candidate can
	# be accepted. This fixture is restored before the next physics frame.
	blocker.position = origin
	blocker.motion.reset_on_surface(origin, 0.0)
	var deck_index := -1
	for index in home._decks.size():
		if home._decks[index]["bounds"] == Island.MusicPavilion.ROOM:
			deck_index = index
			break
	assert(deck_index >= 0)
	var deck: Dictionary = home._decks[deck_index]
	home._decks.remove_at(deck_index)
	assert(not home._ordinary_arrival_is_safe(Island.MusicPavilion.ID, Island.MusicPavilion.CENTER))
	home._tick_portal_journey(6.0)
	home._tick_portal_journey(75.0)
	for key in [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT]:
		_key(key)
	home._decks.insert(deck_index, deck)
	assert(home._portal_journey.stage == Island.PortalJourney.Stage.IDLE)
	assert(home.actor.visible and home.actor.accepts_player_input() and home.get_node("Interface").visible)
	assert(home.actor.location_id == Edge.ID and home._phase_scene(home.actor.position) == home._phase_scene(origin))
	assert(home.actor.position.distance_to(origin) <= 64.01 and home.actor.position.distance_to(origin) >= home.actor.foot_radius() + blocker.foot_radius())
	assert(blocker.position == origin and home.edge.portal_a.is_empty() and home.edge.portal_b.is_empty())
	assert(not game.white_discovered and not game.meta.merged)
	assert(game.save_game() and game.load_game())
	assert(home._portal_journey.stage == Island.PortalJourney.Stage.IDLE and home.edge.portal_a.is_empty() and home.edge.portal_b.is_empty())
	home.keyboard = false


func _walk_time_ruin(game) -> bool:
	var home = game.home
	var ruin = home._time_ruin
	var threshold := Vector2(1970, 1427)
	_place(home, threshold)
	await physics_frame
	await physics_frame
	assert(not ruin.standing and not home.actor.motion._has_support(ruin.RECORD, 0.0, home._decks, true))
	home.hourglass_owned = true
	assert(home.cycle_hourglass() and not ruin.standing)
	home.cycle_hourglass()
	home.cycle_hourglass()
	assert(home.rewind_local_time() and ruin.standing)
	assert(home.actor.position.is_equal_approx(threshold) and home.edge.time_owned)
	assert(home.actor.motion._has_support(ruin.RECORD, 0.0, home._decks, true))
	assert(not home.actor.fits_walls_at(Vector2(2007, 1388), 0.0, 10.0))
	for frame in 130:
		if home.actor.position.x > 2040.0:
			break
		home.apply_player_input(Vector2.RIGHT)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.x > 2040.0 and home.actor.motion.grounded)
	assert(home._highland_action() == "Рассмотреть каменную запись")
	assert(home.interact() and not home.get_node("Interface/SaveNotice").text.contains("↓"))
	for site: String in home.Social.ONI_SITES:
		home.social.observe_with_oni(site)
	home.social.prism_owned = true
	home.set_luna_eyes(true)
	assert(home.toggle_prism() and home.interact())
	assert(home.get_node("Interface/SaveNotice").text == home.Music.arrows(home.Music.PHRASES["M07"]))
	assert(game.save_game() and game.load_game() and ruin.standing)
	var invalid: Dictionary = home.make_snapshot()
	invalid["time_ruin_restored"] = false
	assert(not home.apply_snapshot(invalid) and ruin.standing)
	return true
