extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Outer = preload("res://scripts/skeleton/outer_routes_fixture.gd")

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
	assert(await _vortex())
	assert(_energy())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Alchemy supports: hot magma, cooled stone, climbing a tree, bridge crossing, sinking, vortex return, energy and transactional saves passed")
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

func _vortex() -> bool:
	var origin := Vector2(1680, 700)
	home._move_home_travelers(origin, Island.Meadows.LOCATION_ID)
	var fox := home.get_natural_fauna("M_QUIET_FOX_N")
	var neighbor := home.get_natural_fauna("M_QUIET_FOX_S")
	home._place_friend(fox, origin + Vector2(75, 0), 0.0)
	home._place_friend(neighbor, origin + Vector2(75, 58), 0.0)
	assert(fox.set_parameter("ai_enabled", false) and fox.set_parameter("size", 1.3))
	assert(neighbor.set_parameter("ai_enabled", false))
	assert(_mix("ALC-R42", ["Cosmo", "Limbo", "Geo"]) and home._throw_flask(fox.position))
	for frame in 140:
		await physics_frame
		if fox.vortex_captured and neighbor.vortex_captured:
			break
	assert(fox.vortex_captured and neighbor.vortex_captured)
	assert(not fox.visible and not neighbor.visible and not game._away)
	var captured_at := fox.position
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna("M_QUIET_FOX_N")
	assert(fox.vortex_captured and fox.position == captured_at and not fox.visible)
	home.alchemy_vortex.tick(18.0, home.entities.list_ids())
	assert(fox.visible and not fox.vortex_captured and fox.position == captured_at)
	assert(fox == home.get_natural_fauna("M_QUIET_FOX_N"))

	var player := home.actor
	var wand := home.wand_pair.snapshot()
	player.sprinting = true
	assert(home.drink_flask())
	assert(game._away and game.outer.hosted_entry == Outer.VORTEX_ENTRY and not player.sprinting)
	assert(game.outer.actor == player and game.outer.current_address == Outer.BLACK_VOID)
	assert(not game.outer.use_route() and not game.white_discovered)
	assert(game.save_game())
	var saved: Dictionary = game._store.read_snapshot(path)
	assert(not saved["away"] and saved["guest"].is_empty())
	game.outer.vortex_seconds = 0.04
	for frame in 12:
		await physics_frame
		if not game._away:
			break
	assert(not game._away and home.actor == player and home.actor.position.is_equal_approx(origin))
	assert(home.actor.motion.grounded and not game.white_discovered and home.wand_pair.snapshot() == wand)
	return true

func _energy() -> bool:
	var bank := Vector2(1508, 348)
	home._move_home_travelers(bank, Island.Meadows.LOCATION_ID)
	home.freeze_selected = true
	home.player_mana = 2.0
	home.player_stamina = 33.0
	assert(not home._can_freeze_creek())
	var walking_speed: float = home.actor.movement_multiplier()
	assert(_mix("ALC-R22", ["Hydro", "Electro"]) and home.drink_flask())
	assert(is_equal_approx(home.actor.movement_multiplier(), walking_speed * 2.0))
	assert(home._can_freeze_creek() and home.interact())
	assert(home.ice_remaining > 0.0 and home.player_mana == 2.0)
	home.sprint_requested = true
	home.apply_player_input(Vector2.LEFT)
	home._tick_player_effort(0.5)
	assert(home.actor.sprinting and home.player_stamina == 33.0)
	assert(game.save_game() and game.load_game())
	assert(home.actor.energy_remaining > 0.0 and home.player_stamina == 33.0)
	assert(is_equal_approx(home.player_mana, 4.0))
	assert(home._apply_alchemy("ALC-R09"))
	home._ice_duration.restore(0.0)
	assert(not home._can_freeze_creek())
	home.player_mana = 12.0
	assert(home.interact() and home.player_mana == 4.0)
	home.sprint_requested = true
	home.apply_player_input(Vector2.LEFT)
	home._tick_player_effort(0.5)
	assert(home.actor.sprinting and home.player_stamina == 24.0)
	return true
