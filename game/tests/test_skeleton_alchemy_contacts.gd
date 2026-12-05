extends SceneTree
## Natural contacts on the authored Adventure, not spawned or reconfigured test targets.
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Meadow = Island.Meadows
var game: Node
var home: Island
var profile := "user://luna_alchemy_contacts_%d.json" % OS.get_process_id()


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
	assert(await _glow_on_native_branch())
	print("WORLD_CONTACT PASS: R08 light on original inanimate branch")
	assert(home.apply_snapshot(baseline))
	assert(await _water_and_electro_on_native_trollik())
	print("WORLD_CONTACT PASS: R02/R07 native meadow pursuer")
	assert(home.apply_snapshot(baseline))
	assert(await _cold_on_native_trollik())
	print("WORLD_CONTACT PASS: R05 native meadow pursuer")
	assert(home.apply_snapshot(baseline))
	assert(await _mori_on_native_fox())
	print("WORLD_CONTACT PASS: R13 native fox death episode")
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	quit()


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


func _move(point: Vector2) -> void:
	home._move_home_travelers(point, home._entity_location(point))


func _finish_throw() -> bool:
	for frame in 120:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			return true
	return false


func _cast_near(body: Island.EntityBody) -> bool:
	var reach: float = home.actor.foot_radius() + body.foot_radius() + 2.0
	for direction: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		var approach := body.position + direction * reach
		if home._ordinary_arrival_is_safe(Meadow.LOCATION_ID, approach, body.motion.elevation):
			home._move_home_travelers(approach, Meadow.LOCATION_ID, body.motion.elevation)
			return home._throw_flask(body.position) and await _finish_throw()
	return false


func _glow_on_native_branch() -> bool:
	var branch := home.entities.get_entity(Meadow.PLANK_ID) as Island.EntityBody
	assert(branch != null and not branch.get_parameter("alive") and not branch.emits_local_light())
	assert(_mix("Lumo", "ALC-R08") and await _cast_near(branch))
	assert(not branch.get_parameter("alive") and branch.consumable_glow_remaining > 0.0)
	await physics_frame
	assert(branch.emits_local_light() and is_instance_valid(branch._ability_glow) and branch._ability_glow.enabled)
	assert(home._alchemy_glow.remaining == 0.0)
	assert(game.save_game() and game.load_game())
	branch = home.entities.get_entity(Meadow.PLANK_ID) as Island.EntityBody
	await physics_frame
	assert(branch.emits_local_light() and not branch.get_parameter("alive"))
	assert(branch._ability_glow.enabled and home._alchemy_glow.remaining == 0.0)
	assert(_mix("Limbo", "ALC-R09") and await _cast_near(branch))
	await physics_frame
	return not branch.emits_local_light() and not branch._ability_glow.enabled \
		and not branch.get_parameter("alive") and branch.position == Meadow.PLANK_START


func _native_trollik() -> Island.EntityBody:
	return home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody


func _wait_for_pursuit(body: Island.EntityBody) -> bool:
	for frame in 30:
		await physics_frame
		if body.is_pursuing(home.actor.entity_id):
			return true
	return false


func _water_and_electro_on_native_trollik() -> bool:
	var troll := _native_trollik()
	assert(troll != null and troll.get_parameter("behavior_mode") == "CHASE")
	var relation: String = troll.get_parameter("luna_relation")
	var health: int = troll.get_parameter("health")
	var population := home.entities.count_live()
	_move(troll.position + Vector2(0, 64))
	assert(await _wait_for_pursuit(troll))
	assert(_mix("Hydro", "ALC-R02") and await _cast_near(troll))
	assert(troll.is_alchemically_wet() and troll.alchemy_pauses_pursuit())
	assert(not troll.is_pursuing(home.actor.entity_id) and troll.get_parameter("health") == health)
	assert(troll.get_parameter("behavior_mode") == "CHASE" and troll.get_parameter("luna_relation") == relation)
	assert(game.save_game() and game.load_game())
	troll = _native_trollik()
	assert(troll.is_alchemically_wet() and troll.alchemy_pauses_pursuit())
	assert(_mix("Electro", "ALC-R07") and await _cast_near(troll))
	assert(troll.get_parameter("health") < health and troll.electric_charge.get("armed") == true)
	assert(game.save_game() and game.load_game())
	troll = _native_trollik()
	assert(troll.electric_charge.get("armed") == true)
	assert(_mix("Limbo", "ALC-R09") and await _cast_near(troll))
	assert(troll.thermal_state.is_empty() and troll.electric_charge.is_empty())
	assert(troll.get_parameter("behavior_mode") == "CHASE" and troll.get_parameter("luna_relation") == relation)
	return home.entities.count_live() == population and await _wait_for_pursuit(troll)


func _cold_on_native_trollik() -> bool:
	var troll := _native_trollik()
	var speed: float = troll.get_parameter("speed")
	var normal: float = troll.movement_multiplier()
	var relation: String = troll.get_parameter("luna_relation")
	_move(troll.position + Vector2(0, 64))
	assert(await _wait_for_pursuit(troll))
	assert(_mix("Cryo", "ALC-R05") and await _cast_near(troll))
	assert(troll.thermal_state.get("mode") == "chill" and not troll.is_alchemically_frozen())
	assert(is_equal_approx(troll.movement_multiplier(), normal * 0.5))
	assert(game.save_game() and game.load_game())
	troll = _native_trollik()
	assert(troll.thermal_state.get("mode") == "chill" and is_equal_approx(troll.movement_multiplier(), normal * 0.5))
	# Keep the world running rather than editing the duration to fake expiry.
	var retreat: Vector2 = troll.position + Vector2(0, 60)
	if home._ordinary_arrival_is_safe(Meadow.LOCATION_ID, retreat):
		_move(retreat)
	for frame in 320:
		await physics_frame
		if troll.thermal_state.is_empty():
			break
	assert(troll.thermal_state.is_empty() and is_equal_approx(troll.movement_multiplier(), normal))
	return troll.get_parameter("speed") == speed and troll.get_parameter("luna_relation") == relation


func _mori_on_native_fox() -> bool:
	var fox := home.get_natural_fauna(Meadow.FOX_ID)
	assert(fox != null and fox.supports_consumable_life() and fox.get_parameter("alive"))
	var identity: String = fox.entity_id
	var population := home.entities.count_live()
	var components: Dictionary = fox.record.get_components()
	var relation: String = fox.get_parameter("luna_relation")
	assert(_mix("Mori", "ALC-R13") and not home.drink_flask())
	assert(await _cast_near(fox))
	assert(not fox.get_parameter("alive") and fox.life_suspended_remaining == 0.0)
	assert(fox.death_remaining > Island.Fauna.RESPAWN_SECONDS - 4.0 and not fox.death_episode_id.is_empty())
	var episode: String = fox.death_episode_id
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(identity)
	assert(not fox.get_parameter("alive") and fox.death_episode_id == episode)
	# Let the actual early-revival window end; do not jump the death timer.
	for frame in 220:
		await physics_frame
		if not fox.visible and not fox.is_in_early_revival_window():
			break
	assert(not fox.visible and not fox.is_in_early_revival_window() and fox.death_remaining > 0.0)
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(identity)
	return not fox.get_parameter("alive") and not fox.visible and fox.death_episode_id == episode \
		and fox.record.get_components() == components and fox.get_parameter("luna_relation") == relation \
		and home.entities.count_live() == population
