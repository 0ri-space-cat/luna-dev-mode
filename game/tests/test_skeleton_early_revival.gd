extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = preload("res://scripts/skeleton/start_island.gd")
const START := Vector2(320, 480)

var game: Adventure
var path := "user://luna_early_revival_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	game = Scene.instantiate()
	game.profile_path = path
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var fox := game.home.get_natural_fauna(Island.Meadows.FOX_ID)
	assert(fox != null)
	_place(START)
	assert(game.home.interact() and game.home.access.wand_mode == "PLAYFUL")
	fox.set_parameter("ai_enabled", false)
	_place(fox.position + Vector2(-45, 0))
	var identity := fox.entity_id
	var components: Dictionary = fox.record.get_components()
	assert(game.home.request_wand_parameter_edit(identity, "IS_ALIVE", false))
	assert(not fox.get_parameter("alive") and fox.death_remaining > 0.0)
	fox.death_remaining = Island.Fauna.RESPAWN_SECONDS - Island.Fauna.BLINK_SECONDS + 0.25
	var first_episode := fox.death_episode_id
	var fall_position := fox.position
	assert(not first_episode.is_empty())
	fox._update_death_visual()
	assert(not fox.visible and not game.home.get_wand_editor_tabs(identity).is_empty())
	assert(game.home.request_wand_parameter_edit(identity, "IS_ALIVE", true))
	assert(game.home.entities.get_entity(identity) == fox and fox.get_parameter("alive"))
	assert(fox.position.distance_to(fall_position) < 1.0)
	assert(fox.get_parameter("health") == fox.record.registry.get_spec("fox", "health")["default"])
	assert(fox.record.get_components() == components and game.court_journal.death_evasions.size() == 1)
	assert(game.save_game() and game.load_game())
	fox = game.home.get_natural_fauna(identity)
	assert(fox != null and fox.get_parameter("alive") and game.court_journal.death_evasions.size() == 1)
	var before_second_death := game.home.make_snapshot()
	assert(game.home.request_wand_parameter_edit(identity, "IS_ALIVE", false))
	fox = game.home.get_natural_fauna(identity)
	fox.death_remaining = Island.Fauna.RESPAWN_SECONDS - Island.Fauna.BLINK_SECONDS - 0.1
	assert(not game.home.request_wand_parameter_edit(identity, "IS_ALIVE", true))
	assert(not fox.get_parameter("alive"))
	fox.death_remaining = 0.0
	fox._physics_process(0.0)
	assert(fox.get_parameter("alive") and fox.position.distance_to(fox.birth_point) < 1.0)
	assert(game.court_journal.death_evasions.size() == 1)
	assert(game.apply_local_rollback(before_second_death))
	fox = game.home.get_natural_fauna(identity)
	assert(fox != null and fox.get_parameter("alive"))
	assert(game.home.request_wand_parameter_edit(identity, "IS_ALIVE", false))
	fox = game.home.get_natural_fauna(identity)
	fox.death_remaining = Island.Fauna.RESPAWN_SECONDS - 0.5
	var second_episode := fox.death_episode_id
	assert(second_episode != first_episode)
	assert(game.home.request_wand_parameter_edit(identity, "IS_ALIVE", true))
	assert(game.court_journal.death_evasions.size() == 2)
	fox = game.home.get_natural_fauna(identity)
	assert(fox.suspend_life(12.0))
	assert(not fox.get_parameter("alive"))
	fox.tick_life_suspension(12.1)
	assert(fox.get_parameter("alive") and game.court_journal.death_evasions.size() == 2)
	assert(game.save_game() and game.load_game())
	assert(game.court_journal.death_evasions.size() == 2)
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("M3.80 early revival: one second window, same entity, full health, stable modules, auto respawn, save/load and rollback-safe episode counts passed")
	quit()


func _place(point: Vector2) -> void:
	game.home.actor.position = point
	game.home.actor.motion.reset_on_surface(point, 0.0)
	game.home.actor.direction = Vector2.ZERO
	game.home.actor.location_id = game.home._entity_location(point)
