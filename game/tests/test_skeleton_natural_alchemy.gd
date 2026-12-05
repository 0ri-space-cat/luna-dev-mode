extends SceneTree
## The actual authored M2 and F1 residents use the same persistent life and
## alchemy rules as quiet-region fauna. No spawned or reconfigured test targets.
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Meadow = Island.Meadows
const FlaskFlight = preload("res://scripts/skeleton/flask_portion_2d.gd")
const FlightBody = preload("res://scripts/skeleton/elevation_body_2d.gd")
const RESIDENTS := [Meadow.TROLLIK_ID, Island.LEIA_TURTLE, "F1_FOX", "F1_TROLLIK"]
const TURTLE := "M_QUIET_TURTLE_N"
const RAGE_FOX := "M_QUIET_FOX_S"
const RAGE_NEIGHBOR := "M_QUIET_TURTLE_S"

var game: Node
var home: Island
var profile := "user://luna_natural_alchemy_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 2.0
	game = Scene.instantiate()
	game.profile_path = profile
	home = game.get_node("Home") as Island
	home.keyboard = false
	root.add_child(game)
	await physics_frame
	home.mia_experienced = true
	home.flask_state = 1
	var baseline: Dictionary = home.make_snapshot()
	assert(_legacy_life(baseline))
	print("NATURAL PASS: legacy M2/F1 life records")
	assert(await _mortal_trollik())
	print("NATURAL PASS: R13 native trollik, saved death and early wand revival")
	assert(home.apply_snapshot(baseline))
	assert(await _tempo_and_cosmo())
	print("NATURAL PASS: R10/R11 native turtle, local effects and saved restoration")
	assert(home.apply_snapshot(baseline))
	assert(await _charm_forest_fox())
	print("NATURAL PASS: R14 original forest animal follows without rewriting behavior")
	assert(home.apply_snapshot(baseline))
	assert(await _rage_natural_group())
	print("NATURAL PASS: R15 natural meadow group, non-player target and restoration")
	assert(home.apply_snapshot(baseline))
	assert(await _free_leia_with_amora())
	print("NATURAL PASS: F1 actual Amora liberation, ordinary meeting and unique saved Tamagotchi")
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	quit()


func _legacy_life(baseline: Dictionary) -> bool:
	var legacy := baseline.duplicate(true)
	var expected := {}
	for entry in legacy["entities"]:
		if entry["id"] not in RESIDENTS:
			continue
		var body := home.get_natural_fauna(entry["id"])
		assert(body != null and body.get_parameter("alive"))
		expected[entry["id"]] = {"position": body.position, "movement": body.movement_snapshot(),
			"editor": body.editor_snapshot(), "components": body.record.get_components()}
		# This is precisely the old generic EntityBody life record.
		entry["life"].erase("respawn_remaining")
		entry["life"].erase("death_episode_id")
	assert(expected.size() == RESIDENTS.size() and home.apply_snapshot(legacy))
	for identity in RESIDENTS:
		var body := home.get_natural_fauna(identity)
		assert(body != null and body.get_parameter("alive") and body.death_remaining == 0.0)
		assert(body.position.is_equal_approx(expected[identity]["position"]))
		assert(body.movement_snapshot() == expected[identity]["movement"])
		assert(body.editor_snapshot() == expected[identity]["editor"])
		assert(body.record.get_components() == expected[identity]["components"])
	assert(home.get_natural_fauna(Island.LEIA_ID) == null)
	return home.entities.count_live() == baseline["entities"].size()


func _mix(element: String, recipe: String) -> bool:
	var panel := home._alchemy_panel
	for previous in panel.selected.duplicate():
		panel._select(false, previous)
	panel._select(true, element)
	panel._mix()
	if panel._effect != recipe or panel._fill.disabled:
		return false
	panel.fill_effect.emit(recipe)
	return home.flask_effect == recipe


func _cast_near(body: Island.EntityBody, extra: float = 2.0) -> bool:
	# Aim at the actual body, not at a fixed fixture. Small animals can be
	# below the upward part of the ordinary flask arc; give the dose room
	# to descend rather than mistaking a ground impact for a successful cast.
	var reach: float = home.actor.foot_radius() + body.foot_radius() + extra
	var release_height: float = home.actor.body_height() * 0.52
	var speed: float = FlaskFlight.SPEED
	var rise: float = FlaskFlight.RISE
	var gravity: float = FlightBody.GRAVITY
	var drag: float = FlightBody.AIR_DRAG
	# The first planar edge is insufficient: at a discrete physics step
	# the contact sample may already be near the body's center, higher
	# on the rising arc. Prefer a descending cast for short bodies.
	var center_time: float = reach / speed
	var center_height: float = release_height + rise * center_time - 0.5 * gravity * center_time * center_time
	var fall_time: float = (rise + sqrt(maxf(0.0, rise * rise + 2.0 * gravity * (release_height - body.body_height() * 0.5)))) / gravity
	var fall_reach: float = maxf(reach, speed * (1.0 - exp(-drag * fall_time)) / drag)
	var distances: Array[float] = [reach, fall_reach]
	if center_height >= body.body_height() - 1.0:
		distances.reverse()
	for distance: float in distances:
		for direction: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP,
				Vector2(1, 1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, -1).normalized()]:
			var address: String = home._entity_location(body.position)
			var aim: Vector2 = body.position
			if distance > reach + 1.0:
				# This is only an aiming estimate; the actual dose still follows
				# the shared physics, and the animal is never stopped or moved.
				aim += body.velocity * fall_time
			var approach: Vector2 = aim + direction * distance
			if not home._ordinary_arrival_is_safe(address, approach, body.motion.elevation):
				continue
			home._move_home_travelers(approach, address, body.motion.elevation)
			if not home._throw_flask(aim):
				return false
			# Observe and delegate the real impact callback, exactly once.
			# A rejected or wrong-body impact is a failure, never a reroll.
			var impact_result: Dictionary = {"receiver": "", "applied": false}
			var original: Callable = home._flask_portion.landed
			home._flask_portion.landed = func(effects: Array, receiver, point: Vector2, water, height: float, heading: Vector2) -> bool:
				var accepted: bool = original.call(effects, receiver, point, water, height, heading)
				impact_result["receiver"] = receiver.entity_id if receiver != null else ""
				impact_result["applied"] = accepted
				return accepted
			for frame in 120:
				await physics_frame
				if not is_instance_valid(home._flask_portion):
					break
			if is_instance_valid(home._flask_portion):
				return false
			if impact_result["receiver"] == body.entity_id and impact_result["applied"]:
				return true
			print("NATURAL CAST: ", home.flask_effect, " expected=", body.entity_id,
				" receiver=", impact_result["receiver"], " applied=", impact_result["applied"],
				" size=", body.body_size, " approach=", approach, " aim=", aim, " target=", body.position)
			if impact_result["receiver"] != "" or impact_result["applied"]:
				return false
			# A pure miss has no effect; the next physical attempt uses a new
			# safe approach and the target's current simulated position.
	return false


func _mortal_trollik() -> bool:
	var body := home.get_natural_fauna(Meadow.TROLLIK_ID)
	var population := home.entities.count_live()
	var behavior: String = body.get_parameter("behavior_mode")
	var components: Dictionary = body.record.get_components()
	assert(_mix("Mori", "ALC-R13") and await _cast_near(body))
	assert(not body.get_parameter("alive") and body.is_in_early_revival_window())
	var episode: String = body.death_episode_id
	assert(not episode.is_empty() and body.death_remaining > Island.Fauna.RESPAWN_SECONDS - 4.0)
	assert(game.save_game() and game.load_game())
	body = home.get_natural_fauna(Meadow.TROLLIK_ID)
	assert(not body.get_parameter("alive") and body.death_episode_id == episode)
	# Explicitly arrange existing post-rift access for this isolated test.
	# ORDINARY intentionally cannot edit IS_ALIVE.
	assert(home._set_wand_mode(home.AccessState.PLAYFUL))
	# The brief visible window is the real opportunity to revive the same body.
	for frame in 90:
		if body.visible and home.request_wand_parameter_edit(Meadow.TROLLIK_ID, "IS_ALIVE", true):
			break
		await physics_frame
	assert(body.get_parameter("alive") and body.death_remaining == 0.0 and body.last_revived_death_episode_id == episode)
	assert(body.record.get_components() == components and body.get_parameter("behavior_mode") == behavior)
	return home.entities.count_live() == population


func _tempo_and_cosmo() -> bool:
	var body := home.get_natural_fauna(TURTLE)
	var size: float = body.get_parameter("size")
	var speed: float = body.get_parameter("speed")
	var components: Dictionary = body.record.get_components()
	assert(_mix("Tempo", "ALC-R10") and await _cast_near(body))
	assert(body.tempo_remaining > 0.0 and body.local_time_scale() != 1.0)
	var factor: float = body.local_time_scale()
	assert(is_equal_approx(factor, body.LOCAL_FAST if body.tempo_fast else body.LOCAL_SLOW))
	assert(home.world_clock.mode == Island.WorldClock.NORMAL and home.actor.local_time_scale() == 1.0)
	assert(game.save_game() and game.load_game())
	body = home.get_natural_fauna(TURTLE)
	assert(is_equal_approx(body.local_time_scale(), factor) and body.get_parameter("speed") == speed)
	assert(_mix("Limbo", "ALC-R09") and await _cast_near(body))
	assert(body.local_time_scale() == 1.0)
	assert(_mix("Cosmo", "ALC-R11") and await _cast_near(body, body.foot_radius() + 8.0))
	assert(body.potion_size_mode in ["SHRINK", "GROW"] and body.potion_size_remaining > 0.0)
	var altered: float = body.body_size
	assert(not is_equal_approx(altered, size) and body.get_parameter("size") == size)
	assert(game.save_game() and game.load_game())
	body = home.get_natural_fauna(TURTLE)
	assert(is_equal_approx(body.body_size, altered))
	assert(_mix("Limbo", "ALC-R09") and await _cast_near(body, 10.0))
	for frame in 30:
		if body.potion_size_mode.is_empty():
			break
		await physics_frame
	var restored: bool = body.potion_size_mode.is_empty() and is_equal_approx(body.body_size, size) \
		and body.get_parameter("speed") == speed and body.record.get_components() == components
	if not restored:
		print("NATURAL R10/R11 restore failed: mode=", body.potion_size_mode,
			" remaining=", body.potion_size_remaining, " body_size=", body.body_size,
			" expected_size=", size, " speed=", body.get_parameter("speed"),
			" expected_speed=", speed, " components_match=", body.record.get_components() == components,
			" room_for_original_size=", body._can_resize(size), " turtle_position=", body.position,
			" luna_position=", home.actor.position, " elevation=", body.motion.elevation)
	return restored


func _charm_forest_fox() -> bool:
	var body := home.get_natural_fauna("F1_FOX")
	var relation: String = body.get_parameter("luna_relation")
	var behavior: String = body.get_parameter("behavior_mode")
	assert(_mix("Amora", "ALC-R14") and await _cast_near(body))
	assert(body.alchemy_social_mode() == "CHARM" and body._alchemy_social_target() == home.actor)
	# The original fox can face different directions after the physical cast.
	# Pick a genuinely reachable point on the open forest floor, then let
	# the unchanged animal cover distance toward its source without relocation.
	var before: Vector2 = body.position
	var address: String = home._entity_location(before)
	var destination := Vector2.INF
	for heading: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2.RIGHT, Vector2.LEFT]:
		var point := before + heading.normalized() * 78.0
		if not home._ordinary_arrival_is_safe(address, point, body.motion.elevation):
			continue
		if body._approach_on_support(point, 30.0).is_zero_approx():
			continue
		destination = point
		break
	assert(destination.is_finite())
	home._move_home_travelers(destination, address, body.motion.elevation)
	var initial: float = body.position.distance_to(destination)
	for frame in 120:
		await physics_frame
		if body.position.distance_to(destination) < initial - 8.0:
			break
	assert(body.position.distance_to(destination) < initial - 8.0 and body.position.distance_to(before) > 5.0 \
		and body._alchemy_social_target() == home.actor)
	assert(game.save_game() and game.load_game())
	body = home.get_natural_fauna("F1_FOX")
	assert(body.alchemy_social_mode() == "CHARM" and body._alchemy_social_target() == home.actor)
	assert(_mix("Limbo", "ALC-R09") and await _cast_near(body))
	return body.alchemy_disposition.is_empty() and body.get_parameter("luna_relation") == relation \
		and body.get_parameter("behavior_mode") == behavior and home.social.meetings.is_empty()


func _rage_natural_group() -> bool:
	var fox := home.get_natural_fauna(RAGE_FOX)
	var neighbor := home.get_natural_fauna(RAGE_NEIGHBOR)
	var relation: String = fox.get_parameter("luna_relation")
	var behavior: String = fox.get_parameter("behavior_mode")
	var health: int = neighbor.get_parameter("health")
	assert(_mix("Odio", "ALC-R15") and await _cast_near(fox))
	assert(fox.alchemy_social_mode() == "RAGE")
	# Remove Luna from the local encounter, leaving both animals at their
	# actual simulated positions. The anger must find a non-player target.
	home._move_home_travelers(Island.SPAWN, Island.ISLAND_ID)
	assert(fox._alchemy_social_target() == neighbor)
	for frame in 180:
		await physics_frame
		if fox.alchemy_disposition.get("cooldown", 0.0) > 0.0:
			break
	assert(fox.alchemy_disposition.get("cooldown", 0.0) > 0.0 and neighbor.get_parameter("health") == health)
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(RAGE_FOX)
	assert(fox.alchemy_social_mode() == "RAGE")
	assert(_mix("Limbo", "ALC-R09") and await _cast_near(fox))
	return fox.alchemy_disposition.is_empty() and fox.get_parameter("luna_relation") == relation \
		and fox.get_parameter("behavior_mode") == behavior

func _free_leia_with_amora() -> bool:
	# Use the untouched authored F1 residents. No edits to their base AI,
	# no manual movement of Leia or the crowd and no flute or illusion.
	var leia := home.entities.get_entity(Island.LEIA_ID) as Island.EntityBody
	var fox := home.get_natural_fauna("F1_FOX")
	var trollik := home.get_natural_fauna("F1_TROLLIK")
	assert(leia != null and fox != null and trollik != null)
	assert(not home.leia_free and not home.tamagotchi_owned and not home.flute_owned)
	var origins: Dictionary = {}
	var records: Dictionary = {}
	for animal in [fox, trollik]:
		origins[animal.entity_id] = animal.position
		records[animal.entity_id] = {"behavior": animal.get_parameter("behavior_mode"),
			"relation": animal.get_parameter("luna_relation"), "components": animal.record.get_components()}
	var count: int = home.entities.count_live()
	var leia_origin: Vector2 = leia.position
	assert(_mix("Amora", "ALC-R14") and await _cast_near(trollik))
	assert(trollik.alchemy_social_mode() == "CHARM")
	assert(_mix("Amora", "ALC-R14") and await _cast_near(fox))
	assert(fox.alchemy_social_mode() == "CHARM" and trollik.alchemy_social_mode() == "CHARM")
	var lure := Vector2(2010, 106)
	var address: String = home._entity_location(lure)
	assert(home._ordinary_arrival_is_safe(address, lure))
	home._move_home_travelers(lure, address)
	assert(fox._alchemy_social_target() == home.actor and trollik._alchemy_social_target() == home.actor)
	for frame in 240:
		if home.leia_free:
			break
		await physics_frame
	assert(home.leia_free and leia.motion.grounded and leia.position.distance_to(Island.LEIA_EXIT) < 8.0,
		"F1 physical Amora path: Leia %s, fox %s, trollik %s" % [leia.position, fox.position, trollik.position])
	assert(leia.position.distance_to(leia_origin) > 80.0 and not home.tamagotchi_owned)
	for animal in [fox, trollik]:
		assert(animal.position.distance_to(origins[animal.entity_id]) > 20.0)
		assert(animal.get_parameter("behavior_mode") == records[animal.entity_id]["behavior"])
		assert(animal.get_parameter("luna_relation") == records[animal.entity_id]["relation"])
		assert(animal.record.get_components() == records[animal.entity_id]["components"])
	# Liberation alone must not award the artifact or manufacture a meeting.
	assert(home.social.meetings.is_empty() and home.entities.count_live() == count)
	assert(game.save_game() and game.load_game())
	leia = home.entities.get_entity(Island.LEIA_ID) as Island.EntityBody
	assert(home.leia_free and not home.tamagotchi_owned and home.social.meetings.is_empty())
	var talk := Vector2.INF
	for heading: Vector2 in [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
		var point := leia.position + heading * 32.0
		if home._ordinary_arrival_is_safe(home._entity_location(leia.position), point, leia.motion.elevation):
			talk = point
			break
	assert(talk.is_finite())
	home._move_home_travelers(talk, home._entity_location(leia.position), leia.motion.elevation)
	# Ordinary interaction may also invite the same friend to the cafe.
	for attempt in 3:
		if home.tamagotchi_owned:
			break
		assert(home.interact())
	assert(home.tamagotchi_owned and home.social.meetings.count("LEIA") == 1)
	assert(home._leia_action() != "Помочь Лее")
	assert(game.save_game() and game.load_game())
	return home.leia_free and home.tamagotchi_owned and home.social.meetings.count("LEIA") == 1 \
		and home._leia_action() != "Помочь Лее" and home.entities.count_live() == count
