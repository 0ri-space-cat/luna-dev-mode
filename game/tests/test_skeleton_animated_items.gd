extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const UMBRELLA := "C1_UMBRELLA"
const FOX := "M_QUIET_FOX_N"
const TURTLE := "M_QUIET_TURTLE_N"
const START := Vector2(1640, 663)

var path := "user://luna_animated_items_%d.json" % OS.get_process_id()
var game: Node
var home: Island


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 2.0
	game = Scene.instantiate()
	game.profile_path = path
	home = game.get_node("Home") as Island
	home.keyboard = false
	root.add_child(game)
	await physics_frame
	home.mia_experienced = true
	home.flask_state = 1
	assert(home.access.set_wand_mode(home.AccessState.PLAYFUL))
	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))
	var baseline: Dictionary = home.make_snapshot()
	assert(await _companion())
	assert(home.apply_snapshot(baseline))
	assert(await _umbrella())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Animated items: scripted recipes, stable city umbrella, physical recovery, source protection, saved time and safe follow behavior passed")
	quit()


func _companion() -> bool:
	_move_luna(START)
	var umbrella := home.entities.get_entity(UMBRELLA) as Island.EntityBody
	assert(umbrella != null and umbrella.record.category == "prop")
	home._place_friend(umbrella, START + Vector2(72, 0), 0.0)
	assert(umbrella.set_parameter("alive", false))
	var original_health: int = umbrella.get_parameter("health")
	assert(_fill(["Eterna", "Amora"], "ALC-R31"))
	assert(home._commit_flask_program({"effects": [{"id": "ANIMATE_COMPANION", "value": 4}]}))
	assert(await _throw_to(umbrella))
	assert(umbrella.get_parameter("alive") and umbrella.alchemy_disposition["mode"] == "COMPANION")
	assert(umbrella.alchemy_disposition["source"] == home.actor.entity_id)
	assert(game.save_game() and game.load_game())
	umbrella = home.entities.get_entity(UMBRELLA)
	assert(umbrella.get_parameter("alive") and umbrella.alchemy_disposition["mode"] == "COMPANION")
	assert(umbrella.alchemy_disposition["original_alive"] == false)
	var fox := home.get_natural_fauna(FOX)
	home._place_friend(fox, START + Vector2(95, 0), 0.0)
	assert(fox.set_parameter("luna_relation", "HOSTILE"))
	assert(fox.set_parameter("behavior_mode", "CHASE"))
	assert(fox.set_parameter("target_group", "LUNA"))
	for frame in 15:
		await physics_frame
		if umbrella.alchemy_disposition["cooldown"] > 0.0:
			break
	assert(umbrella._alchemy_social_target() == fox)
	assert(fox._impulse_velocity.x > 0.0 and umbrella.alchemy_disposition["cooldown"] > 0.0)
	assert(await _wait_for_expiry(umbrella))
	assert(not umbrella.get_parameter("alive") and umbrella.get_parameter("health") == original_health)
	assert(umbrella.entity_id == UMBRELLA and umbrella.alchemy_disposition.is_empty())
	return true


func _umbrella() -> bool:
	_move_luna(START)
	var umbrella := home.entities.get_entity(UMBRELLA) as Island.EntityBody
	home._place_friend(umbrella, START + Vector2(72, 0), 0.0)
	assert(umbrella.set_parameter("alive", true))
	assert(_fill(["Eterna", "Odio"], "ALC-R32"))
	assert(home._commit_flask_program({"effects": [{"id": "ANIMATE_UMBRELLA", "value": 4}]}))
	assert(await _throw_to(umbrella))
	assert(umbrella.get_parameter("alive") and umbrella.alchemy_disposition["mode"] == "UMBRELLA")
	assert(game.save_game() and game.load_game())
	umbrella = home.entities.get_entity(UMBRELLA)
	var turtle := home.get_natural_fauna(TURTLE)
	home._place_friend(turtle, umbrella.position + Vector2(50, 0), 0.0)
	assert(turtle.set_parameter("behavior_mode", "IDLE"))
	var fox := home.get_natural_fauna(FOX)
	home._place_friend(fox, Vector2(1290, 185), 0.0)
	var anger_target := umbrella._alchemy_social_target()
	assert(anger_target == turtle)
	assert(umbrella._alchemy_social_target() != home.actor)
	home._place_friend(turtle, Vector2(1290, 185), 0.0)
	_move_luna(START + Vector2(0, 65))
	var distance_before := umbrella.position.distance_to(home.actor.position)
	var health: int = home.actor.get_parameter("health")
	for frame in 24:
		await physics_frame
	assert(umbrella.position.distance_to(home.actor.position) < distance_before)
	assert(home.actor.get_parameter("health") == health)
	assert(umbrella.get_parameter("alive"))
	assert(await _wait_for_expiry(umbrella))
	assert(umbrella.get_parameter("alive") and umbrella.alchemy_disposition.is_empty())
	assert(umbrella.entity_id == UMBRELLA)
	return true


func _fill(ingredients: Array[String], recipe: String) -> bool:
	var panel := home._alchemy_panel
	for selected in panel.selected.duplicate():
		panel._select(false, selected)
	for ingredient in ingredients:
		panel._select(true, ingredient)
	panel._mix()
	if panel._effect != recipe or panel._fill.disabled:
		return false
	panel.fill_effect.emit(recipe)
	return true


func _throw_to(target: Island.EntityBody) -> bool:
	if not home._throw_flask(target.position):
		return false
	for frame in 100:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			return true
	return false


func _move_luna(point: Vector2) -> void:
	home._move_home_travelers(point, home._entity_location(point))


func _wait_for_expiry(item: Island.EntityBody) -> bool:
	for frame in 160:
		if item.alchemy_disposition.is_empty():
			return true
		await physics_frame
	return false
