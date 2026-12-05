extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = Adventure.Island
const Map = Island.WaterfallGuardian
const Finds = Island.SecretFinds
const Turtle = Island.QuietRegions.SONGBIRD_NEIGHBOR

var game: Adventure
var home: Island
var profile := "user://luna_lullaby_niche_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 3.0
	game = Scene.instantiate()
	game.profile_path = profile
	home = game.get_node("Home")
	home.keyboard = false
	root.add_child(game)
	await physics_frame
	var legacy := home.make_snapshot()
	legacy["quiet_regions_layout"] = 2
	legacy["entities"] = legacy["entities"].filter(func(entry): return entry["id"] != Turtle)
	assert(game.apply_local_rollback(legacy) and game.apply_local_rollback(legacy))
	var turtle := home.get_natural_fauna(Turtle)
	assert(turtle != null and not home.flute_owned)
	home._move_home_travelers(Vector2(1895, 221), home.ForestBank.LOCATION_ID)
	assert(await _walk_to(Vector2(1897, 158)))
	var phrase_heard := false
	var heard_notes := {}
	for frame in 220:
		await physics_frame
		phrase_heard = phrase_heard or home._songbird_audio.playing
		if home._songbird_note >= 0:
			heard_notes[home._songbird_note] = true
		if turtle.get_parameter("asleep"):
			break
	assert(phrase_heard and turtle.get_parameter("asleep") and turtle.get_parameter("alive"))
	assert(heard_notes.size() >= 4 and heard_notes.has(0) and heard_notes.has(5))
	assert(not home.flute_owned and not game.white_discovered)
	assert(game.save_game() and game.load_game())
	assert(home._songbird_note == -1)
	turtle = home.get_natural_fauna(Turtle)
	assert(turtle.sleep_remaining > 0.0 and turtle.get_parameter("alive"))
	# Reproduce an audio completion arriving while the shared editor scope
	# is stopped. The real audible clue above remains independently tested.
	turtle.take_nonlethal_damage(1)
	assert(not turtle.get_parameter("asleep"))
	assert(game.system_pause.begin(Island.SystemPause.EDITOR, home, home.actor))
	home._on_songbird_finished()
	for frame in 8:
		await physics_frame
	assert(not turtle.get_parameter("asleep") and home._songbird_pending_sleep)
	game.system_pause.finish()
	for frame in 8:
		await physics_frame
		if turtle.get_parameter("asleep"):
			break
	assert(turtle.get_parameter("asleep") and not home._songbird_pending_sleep)
	assert(game.save_game() and game.load_game() and not home._songbird_pending_sleep)
	for point: Vector2 in [Vector2(1900, 52), Finds.FLUTE_ENTRY, Finds.FLUTE_POINT]:
		assert(await _walk_to(point))
	assert(home.interact() and home.flute_owned)
	for point: Vector2 in [Finds.FLUTE_ENTRY, Vector2(1900, 68), Vector2(2140, 95),
		Vector2(2140, 225), Vector2(2162, 328), Map.ENTRY]:
		assert(await _walk_to(point))
	assert(home.interact() and home.actor.location_id == Map.PLACE)
	assert(await _walk_to(Vector2(8508, 3105)))
	assert(home._set_music_focus(true))
	for letter in home.Music.PHRASES["M11"]:
		assert(home._play_note(letter))
	assert(home.perform_music(home.music.phrase) and home._set_music_focus(false))
	var giant := home.entities.get_entity(Map.ID) as Island.AxolotlGuard
	assert(giant.get_parameter("alive") and giant.sleep_remaining > 0.0)
	for point: Vector2 in [Vector2(8802, 3105), Vector2(8887, 3197), Map.NICHE_SHELF]:
		assert(await _walk_to(point))
	assert(home.actor.location_id == Map.PLACE and home.actor.motion.grounded)
	assert(is_equal_approx(home.actor.motion.elevation, 12.0))
	assert(game.save_game() and game.load_game())
	assert(home.actor.motion.elevation == 12.0 and home.actor.position.distance_to(Map.NICHE_SHELF) <= 6.0)
	giant = home.entities.get_entity(Map.ID) as Island.AxolotlGuard
	assert(giant.get_parameter("asleep") and not home.highland.compass_owned)
	var original := home.entities.get_entity(Map.COMPASS_ID) as Island.EntityBody
	assert(original != null)
	assert(home.waterfall_guardian.familiar_reward_present(), "Compass position=%s Z=%s grounded=%s size=%s color=%s" % [original.position, original.motion.elevation, original.motion.grounded, original.body_size, original.get_parameter("color")])
	assert(home._nearby_action() == "Взять Гравитационный компас" and home.interact())
	assert(home.highland.compass_owned and home.entities.get_entity(Map.COMPASS_ID) == null)
	assert(not home.waterfall_guardian.familiar_reward_present())
	assert(home.cycle_compass() and home.highland.gravity_index == 1)
	assert(game.save_game() and game.load_game())
	assert(home.highland.compass_owned and home.highland.gravity_index == 1 and home.entities.get_entity(Map.COMPASS_ID) == null)
	# Restore normal gravity before comparing the established exit route.
	for index in 3:
		assert(home.cycle_compass())
	giant = home.entities.get_entity(Map.ID) as Island.AxolotlGuard
	giant.take_nonlethal_damage(1)
	assert(not giant.get_parameter("asleep"))
	for point: Vector2 in [Vector2(8887, 3197), Vector2(8900, 3105), Map.FAR_EXIT]:
		assert(await _walk_to(point))
	assert(home.interact() and home.actor.location_id == Island.Lake.LOCATION_ID)
	assert(home.actor.motion.grounded and not game.white_discovered and home.social.meetings.is_empty())

	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("Songbird: audible clue, shared sleep, physical alcove, saved shelf and safe exit after wake")
	quit()


func _walk_to(destination: Vector2) -> bool:
	for frame in 280:
		var offset: Vector2 = destination - home.actor.position
		if offset.length() <= 5.0:
			home.apply_player_input(Vector2.ZERO)
			return true
		home.apply_player_input(offset.normalized())
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	print("Unable to reach ", destination, " from ", home.actor.position, " at Z ", home.actor.motion.elevation)
	return false
