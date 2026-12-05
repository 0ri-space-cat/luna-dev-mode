extends SceneTree

const Start = preload("res://scenes/skeleton/start_island.tscn")
const Valley = preload("res://scripts/skeleton/valley_dry_layout.gd")
const Coast = preload("res://scripts/skeleton/coast_layout.gd")
const CoastExtra = preload("res://scripts/skeleton/coast_observation_layout.gd")
const Under = preload("res://scripts/skeleton/coast_underside_2d.gd")
const Meadows = preload("res://scripts/skeleton/meadows_layout.gd")
const Clock = preload("res://scripts/runtime2d/world_clock_2d.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 3.0
	var scene = Start.instantiate()
	scene.keyboard = false
	scene.observation_fixture = true
	scene.ancient_console_enabled = true
	root.add_child(scene)
	await physics_frame
	scene.actor.position = Vector2(2140, 120)
	scene.actor.motion.reset_on_surface(scene.actor.position, 0.0)
	await physics_frame
	# A real optional invisible support at the cascade, with a dry landing.
	var bridge_path := [Vector2(2140, 220), Vector2(2140, 285),
		Vector2(2240, 285), Vector2(2300, 285), Vector2(2380, 285)]
	for point in bridge_path:
		assert(await _walk_to(scene, point), "bridge approach %s" % point)
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
	assert(scene.actor.location_id == Valley.LOCATION_ID)
	var bridge_count := 0
	for surface in scene.actor.surfaces:
		if surface.get("feature_id") == Valley.RAIN_BRIDGE_ID:
			bridge_count += 1
			assert(not surface.get("safe", true))
	assert(bridge_count == 1)
	bridge_path.reverse()
	for point in bridge_path:
		assert(await _walk_to(scene, point), "bridge retreat %s" % point)
		assert(scene.actor.recoveries == 0)
	# W3 is an ordinary dry site, reachable from W1 at any phase.
	for point in [Vector2(2130, 305), Vector2(2130, 351),
			Vector2(2055, 351), Vector2(2005, 351), Valley.W3_VIEW]:
		assert(await _walk_to(scene, point), "tower shore %s" % point)
	assert(scene.actor.location_id == Valley.LOCATION_ID)
	for point in [Vector2(2005, 351), Vector2(2130, 351), Vector2(2240, 351),
			Vector2(2240, 465), Vector2(2240, 600)]:
		assert(await _walk_to(scene, point), "river path %s" % point)
		assert(scene.actor.recoveries == 0)
	# A previous schema-3 save on the overlapping old road is migrated
	# in place: same point, anchor and identity, only the valid address.
	var legacy: Dictionary = scene.make_snapshot()
	legacy["address_schema"] = 3
	for entry in legacy["entities"]:
		if entry["id"] == scene.ENTITY_ID:
			entry["location_id"] = Meadows.LOCATION_ID
	assert(scene.apply_snapshot(legacy))
	assert(scene.actor.location_id == Valley.LOCATION_ID)
	assert(scene.actor.position.distance_to(Vector2(2240, 600)) < 3.0)
	var shore_path := [Vector2(2240, 755), Coast.ENTRY, Vector2(2440, 805), Coast.BEACH_ENTRY]
	for point in shore_path:
		assert(await _walk_to(scene, point), "coast approach %s" % point)
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
	assert(scene.actor.location_id == Coast.LOCATION_ID)
	var saved: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(saved))
	assert(scene.actor.location_id == Coast.LOCATION_ID)
	assert(scene.actor.position.distance_to(Coast.BEACH_ENTRY) < 3.0)
	assert(scene.actor.motion._has_support(Vector2(2600, 990), Coast.SEA_BED, scene.actor.surfaces, false))
	assert(not scene.actor.motion._has_support(Vector2(2600, 990), 0.0, scene.actor.surfaces, false))
	# Ordinary K2 access and phase puzzle: the external path is always open.
	for point in [Vector2(2620, 795), Vector2(2620, 740), Coast.HOUSE_OUTSIDE]:
		assert(await _walk_to(scene, point), "house veranda %s" % point)
	assert(scene.world_clock.set_time_of_day(Clock.START_MINUTE))
	assert(scene.coast_house_phase == Clock.Phase.EVENING)
	assert(not scene.interact())
	assert(scene.actor.location_id == Coast.LOCATION_ID)
	assert(await _walk_to(scene, Coast.WINDOW_NOTE))
	var note_world_time: int = scene.world_clock.phase()
	assert(scene._coast_house_action() == "Прочитать записку у окна" and scene.interact())
	assert(scene.get_node("Interface/SaveNotice").text.contains("за левым окном"))
	assert(not scene.hourglass_owned and scene.coast_house_phase == Clock.Phase.EVENING)
	assert(scene.world_clock.phase() == note_world_time)
	assert(await _walk_to(scene, Coast.DIAL_OUTSIDE))
	for step in range(3):
		assert(scene.interact())
	assert(scene.coast_house_phase == Clock.Phase.DAY and scene.world_clock.phase() == Clock.Phase.DAY)
	assert(await _walk_to(scene, Coast.HOUSE_OUTSIDE))
	assert(scene.interact() and scene.actor.location_id == Coast.HOUSE_ID)
	assert(await _walk_to(scene, Coast.DIAL_INSIDE))
	assert(scene.interact() and scene.coast_house_phase == Clock.Phase.EVENING)
	assert(scene.world_clock.phase() == Clock.Phase.DAY)
	var house_save: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(house_save) and scene.actor.location_id == Coast.HOUSE_ID)
	assert(scene.coast_house_phase == Clock.Phase.EVENING)
	var bad_phase := house_save.duplicate(true)
	bad_phase["coast_house_phase"] = 9
	assert(not scene.apply_snapshot(bad_phase) and scene.coast_house_phase == Clock.Phase.EVENING)
	assert(await _walk_to(scene, Coast.HOUSE_INSIDE))
	assert(scene.interact() and scene.actor.location_id == Coast.LOCATION_ID)
	assert(not scene.interact())
	assert(scene.world_clock.set_time_of_day(Clock.EVENING_MINUTE))
	assert(scene.interact() and scene.actor.location_id == Coast.HOUSE_ID)
	assert(await _walk_to(scene, scene.Life.HOURGLASS_POINT))
	assert(scene.interact() and scene.hourglass_owned)
	assert(scene.cycle_hourglass() and scene.world_clock.mode == Clock.FAST)
	assert(scene.cycle_hourglass() and scene.world_clock.mode == Clock.SLOW)
	assert(scene.cycle_hourglass() and scene.world_clock.mode == Clock.NORMAL)
	var hourglass_save: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(hourglass_save) and scene.hourglass_owned)
	assert(not scene._take_hourglass())
	assert(await _walk_to(scene, Coast.HOUSE_INSIDE))
	assert(scene.interact() and scene.actor.location_id == Coast.LOCATION_ID)
	# No gated exit or change to outside world time. Return via the ordinary loop.
	for point in [Vector2(2620, 740), Vector2(2620, 795), Coast.BEACH_ENTRY]:
		assert(await _walk_to(scene, point))
	# K1 foam bridge is solid at every phase, without a recovery anchor.
	for point in [Vector2(2520, 930), Vector2(2520, 975), Coast.FOAM_VIEW,
			Vector2(2520, 975), Vector2(2520, 930), Coast.BEACH_ENTRY]:
		assert(await _walk_to(scene, point), "foam bridge %s" % point)
		assert(scene.actor.recoveries == 0)
	assert(not scene.actor.motion._has_support(Vector2(2520, 975), 0.0, scene.actor.surfaces, true))
	scene.coast_underside._foam_time = Under.FOAM_DURATION + 0.1
	assert(scene.coast_underside.foam_alpha() == 0.0)
	assert(await _walk_to(scene, Vector2(2520, 970)))
	assert(scene.actor.motion.grounded and scene.coast_underside.foam_alpha() == 0.0)
	assert(await _walk_to(scene, Coast.BEACH_ENTRY))
	# K6 is independent of the grotto and the deeper R07 route.
	for point in [Vector2(2750, 940), Vector2(2770, 1040), Coast.CAPE_VIEW,
			Vector2(2770, 1040), Vector2(2750, 940), Coast.BEACH_ENTRY]:
		assert(await _walk_to(scene, point), "headland %s" % point)
		assert(scene.actor.location_id == Coast.LOCATION_ID and scene.actor.recoveries == 0)
	# K3 -> K5 uses the real same corridor at low tide, not a scripted door.
	assert(scene.world_clock.set_time_of_day(Clock.MORNING_MINUTE))
	assert(is_zero_approx(scene._coast_tide.surface))
	for point in [Vector2(2740, 880), Vector2(2810, 880), Coast.GROTTO_ENTRY]:
		assert(await _walk_to(scene, point), "low-tide grotto %s" % point)
	assert(scene.actor.location_id == Coast.GROTTO_ID)
	assert(await _walk_to(scene, Vector2(3010, 895)))
	scene.crystal_observer.facing = Vector2.RIGHT
	scene._sync_crystal_observation()
	assert(not scene._surfaces.has(CoastExtra.BRIDGE))
	scene.set_luna_eyes(false)
	assert(scene._surfaces.has(CoastExtra.BRIDGE))
	assert(await _walk_to(scene, CoastExtra.VIEW))
	assert(await _walk_to(scene, Vector2(3010, 895)))
	scene.set_luna_eyes(true)
	assert(await _walk_to(scene, Coast.GROTTO_ENTRY))
	# High tide floods the actual walking surface; the inner room stays dry.
	assert(scene.world_clock.set_time_of_day(Clock.START_MINUTE + 60))
	assert(scene._coast_tide.submerged_fraction(Vector2(2810, 880), 0.0, scene.actor.body_height()) > 0.9)
	assert(scene.actor._is_dry(Coast.GROTTO_ENTRY, 0.0))
	var crab_id: String = scene.QuietRegions.GROTTO_CRAB
	var cave_crab = scene.get_natural_fauna(crab_id)
	assert(cave_crab != null and cave_crab.location_id == Coast.GROTTO_ID)
	assert(cave_crab.motion.grounded and cave_crab._current_water() == null)
	var grotto_save: Dictionary = scene.make_snapshot()
	var old_grotto: Dictionary = grotto_save.duplicate(true)
	old_grotto["quiet_regions_layout"] = 7
	old_grotto["entities"] = old_grotto["entities"].filter(func(state): return state["id"] != crab_id)
	assert(scene.apply_snapshot(JSON.parse_string(JSON.stringify(old_grotto))))
	assert(scene.get_natural_fauna(crab_id).location_id == Coast.GROTTO_ID)
	assert(scene.actor.location_id == Coast.GROTTO_ID)
	assert(scene.apply_snapshot(grotto_save) and scene.actor.location_id == Coast.GROTTO_ID)
	assert(scene._coast_tide.surface == 30.0)
	# Natural treads rise above the mouth, ending with a one-way ordinary drop.
	for point in [Vector2(2980, 875), Vector2(2980, 820), Vector2(2980, 765),
			Vector2(2980, 710), Vector2(2860, 710), Vector2(2730, 710)]:
		assert(await _walk_to(scene, point), "upper grotto escape %s" % point)
		assert(scene.actor.recoveries == 0)
	assert(scene.actor.location_id == Coast.LOCATION_ID and is_zero_approx(scene.actor.motion.elevation))
	for point in [Vector2(2750, 825), Coast.BEACH_ENTRY]:
		assert(await _walk_to(scene, point))
	shore_path.reverse()
	for point in shore_path:
		assert(await _walk_to(scene, point), "coast retreat %s" % point)
	assert(await _walk_to(scene, Vector2(2240, 600)))
	assert(await _walk_to(scene, Vector2(2240, 425)))
	assert(scene.actor.location_id == Valley.LOCATION_ID and scene.actor.recoveries == 0)
	# Additional independent friend and music contracts, without discovery gates.
	var ledger = scene.Social.new()
	assert(ledger.observe_with_oni("K6"))
	assert(not ledger.observe_with_oni("K6") and ledger.meetings.size() == 1)
	assert(ledger.observe_with_oni("W1") and ledger.meetings.size() == 1)
	assert(ledger.complete("MIA") and ledger.complete("LEIA") and not ledger.can_gather())
	assert(ledger.invite("ONI") and ledger.invite("MIA") and ledger.invite("LEIA"))
	assert(not ledger.can_gather())
	ledger.prism_owned = true
	var restored = scene.Social.new()
	assert(restored.restore(ledger.snapshot()) and restored.prism_owned)
	assert(scene.Music.resolve("RDRUL") == "M06" and scene.Music.resolve("URULDR") == "M02")
	assert(scene.Music.resolve("RDRU").is_empty())
	assert(not scene.perform_music("RDRUL"))
	scene.actor.position = scene.Visits.FLUTE
	scene.actor.motion.reset_on_surface(scene.actor.position, 0.0)
	assert(not scene._take_flute())
	scene.actor.motion.reset_on_surface(scene.actor.position, scene.SecretFinds.FLUTE_HEIGHT)
	assert(scene._take_flute() and not scene._take_flute())
	assert(scene.perform_music("LDLURD") and scene.actor.body_size == 0.5)
	assert(scene.perform_music("RURDLU") and scene.actor.body_size == 1.0)
	assert(scene.perform_music("RDRUL"))
	assert(scene.actor.location_id == Coast.LOCATION_ID and scene.actor.motion.elevation == 18.0)
	assert(scene.actor.motion._has_support(scene.actor.position, 18.0, scene._decks, true))
	var music_save: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(music_save) and scene.flute_owned and scene.actor.motion.elevation == 18.0)
	assert(await _m06_shelf_and_note(scene))
	# RE23: the ordinary current moves the real shell, then the existing
	# crab reacts on dry ground. Test setup only positions the bodies.
	scene._place_friend(scene.actor, scene.SPAWN, 0.0)
	assert(scene.world_clock.set_time_of_day(Clock.MORNING_MINUTE))
	var shell = scene.entities.get_entity(scene.Life.SHELL_ID)
	var crab = scene.entities.get_entity(scene.Life.CRAB_ID)
	assert(shell != null and crab != null)
	scene._place_friend(shell, scene.Life.SHELL_START + Vector2(0, -8), 0.0)
	var shell_start: Vector2 = shell.position
	scene._place_friend(crab, Vector2(2630, 882), 0.0)
	assert(crab.set_parameter("behavior_mode", "WANDER"))
	assert(crab.set_parameter("ai_enabled", false))
	var crab_start: Vector2 = crab.position
	var count_before: int = scene.entities.list_ids().size()
	var social_before: Dictionary = scene.social.snapshot()
	scene._tick_coastal_shell_interest()
	assert(not crab.autonomous_destination.is_finite())
	assert(scene.world_clock.set_time_of_day(Clock.START_MINUTE + 60))
	for tick in 160:
		if shell.position.x > shell_start.x + 20.0:
			break
		await physics_frame
	assert(shell.position.x > shell_start.x + 20.0, "RE23 real tide: %s" % shell.position)
	assert(crab.position.distance_to(crab_start) < 1.0)
	assert(crab.set_parameter("ai_enabled", true))
	assert(crab.set_parameter("speed", 1.5))
	scene._tick_coastal_shell_interest()
	assert(crab.autonomous_destination.is_finite())
	for tick in 120:
		if crab.position.distance_to(crab_start) > 22.0:
			break
		await physics_frame
	assert(crab.position.distance_to(crab_start) > 22.0 and crab.motion.grounded and crab._is_dry(crab.position, 0.0))
	assert(scene.entities.get_entity(scene.Life.CRAB_ID) == crab and scene.entities.get_entity(scene.Life.SHELL_ID) == shell)
	assert(scene.entities.list_ids().size() == count_before and scene.social.snapshot() == social_before)
	assert(crab.set_parameter("behavior_mode", "IDLE"))
	scene._tick_coastal_shell_interest()
	assert(not crab.autonomous_destination.is_finite())
	var shore_save: Dictionary = JSON.parse_string(JSON.stringify(scene.make_snapshot()))
	var saved_shell: Vector2 = shell.position
	var saved_crab: Vector2 = crab.position
	assert(scene.apply_snapshot(shore_save))
	shell = scene.entities.get_entity(scene.Life.SHELL_ID)
	crab = scene.entities.get_entity(scene.Life.CRAB_ID)
	assert(shell.position.distance_to(saved_shell) < 1.0 and crab.position.distance_to(saved_crab) < 1.0)
	assert(crab.get_parameter("behavior_mode") == "IDLE")
	assert(crab.set_parameter("behavior_mode", "WANDER"))
	scene._place_friend(shell, Vector2(2520, 890), 0.0)
	scene._tick_coastal_shell_interest()
	assert(not crab.autonomous_destination.is_finite())
	# RE19: low-tide stranded shell, a different persistent animal reacts.
	assert(scene.world_clock.set_time_of_day(Clock.MORNING_MINUTE))
	scene._place_friend(shell, Vector2(2720, 828), 0.0)
	var turtle = scene.entities.get_entity(scene.Life.TURTLE_ID)
	scene._place_friend(turtle, Vector2(2690, 925), 0.0)
	assert(turtle.set_parameter("behavior_mode", "WANDER"))
	assert(turtle.set_parameter("speed", 1.5))
	scene._tick_coastal_turtle_interest()
	assert(turtle.autonomous_destination.is_finite())
	var turtle_start: Vector2 = turtle.position
	for tick in 100:
		if turtle.position.distance_to(turtle_start) > 16.0:
			break
		await physics_frame
	assert(turtle.position.distance_to(turtle_start) > 16.0 and turtle.motion.grounded)
	assert(scene.entities.get_entity(scene.Life.TURTLE_ID) == turtle and scene.entities.list_ids().size() == count_before)
	assert(turtle.set_parameter("ai_enabled", false))
	scene._tick_coastal_turtle_interest()
	assert(not turtle.autonomous_destination.is_finite())
	scene._place_friend(shell, Vector2(2520, 890), 0.0)
	assert(turtle.set_parameter("ai_enabled", true))
	scene._tick_coastal_turtle_interest()
	assert(not turtle.autonomous_destination.is_finite())
	assert(await _cliff_visit(scene))
	assert(await _r07_visit(scene))
	scene.queue_free()
	await process_frame
	print("Coast: tides, two-field cliff, hidden door, dry return, physical shells, foam support and independent R07 passed")
	quit()


func _cliff_visit(scene: Node) -> bool:
	var shore := Vector2(2874, 1126)
	var site := scene.coast_underside as Under
	scene._move_home_travelers(shore, Coast.LOCATION_ID)
	var old: Dictionary = scene.make_snapshot()
	old["coastal_life_layout"] = 1
	old["entities"] = old["entities"].filter(func(entry): return entry["id"] != Under.SHELL_ID)
	assert(scene.apply_snapshot(old))
	assert(not site.open and site.action().is_empty())
	assert(scene.entities.get_entity(Under.SHELL_ID) != null)
	scene.apply_player_input(Vector2.DOWN)
	for frame in 20:
		await physics_frame
	scene.apply_player_input(Vector2.ZERO)
	assert(scene.actor.position.y < Under.CLIFF_SEAM["bounds"].position.y)
	assert(scene._entity_location(scene.actor.position) == Coast.LOCATION_ID)

	# The grounded duplicate covers the cliff, while Luna herself is outside.
	scene._move_home_travelers(Vector2(2620, 850), Coast.LOCATION_ID)
	assert(scene.wand_pair.duplicate_in_water(Vector2(2960, 1080), Coast.LOCATION_ID))
	scene.wand_magic.sync_pair(scene.wand_pair.retained, true)
	scene.wand_pair.duplicate.radius = 80.0
	assert(scene.drop_held_wand())
	scene._move_home_travelers(shore, Coast.LOCATION_ID)
	await physics_frame
	assert(scene.wand_pair.outside_all_on_plane(shore) and not site.open)
	scene.wand_pair.duplicate.radius = 50.0
	await process_frame
	assert(site.open and await _walk_to(scene, Under.OUTSIDE_POINTS[0]))
	assert(scene.interact() and Under.INSIDE.has_point(scene.actor.position))
	assert(scene.actor.location_id == Coast.LOCATION_ID)

	assert(scene.world_clock.set_time_of_day(Clock.MORNING_MINUTE))
	var shell = scene.entities.get_entity(Under.SHELL_ID)
	assert(shell.visible and scene._coast_wash.surface == 0.0)
	scene._place_friend(shell, Under.SHELL_START, 0.0)
	assert(scene.world_clock.set_time_of_day(Clock.NIGHT_MINUTE))
	for frame in 65:
		await physics_frame
		if shell.position.y > Under.SHELL_START.y + 7.0:
			break
	assert(shell.position.y > Under.SHELL_START.y + 7.0)
	assert(scene.actor._is_dry(scene.actor.position, scene.actor.motion.elevation))

	scene.wand_pair.duplicate.radius = 100.0
	await process_frame
	assert(not site.open and scene.apply_snapshot(scene.make_snapshot()))
	assert(scene.interact() and Under.NICHE.has_point(scene.actor.position))
	assert(site.action().is_empty() and not site.open)
	assert(await _walk_to(scene, shore))
	assert(scene.actor.recoveries == 0 and scene.actor.location_id == Coast.LOCATION_ID)
	assert(scene._walls.has(Under.CLIFF_SEAM))
	assert(await _walk_to(scene, Coast.CAPE_VIEW))
	return scene._entity_location(scene.actor.position) == Coast.LOCATION_ID


func _r07_visit(scene: Node) -> bool:
	var edge := scene.Edge.R07 as Dictionary
	scene._update_local_camera()
	scene._camera.reset_smoothing()
	scene._sync_mountain_bridge()
	assert(not scene._surfaces.has(edge) and not scene.coast_underside.open)
	scene.highland.camera_owned = true
	scene.highland.camera_mode = "LOCKED"
	scene.highland.camera_lock = Vector2(900, 350)
	scene._update_local_camera()
	scene._camera.reset_smoothing()
	scene._sync_mountain_bridge()
	assert(scene._surfaces.has(edge))
	for point in [Vector2(2980, 1085), Vector2(3080, 1085), Vector2(3220, 1085), scene.Edge.RETURN]:
		assert(await _walk_to(scene, point))
	assert(scene.actor.location_id == scene.Edge.ID and not scene.coast_underside.open)
	assert(scene.interact() and scene.actor.location_id == Coast.LOCATION_ID)
	return scene.actor.recoveries == 0


func _walk_to(scene: Node, point: Vector2) -> bool:
	for tick in range(220):
		var offset: Vector2 = point - scene.actor.position
		if offset.length_squared() < 9.0:
			scene.apply_player_input(Vector2.ZERO)
			for settle in 45:
				await physics_frame
				if scene.actor.motion.grounded:
					return scene.actor.position.distance_to(point) < 3.0
			push_error("Coast landing %s at %s Z=%s" % [point, scene.actor.position, scene.actor.motion.elevation])
			return false
		var step_length: float = scene.actor.WALK_SPEED * Engine.time_scale / Engine.physics_ticks_per_second
		scene.apply_player_input((offset / step_length).limit_length())
		await physics_frame
	scene.apply_player_input(Vector2.ZERO)
	push_error("Could not walk to %s at %s" % [point, scene.actor.position])
	return false


func _m06_shelf_and_note(scene: Node) -> bool:
	# The note is neither a prerequisite nor an unlock; the first performance
	# already occurred before reading it. Descend using the existing treads.
	for point in [Vector2(2445, 818), Vector2(2445, 860), Vector2(2445, 910), Vector2(2445, 940),
			Vector2(2620, 880), Vector2(2720, 820), CoastExtra.M06_SHELL]:
		assert(await _walk_to(scene, point), "M06 dry return %s" % point)
	assert(scene.actor.motion.elevation == 0.0 and scene.actor.location_id == Coast.LOCATION_ID)
	assert(scene._coast_m06_text().is_empty())
	var social_before: Dictionary = scene.social.snapshot()
	# Seed a valid late social state for this independent instrument test.
	# The save validator still requires both actual Oni site records.
	for site in ["K6", "W1"]:
		if site not in scene.social.oni_sites:
			assert(scene.social.observe_with_oni(site))
	scene.social.prism_owned = true
	assert(scene.toggle_prism() and scene._coast_m06_text() == scene.Music.arrows("RDRUL"))
	scene.set_luna_eyes(false)
	assert(scene._coast_m06_text().is_empty())
	scene.set_luna_eyes(true)
	assert(scene.apply_snapshot(scene.make_snapshot()) and not scene._coast_m06_text().is_empty())
	assert(scene.toggle_prism() and scene._coast_m06_text().is_empty())
	assert(scene.social.restore(social_before) and scene.social.snapshot() == social_before)
	assert(scene.world_clock.set_time_of_day(Clock.MORNING_MINUTE))
	assert(scene.perform_music("RDRUL") and scene.actor.motion.elevation == 18.0)
	assert(scene.actor.location_id == Coast.LOCATION_ID and scene.actor._is_dry(scene.actor.position, 18.0))
	assert(scene.world_clock.set_time_of_day(Clock.NIGHT_MINUTE))
	assert(scene.perform_music("RDRUL") and scene.actor.motion.elevation == 18.0)
	for point in [Vector2(2445, 818), Vector2(2445, 860), Vector2(2445, 910), Vector2(2445, 940)]:
		assert(await _walk_to(scene, point), "M06 high-tide descent %s" % point)
	return scene.actor.motion.elevation == 0.0 and scene.actor.recoveries == 0 and scene.actor._is_dry(scene.actor.position, 0.0)
