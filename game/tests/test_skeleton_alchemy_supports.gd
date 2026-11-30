extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")

var path := "user://luna_alchemy_supports_%d.json" % OS.get_process_id()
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
	assert(await _magma())
	assert(await _tree())
	assert(await _grass_bridge())
	assert(await _sink())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Alchemy supports: hot magma, cooled stone, climbing a tree, bridge crossing, sinking and transactional saves passed")
	quit()


func _mix(recipe: String, elements: Array[String]) -> bool:
	var panel := home._alchemy_panel
	for previous in panel.selected.duplicate():
		panel._select(false, previous)
	for element in elements:
		panel._select(true, element)
	panel._mix()
	if panel._effect != recipe or panel._fill.disabled:
		return false
	panel.fill_effect.emit(recipe)
	return home.flask_effect == recipe


func _magma() -> bool:
	var point := Vector2(375, 470)
	home._move_home_travelers(point, Island.ISLAND_ID)
	assert(_mix("ALC-R17", ["Geo", "Pyro"]) and home.drink_flask())
	assert(not home.actor.motion._has_support(point, 5.0, home._surfaces, false))
	var original: int = home.actor.get_parameter("health")
	for frame in 85:
		await physics_frame
		if home.actor.get_parameter("health") < original:
			break
	assert(home.actor.get_parameter("health") < original)
	assert(game.save_game() and game.load_game())
	assert(home.alchemy_supports.snapshot()[0]["cool"] > 0.0)
	assert(not home.actor.motion._has_support(point, 5.0, home._surfaces, false))
	home._move_home_travelers(point - Vector2(32, 0), Island.ISLAND_ID)
	for frame in 150:
		await physics_frame
		if home.actor.motion._has_support(point, 5.0, home._surfaces, false):
			break
	assert(home.actor.motion._has_support(point, 5.0, home._surfaces, false))
	home.apply_player_input(Vector2.RIGHT)
	for frame in 24:
		await physics_frame
		if home.actor.motion.elevation == 5.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 5.0)
	assert(game.save_game() and game.load_game() and home.actor.motion.elevation == 5.0)
	return true


func _tree() -> bool:
	var point := Vector2(480, 475)
	home._move_home_travelers(point, Island.ISLAND_ID)
	assert(_mix("ALC-R18", ["Geo", "Flora"]) and home.drink_flask())
	assert(home.actor.motion._has_support(point, 22.0, home._surfaces, false))
	assert(not home.actor.motion._has_support(point, 22.0, home._surfaces, true))
	home.actor.jump()
	for frame in 55:
		await physics_frame
		if home.actor.motion.grounded and home.actor.motion.elevation == 22.0:
			break
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 22.0)
	assert(game.save_game() and game.load_game() and home.actor.motion.elevation == 22.0)
	var previous := home.alchemy_supports.snapshot()
	var broken := home.make_snapshot()
	broken["alchemy_supports"] = []
	assert(not home.apply_snapshot(broken))
	assert(home.alchemy_supports.snapshot() == previous)
	assert(home.actor.motion.elevation == 22.0)
	home.alchemy_supports.tick(60.0, home.entities.list_ids())
	for frame in 50:
		await physics_frame
		if home.actor.motion.grounded:
			break
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 0.0)
	return true


func _grass_bridge() -> bool:
	var bank := Vector2(1480, 348)
	home._move_home_travelers(bank, Island.Meadows.LOCATION_ID)
	assert(_mix("ALC-R40", ["Geo", "Hydro", "Flora"]) and not home.drink_flask())
	assert(home.alchemy_supports.snapshot().is_empty())
	assert(home._throw_flask(Vector2(1573, 348)))
	for frame in 100:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(home.alchemy_supports.snapshot().size() == 1)
	assert(home.alchemy_supports.snapshot()[0]["kind"] == "GRASS_BRIDGE")
	home.apply_player_input(Vector2.RIGHT)
	for frame in 60:
		await physics_frame
		if home.actor.position.x > 1555.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.motion.grounded and Island.Meadows.CREEK.has_point(home.actor.position))
	assert(game.save_game() and game.load_game() and home.actor.motion.grounded)
	home.apply_player_input(Vector2.RIGHT)
	for frame in 60:
		await physics_frame
		if home.actor.position.x > 1640.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.x > 1640.0 and home.actor.motion.grounded)
	assert(not home._apply_consumable([{"id": "GRASS_BRIDGE", "value": 30}], null, Vector2(1573, 490), null, 0.0))
	return true

func _sink() -> bool:
	var point := Vector2(375, 470)
	home._move_home_travelers(point, Island.ISLAND_ID)
	assert(_mix("ALC-R16", ["Geo", "Hydro"]) and home.drink_flask())
	assert(home.actor.sink_remaining > 0.0 and home.actor.motion.elevation == -Island.EntityBody.SINK_DEPTH)
	home.apply_player_input(Vector2.RIGHT)
	home.actor.apply_impulse(Vector2(100, 0), 50.0)
	for frame in 8:
		await physics_frame
	assert(home.actor.position == point and home.actor.motion.elevation == -Island.EntityBody.SINK_DEPTH)
	assert(game.save_game() and game.load_game())
	assert(home.actor.sink_remaining > 0.0 and not home.actor.motion.grounded)
	assert(home._apply_alchemy("ALC-R09"))
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 0.0 and home.actor.sink_remaining == 0.0)

	var target := home.get_natural_fauna("M_QUIET_FOX_N")
	var origin := Vector2(1290, 120)
	home._move_home_travelers(origin, Island.Meadows.LOCATION_ID)
	home._place_friend(target, origin + Vector2(0, 78), 0.0)
	assert(target.set_parameter("ai_enabled", false) and target.set_parameter("size", 1.3))
	assert(_mix("ALC-R16", ["Geo", "Hydro"]) and home._throw_flask(target.position))
	for frame in 100:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(target.sink_remaining > 0.0 and home.actor.sink_remaining == 0.0)
	target.tick_body_potions(9.0)
	assert(target.sink_remaining == 0.0 and target.motion.grounded and target.motion.elevation == 0.0)
	return true
