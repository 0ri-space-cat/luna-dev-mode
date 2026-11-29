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

	game.queue_free()
	await process_frame
	for file in [_path, _path + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("M3.80 legacy admin migration: old observation and ecology records load without remarks, sanctions or spell restrictions")
	quit()


func _open_game() -> void:
	game = Scene.instantiate()
	game.profile_path = _path
	game.get_node("Home").keyboard = false
	root.add_child(game)
