extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Observations = preload("res://scripts/runtime2d/administrator_observations_2d.gd")

var game: Adventure
var _path := "user://luna_m380_retired_reactions_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 3.0
	_open_game()
	await physics_frame
	assert(game._ready_for_play and game._profile_valid)

	# Legacy history remains valid save data, but has no active M3.80 effects.
	game.ecology.restriction_until = game.journal.active_seconds + 120.0
	game.observations.pending.append({"topic": Observations.FRIDGES, "count": Observations.FRIDGE_THRESHOLD})
	assert(game._allow_frost())
	assert(game._restriction_label().is_empty())
	game._on_parameter_changed({"entity_id": "START_YETI", "parameter_id": "asleep",
		"before": true, "after": false, "initiator_id": "luna", "source_id": "wand:luna"})
	game._process(2.0)
	assert(not is_instance_valid(game.home.administrator))
	assert(game.observations.pending.size() == 1)
	assert(game.ecology.episodes.is_empty())

	var checkpoint := game.home.make_snapshot()
	assert(game._write_profile(game.journal, {}, checkpoint, {}, false))
	game.queue_free()
	await process_frame
	_open_game()
	await physics_frame
	assert(game._profile_valid)
	assert(game.ecology.restriction_remaining(game.journal.active_seconds) > 0.0)
	assert(game._allow_frost())
	assert(game.observations.pending.size() == 1)
	game._process(2.0)
	assert(not is_instance_valid(game.home.administrator))
	assert(game.observations.pending.size() == 1)

	# Accepted interactions are separate from the retired comments and survivor log.
	var before := game.home.make_snapshot()
	var bank: Vector2 = game.home.forest_bank.INTERACTION_POINT
	game.home._move_home_travelers(bank + Vector2(0, 34), game.home.forest_bank.LOCATION_ID)
	assert(game.home.interact() and game.home.interact())
	assert(game.court_journal.forest_interactions == 2)
	assert(game.apply_local_rollback(before))
	assert(game.court_journal.forest_interactions == 2 and game.observations.forest_count == 0)

	game.queue_free()
	await process_frame
	_open_game()
	await physics_frame
	assert(game._profile_valid and game.court_journal.forest_interactions == 2)
	assert(not game.court_journal.forest_case_adjudicated and not is_instance_valid(game.home.administrator))

	# A previously delivered response migrates as an already heard case.
	var legacy: Dictionary = game._store.read_snapshot(_path)
	legacy["courts"].erase("forest_interactions")
	legacy["courts"].erase("forest_case_adjudicated")
	legacy["observations"]["forest_count"] = 5
	legacy["observations"]["delivered"] = [Observations.FOREST]
	assert(game._store.write_snapshot(legacy, _path))
	game.queue_free()
	await process_frame
	_open_game()
	await physics_frame
	assert(game._profile_valid and game.court_journal.forest_case_adjudicated)
	assert(game.court_journal.forest_interactions == 5)
	game.home._move_home_travelers(bank + Vector2(0, 34), game.home.forest_bank.LOCATION_ID)
	assert(game.home.interact() and game.court_journal.forest_interactions == 5)
	assert(not is_instance_valid(game.home.administrator))

	game.queue_free()
	await process_frame
	for file in [_path, _path + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("M3.80 legacy admin migration: old observation and ecology records migrate without remarks, sanctions or spell restrictions, and accepted interactions survive rollback and restart")
	quit()


func _open_game() -> void:
	game = Scene.instantiate()
	game.profile_path = _path
	game.get_node("Home").keyboard = false
	root.add_child(game)
