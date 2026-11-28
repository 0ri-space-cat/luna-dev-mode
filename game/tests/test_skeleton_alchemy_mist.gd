extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const RECIPES = preload("res://scripts/runtime2d/alchemy_recipes_2d.gd")
const FOX := "M_QUIET_FOX_N"

var path := "user://luna_mist_test_%d.json" % OS.get_process_id()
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
	var panel := home._alchemy_panel
	panel._select(true, "Hydro")
	panel._select(true, "Pyro")
	panel._mix()
	assert(panel._effect == "ALC-R23" and not panel._fill.disabled)
	assert(RECIPES.resolve(["Anemo", "Limbo"]) == panel._effect)
	panel.fill_effect.emit(panel._effect)
	assert(await _hide_from_fauna())
	assert(await _hide_at_the_edge())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Mist: physical area, three-dimensional sight, scoped saved cloud, pursuit after clearing and scripted Edge chase passed")
	quit()


func _hide_from_fauna() -> bool:
	var luna_start := Vector2(353, 471)
	var fox_start := Vector2(616, 471)
	var fox := home.get_natural_fauna(FOX) as Island.EntityBody
	home._move_home_travelers(luna_start, home._entity_location(luna_start))
	home._place_friend(fox, fox_start, 0.0)
	fox.location_id = home._entity_location(fox.position)
	fox.set_parameter("ai_enabled", false)
	fox.set_parameter("behavior_mode", "AUTO")
	fox.set_parameter("luna_relation", "HOSTILE")
	fox.set_parameter("target_group", "LUNA")
	fox.set_parameter("sense_range", 4.0)
	fox.brain.direction_for(fox, home.entities, 0.1)
	assert(fox.brain.last_target_id == home.actor.entity_id)

	assert(home._throw_flask(Vector2(489, 471)))
	for frame in 145:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	await physics_frame
	var clouds := home.mist.snapshot()
	assert(clouds.size() == 1 and absf(clouds[0]["point"][0] - 489.0) < 12.0)
	assert(fox.luna_obscured and home.actor.position.distance_to(fox.position) > 230.0)
	assert(fox.brain.direction_for(fox, home.entities, 0.1) == Vector2.ZERO)
	assert(fox.brain.last_target_id.is_empty() and fox.get_parameter("luna_relation") == "HOSTILE")
	fox.motion.elevation = 95.0
	home.actor.motion.elevation = 95.0
	assert(not home.mist.obscures(fox, home.actor))
	fox.motion.elevation = 0.0
	home.actor.motion.elevation = 0.0

	assert(game.save_game() and game.load_game())
	await physics_frame
	await physics_frame
	fox = home.get_natural_fauna(FOX) as Island.EntityBody
	assert(fox.luna_obscured and home.mist.snapshot().size() == 1)
	var snapshot := home.make_snapshot()
	var invalid := snapshot.duplicate(true)
	invalid["alchemy_mist"][0]["location"] = "WRONG_LOCATION"
	assert(not home.apply_snapshot(invalid))
	assert(home.mist.snapshot().size() == 1)
	assert(home.world_clock.set_mode(Island.WorldClock.FAST))
	for frame in 460:
		await physics_frame
		if home.mist.snapshot().is_empty():
			break
	await physics_frame
	assert(home.mist.snapshot().is_empty() and not fox.luna_obscured)
	fox.brain.direction_for(fox, home.entities, 0.1)
	assert(fox.brain.last_target_id == home.actor.entity_id and fox.get_parameter("luna_relation") == "HOSTILE")
	return true


func _hide_at_the_edge() -> bool:
	var point := Vector2(3490, 1173)
	var fox := home.entities.get_entity(Island.Anomaly.FOX) as Island.EntityBody
	home._move_home_travelers(point, home._entity_location(point))
	home._place_friend(fox, Island.Anomaly.FOX_ROUTE[0], 0.0)
	fox.set_parameter("luna_relation", "HOSTILE")
	home.anomalies.blink = false
	home.anomalies.fox_index = 2
	await physics_frame
	await physics_frame
	assert(fox.autonomous_destination.distance_to(point) < 44.0)
	assert(home.drink_flask())
	await physics_frame
	await physics_frame
	assert(fox.luna_obscured and fox.get_parameter("luna_relation") == "HOSTILE")
	assert(fox.autonomous_destination == Island.Anomaly.FOX_ROUTE[2])
	var guard := home.entities.get_entity(Island.WaterfallGuardian.ID) as Island.EntityBody
	assert(not home.mist.obscures(guard, home.actor))
	return true
