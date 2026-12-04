extends SceneTree
## Optional world-context checks, distinct from isolated recipe/physics tests.
## Each case restores the same authored world; no animals or puzzle props are
## spawned, relocated or given new behavior to satisfy a recipe.

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Meadow = Island.Meadows
const Edge = Island.Edge
var path := "user://luna_alchemy_contexts_%d.json" % OS.get_process_id()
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
	# Late inventory fixture only; the world itself is the original Adventure.
	home.mia_experienced = true
	home.flask_state = 1
	var baseline: Dictionary = home.make_snapshot()
	var cases: Array[Callable] = [_ghost_roots, _roots_on_trollik, _sink_on_trollik,
		_garden_and_healing, _magnetic_branch, _wind_on_meadow_branch, _stone_in_mountain_wind,
		_vortex_native_fox, _dormancy_on_meadow_fox, _sleep_on_meadow_fox_and_luna,
		_animation_on_city_umbrella, _meadow_branch_defends_luna,
		_energy_and_world_haste, _night_at_station, _size_at_great_tree,
		_long_ice_crossing, _long_air_route, _cave_temporary_supports, _magma_on_shallow_bed,
		_bubble_retreat, _spatial_glitch_meadow, _fog_on_trollik,
		_phase_bridge_crossing]
	var failures: Array[String] = []
	for check in cases:
		var name := String(check.get_method())
		if not home.apply_snapshot(baseline):
			failures.append(name + ": baseline restore")
			# A broken baseline cannot be used for any independent case.
			break
		var passed: Variant = await check.call()
		if passed == true:
			print("WORLD_ALCHEMY PASS: " + name)
		else:
			failures.append(name)
			print("WORLD_ALCHEMY FAIL: " + name)
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	if not failures.is_empty():
		printerr("WORLD_ALCHEMY failures: " + ", ".join(failures))
		quit(1)
		return
	print("World alchemy: all %d independent contexts passed" % cases.size())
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


func _move(point: Vector2) -> void:
	home._move_home_travelers(point, home._entity_location(point))


func _walk(point: Vector2, frames: int = 150) -> bool:
	for frame in frames:
		var offset: Vector2 = point - home.actor.position
		if offset.length() <= 4.0:
			break
		home.apply_player_input(offset.limit_length(12.0) / 12.0)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return home.actor.position.distance_to(point) <= 4.0


func _land() -> bool:
	for frame in 150:
		if home.actor.motion.grounded:
			return true
		await physics_frame
	return false


func _portion() -> bool:
	for frame in 120:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			return true
	return false


func _ghost_roots() -> bool:
	var outside := Vector2(1840, 265)
	var inside := Island.Mountain.CAMERA_POINT
	_move(outside)
	var luna := home.actor as Island.EntityBody
	var rights: Dictionary = home.access.snapshot()
	var count := home.entities.count_live()
	assert(luna.body_size == 1.0 and not home.highland.camera_owned)
	assert(not luna._clear_step(inside, 0.0), "M2: ordinary roots must remain solid")
	assert(_mix("ALC-R29", ["Limbo", "Mori"]) and home.drink_flask())
	assert(luna.ghost_phased and luna._clear_step(inside, 0.0))
	assert(await _walk(inside) and await _land())
	assert(luna.ghost_phased and home._highland_action() == "Взять Камеру")
	assert(home.interact() and home.highland.camera_owned)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(luna.ghost_phased and luna.body_size == 1.0 and home.highland.camera_owned)
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(not luna.ghost_phased and not luna._clear_step(outside, 0.0))
	# Longer Spirit uses the same law, including safe deferred clearing while
	# overlapping a root. It does not create an alternate address.
	assert(_mix("ALC-R39", ["Eterna", "Mori", "Tempo"]) and home.drink_flask())
	assert(luna.ghost_remaining == 32.0)
	var overlap := Vector2(1807, 265)
	assert(await _walk(overlap))
	assert(not luna.fits_walls_at(luna.position, luna.motion.elevation, luna.foot_radius()))
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(luna.ghost_phased and luna.ghost_remaining == 0.0)
	assert(await _walk(outside) and await _land())
	assert(not luna.ghost_phased and luna.body_size == 1.0 and luna.recoveries == 0)
	assert(luna.location_id == Meadow.LOCATION_ID and home.highland.camera_owned)
	assert(home._highland_action().is_empty() and home.entities.count_live() == count)
	return home.access.snapshot() == rights


func _roots_on_trollik() -> bool:
	var troll := home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody
	assert(troll != null and troll.get_parameter("behavior_mode") == "CHASE")
	_move(troll.position + Vector2(0, 64))
	var id := troll.entity_id
	var behavior: String = troll.get_parameter("behavior_mode")
	assert(_mix("ALC-R06", ["Flora"]) and home._throw_flask(troll.position))
	assert(await _portion())
	# R06 is an area effect, not a single-target projectile. The caster
	# is inside its radius on this close approach, and is rooted as well.
	assert(troll.root_remaining > 0.0, "R06 missed the natural trollik")
	assert(home.actor.root_remaining > 0.0, "R06 must also root the nearby caster")
	var held := troll.position
	assert(game.save_game() and game.load_game())
	troll = home.entities.get_entity(id) as Island.EntityBody
	for frame in 12:
		await physics_frame
		assert(troll.position.is_equal_approx(held))
	# Natural release must restore the same creature, not spawn a substitute.
	for frame in 300:
		await physics_frame
		if troll.root_remaining <= 0.0:
			break
	assert(troll.root_remaining <= 0.0)
	assert(troll.get_parameter("behavior_mode") == behavior)
	assert(home.actor.root_remaining <= 0.0)
	return troll.entity_id == id


func _sink_on_trollik() -> bool:
	# A fresh baseline separates the single-target recipe from the area
	# effect. No target is relocated or its pursuit disabled.
	var troll := home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody
	assert(troll != null and troll.get_parameter("behavior_mode") == "CHASE")
	_move(troll.position + Vector2(0, 64))
	var id := troll.entity_id
	var behavior: String = troll.get_parameter("behavior_mode")
	assert(_mix("ALC-R16", ["Geo", "Hydro"]) and home._throw_flask(troll.position))
	assert(await _portion())
	assert(troll.sink_remaining > 0.0 and home.actor.sink_remaining == 0.0)
	var sunk := troll.position
	assert(game.save_game() and game.load_game())
	troll = home.entities.get_entity(id) as Island.EntityBody
	assert(troll.sink_remaining > 0.0 and troll.position.is_equal_approx(sunk))
	for frame in 300:
		await physics_frame
		if troll.sink_remaining <= 0.0:
			break
	assert(troll.sink_remaining <= 0.0 and troll.motion.grounded)
	return troll.entity_id == id and troll.get_parameter("behavior_mode") == behavior


func _garden_and_healing() -> bool:
	var troll := home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody
	_move(troll.position + Vector2(0, 62))
	var relation: String = troll.get_parameter("luna_relation")
	var behavior: String = troll.get_parameter("behavior_mode")
	# Fixture damage uses the same nonlethal health contract as impact.
	home.actor.take_nonlethal_damage(40)
	troll.take_nonlethal_damage(25)
	var luna_health: int = home.actor.get_parameter("health")
	var troll_health: int = troll.get_parameter("health")
	assert(_mix("ALC-R33", ["Eterna", "Hydro", "Flora"]) and home.drink_flask())
	assert(troll.garden_calm and troll.alchemy_pauses_pursuit())
	assert(game.save_game() and game.load_game())
	troll = home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody
	for frame in 90:
		await physics_frame
		if home.actor.get_parameter("health") > luna_health and troll.get_parameter("health") > troll_health:
			break
	assert(home.actor.get_parameter("health") > luna_health and troll.get_parameter("health") > troll_health)
	assert(troll.get_parameter("luna_relation") == relation and troll.get_parameter("behavior_mode") == behavior)
	var before: int = home.actor.get_parameter("health")
	assert(_mix("ALC-R12", ["Eterna"]) and home.drink_flask())
	assert(home.actor.get_parameter("health") > before and home.actor.alchemy_regen_remaining > 0.0)
	assert(_mix("ALC-R38", ["Eterna", "Lumo", "Amora"]) and home.drink_flask())
	assert(home.actor.angel_remaining > 0.0 and home._alchemy_glow.remaining > 0.0)
	assert(home.actor.alchemy_regen_remaining > 0.0)
	return home.social.meetings.is_empty()


func _magnetic_branch() -> bool:
	var branch := home.entities.get_entity(Meadow.PLANK_ID) as Island.EntityBody
	assert(branch != null and branch.position == Meadow.PLANK_START)
	var origin := branch.position - Vector2(64, 0)
	_move(origin)
	var gap := branch.position.distance_to(origin)
	assert(_mix("ALC-R19", ["Geo", "Electro"]) and home.drink_flask())
	for frame in 80:
		await physics_frame
		if branch.position.distance_to(origin) < gap - 12.0:
			break
	assert(branch.position.distance_to(origin) < gap - 12.0)
	assert(branch.motion.grounded and branch._current_water() == null)
	assert(home._plank_surface.is_empty() and branch.get_parameter("pickable"))
	assert(game.save_game() and game.load_game())
	assert(home.actor.magnet_remaining > 0.0)
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	return home.actor.magnet_remaining == 0.0


func _vortex_native_fox() -> bool:
	var fox := home.entities.get_entity(Meadow.FOX_ID) as Island.EntityBody
	assert(fox != null and Meadow.M2.has_point(fox.position))
	var id := fox.entity_id
	var count := home.entities.count_live()
	# Record its first grounded sample, then throw from close enough that the
	# potion hits the small moving body instead of landing on a distant bank.
	assert(await _wait_phase_tick(1))
	var approach := fox.position + Vector2(0, 20)
	assert(home._ordinary_arrival_is_safe(Meadow.LOCATION_ID, approach))
	_move(approach)
	assert(_mix("ALC-R42", ["Cosmo", "Limbo", "Geo"]) and home._throw_flask(fox.position))
	for frame in 150:
		await physics_frame
		if fox.vortex_captured:
			break
	assert(fox.vortex_captured and not fox.visible and not game._away)
	var captured_at := fox.position
	assert(game.save_game() and game.load_game())
	fox = home.entities.get_entity(id) as Island.EntityBody
	assert(fox.vortex_captured and fox.position == captured_at)
	assert(await _wait_phase_tick(home._phase_history._tick + 1))
	assert(home._phase_history.past_position(id, fox.get_instance_id(), home._phase_scene(fox.position), 1).is_finite(),
		"R42: the sample before capture should still be available")
	assert(await _wait_phase_tick(home._phase_history._tick + 1))
	assert(fox.vortex_captured)
	assert(not home._phase_history.past_position(id, fox.get_instance_id(), home._phase_scene(fox.position), 1).is_finite(), "R42: captured seconds must not inherit the last grounded sample")
	assert(game.save_game() and game.load_game())
	fox = home.entities.get_entity(id) as Island.EntityBody
	assert(fox.vortex_captured and not home._phase_history.past_position(id, fox.get_instance_id(), home._phase_scene(fox.position), 1).is_finite())
	for frame in 360:
		await physics_frame
		if not fox.vortex_captured:
			break
	assert(not fox.vortex_captured and fox.visible and fox.get_parameter("alive"))
	assert(home.entities.count_live() == count and not game.white_discovered and not game._away)
	return fox.entity_id == id and fox.location_id == Meadow.LOCATION_ID


func _dormancy_on_meadow_fox() -> bool:
	var fox := home.get_natural_fauna(Meadow.FOX_ID)
	assert(fox != null and fox.can_suspend_life() and Meadow.M2.has_point(fox.position))
	var identity: String = fox.entity_id
	var population := home.entities.count_live()
	var relation: String = fox.get_parameter("luna_relation")
	# A short cast is needed to hit the small body before the potion arcs over it.
	var approach := fox.position + Vector2(0, 20)
	assert(home._ordinary_arrival_is_safe(Meadow.LOCATION_ID, approach))
	_move(approach)
	assert(_mix("ALC-R28", ["Tempo", "Mori"]))
	assert(not home.drink_flask() and home.actor.get_parameter("alive"))
	assert(home._throw_flask(fox.position) and await _portion())
	assert(fox.visible and not fox.get_parameter("alive") and fox.life_suspended_remaining > 0.0)
	assert(fox.death_remaining == 0.0 and game.ecology.episodes.is_empty())
	var held_at: Vector2 = fox.position
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(identity)
	assert(fox.visible and fox.position == held_at and fox.life_suspended_remaining > 0.0)
	assert(_mix("ALC-R09", ["Limbo"]) and home._throw_flask(fox.position) and await _portion())
	assert(fox.get_parameter("alive") and fox.life_suspended_remaining == 0.0 and fox.death_remaining == 0.0)
	return fox.get_parameter("luna_relation") == relation and home.entities.count_live() == population


func _sleep_on_meadow_fox_and_luna() -> bool:
	var fox := home.get_natural_fauna(Meadow.FOX_ID)
	var identity: String = fox.entity_id
	var health: int = fox.get_parameter("health")
	var approach := fox.position + Vector2(0, 20)
	assert(home._ordinary_arrival_is_safe(Meadow.LOCATION_ID, approach))
	_move(approach)
	assert(_mix("ALC-R45", ["Tempo", "Limbo"]) and not home._alchemy_panel._try.disabled)
	assert(home._throw_flask(fox.position) and await _portion())
	assert(fox.get_parameter("asleep") and fox.get_parameter("alive") and fox.visible)
	assert(fox.life_suspended_remaining == 0.0 and fox.death_remaining == 0.0)
	var asleep_at: Vector2 = fox.position
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(identity)
	assert(fox.sleep_remaining > 0.0 and fox.position == asleep_at)
	assert(_mix("ALC-R09", ["Limbo"]) and home._throw_flask(fox.position) and await _portion())
	assert(not fox.get_parameter("asleep") and fox.get_parameter("alive"))
	assert(fox.get_parameter("health") == health and game.ecology.episodes.is_empty())
	assert(_mix("ALC-R45", ["Limbo", "Tempo"]) and home.drink_flask())
	assert(home.actor.sleep_remaining <= 4.0 and not home.actor.accepts_player_input())
	var before: Vector2 = home.actor.position
	assert(game.save_game() and game.load_game() and home.actor.get_parameter("asleep"))
	for frame in 15:
		home.apply_player_input(Vector2.RIGHT, true)
		await physics_frame
	assert(home.actor.position == before and home.actor.motion.grounded)
	for frame in 150:
		if home.actor.accepts_player_input():
			break
		await physics_frame
	assert(home.actor.accepts_player_input() and home.actor.get_parameter("alive"))
	return await _walk(before + Vector2(20, 0)) and home.actor.recoveries == 0


func _animation_on_city_umbrella() -> bool:
	var city := Island.City
	var umbrella := home.entities.get_entity(city.UMBRELLA) as Island.EntityBody
	var ray := home.entities.get_entity(city.RAY) as Island.EntityBody
	var initial := umbrella.position
	var health: int = home.actor.get_parameter("health")
	var source := initial + Vector2(0, 21)
	assert(home._ordinary_arrival_is_safe(city.CITY_ID, source))
	_move(source)
	assert(_mix("ALC-R31", ["Eterna", "Amora"]) and home._throw_flask(umbrella.position) and await _portion())
	assert(umbrella.alchemy_disposition.get("mode") == "COMPANION")
	# Give the item time to reach its normal following distance. In this
	# street nobody is pursuing Luna, including the resting ray.
	assert(await _walk(source + Vector2(40, 0)))
	for frame in 27:
		await physics_frame
	assert(umbrella.position.distance_to(initial) > 10.0)
	assert(umbrella.alchemy_disposition["cooldown"] == 0.0 and home.actor._impulse_velocity == Vector2.ZERO)
	assert(game.save_game() and game.load_game())
	umbrella = home.entities.get_entity(city.UMBRELLA)
	ray = home.entities.get_entity(city.RAY)
	assert(umbrella.alchemy_disposition.get("mode") == "COMPANION")
	assert(_mix("ALC-R32", ["Eterna", "Odio"]) and home._throw_flask(umbrella.position) and await _portion())
	assert(umbrella.alchemy_disposition.get("mode") == "UMBRELLA")
	for frame in 210:
		if umbrella.alchemy_disposition["cooldown"] > 0.0:
			break
		await physics_frame
	assert(umbrella.alchemy_disposition["cooldown"] > 0.0)
	assert(umbrella._alchemy_social_target() != home.actor and home.actor._impulse_velocity == Vector2.ZERO)
	var bench := home.entities.get_entity(city.BENCH) as Island.EntityBody
	assert(ray._impulse_velocity.length() > 0.0 or bench._impulse_velocity.length() > 0.0)
	assert(ray.get_parameter("alive") and home.actor.get_parameter("health") == health)
	assert(game.save_game() and game.load_game())
	umbrella = home.entities.get_entity(city.UMBRELLA)
	assert(umbrella.alchemy_disposition.get("mode") == "UMBRELLA" and umbrella.get_parameter("alive"))
	return umbrella.alchemy_disposition["original_alive"] and umbrella.location_id == city.CITY_ID


func _meadow_branch_defends_luna() -> bool:
	var id := Meadow.PLANK_ID
	var branch := home.entities.get_entity(id) as Island.EntityBody
	var trollik := home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody
	assert(not branch.get_parameter("alive") and trollik.get_parameter("behavior_mode") == "CHASE")
	var original_health: int = branch.get_parameter("health")
	_move(Meadow.PLANK_START + Vector2(0, 21))
	assert(home.interact() and branch.is_carried())
	for point in [Vector2(1377, 435), Vector2(1377, 597), Vector2(1900, 597), Vector2(1900, 410)]:
		assert(await _walk(point, 300) and home.actor.motion.grounded)
	assert(home.actor.try_place_carried(Vector2(1890, 385), 0.0))
	assert(_mix("ALC-R31", ["Eterna", "Amora"]) and home._throw_flask(branch.position) and await _portion())
	assert(branch.get_parameter("alive") and branch.alchemy_disposition.get("mode") == "COMPANION")
	for frame in 150:
		if branch.alchemy_disposition["cooldown"] > 0.0:
			break
		await physics_frame
	assert(trollik.is_pursuing(home.actor.entity_id) and branch.alchemy_disposition["cooldown"] > 0.0)
	assert(trollik._impulse_velocity.dot(trollik.position - home.actor.position) > 0.0)
	assert(home.actor._impulse_velocity == Vector2.ZERO and home._plank_surface.is_empty())
	assert(game.save_game() and game.load_game())
	branch = home.entities.get_entity(id)
	assert(branch.get_parameter("alive") and not branch.alchemy_disposition["original_alive"])
	var lived_for: float = branch.alchemy_disposition["remaining"]
	assert(_mix("ALC-R14", ["Amora"]) and await _cast_at_branch(branch))
	assert(branch.alchemy_social_mode() == "CHARM" and branch.alchemy_disposition["remaining"] < lived_for)
	var snapshot: Dictionary = home.make_snapshot()
	var saved_branch: Dictionary = snapshot["entities"].filter(func(entry): return entry["id"] == id)[0]
	var saved_mood: float = saved_branch["alchemy_disposition"]["attitude"]["remaining"]
	await physics_frame
	await physics_frame
	assert(saved_branch["alchemy_disposition"]["attitude"]["remaining"] == saved_mood)
	assert(branch.alchemy_disposition["attitude"]["remaining"] < saved_mood)
	assert(game.save_game() and game.load_game())
	branch = home.entities.get_entity(id)
	assert(branch.alchemy_social_mode() == "CHARM" and not branch.alchemy_disposition["original_alive"])
	assert(_mix("ALC-R09", ["Limbo"]) and await _cast_at_branch(branch))
	assert(not branch.get_parameter("alive") and branch.alchemy_disposition.is_empty())
	return branch.get_parameter("health") == original_health and branch.get_parameter("pickable")


func _cast_at_branch(branch: Island.EntityBody) -> bool:
	for direction: Vector2 in [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT, Vector2.UP]:
		var approach := branch.position + direction * 26.0
		if home._ordinary_arrival_is_safe(Meadow.LOCATION_ID, approach):
			_move(approach)
			return home._throw_flask(branch.position) and await _portion()
	return false


func _wind_on_meadow_branch() -> bool:
	var branch := home.entities.get_entity(Meadow.PLANK_ID) as Island.EntityBody
	assert(branch != null and branch.position == Meadow.PLANK_START)
	var origin := branch.position + Vector2(64, 0)
	assert(home._ordinary_arrival_is_safe(Meadow.LOCATION_ID, origin))
	_move(origin)
	var start := branch.position
	var mass := branch._total_mass()
	assert(_mix("ALC-R04", ["Anemo"]))
	home.apply_player_input(Vector2.LEFT)
	await physics_frame
	await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.crystal_observer.facing == Vector2.LEFT and home.drink_flask())
	assert(branch._impulse_velocity.x < 0.0)
	for frame in 20:
		await physics_frame
	assert(start.x - branch.position.x > 3.0 and branch.motion.grounded)
	var moved := branch.position
	assert(game.save_game() and game.load_game())
	branch = home.entities.get_entity(Meadow.PLANK_ID) as Island.EntityBody
	assert(branch.position == moved and is_equal_approx(branch._total_mass(), mass))
	return branch.get_parameter("pickable") and home._plank_surface.is_empty() and home.actor.recoveries == 0


func _stone_in_mountain_wind() -> bool:
	var wind := Island.Mountain.WIND.get_center()
	assert(home._has_valley_wind() and home._ordinary_arrival_is_safe(Island.Mountain.UPDRAFT, wind))
	_move(wind)
	var baseline: Dictionary = home.make_snapshot()
	for frame in 15:
		await physics_frame
	var drift := home.actor.position.x - wind.x
	assert(drift > 3.0, "R01: the native H1 current must move Luna before drinking")
	assert(home.apply_snapshot(baseline))
	var mass := home.actor._total_mass()
	assert(_mix("ALC-R01", ["Geo"]) and home.drink_flask())
	assert(game.save_game() and game.load_game())
	assert(home.actor.stone_remaining > 0.0 and home.actor._total_mass() > mass)
	for frame in 15:
		await physics_frame
	assert(home.actor.position.x - wind.x < drift * 0.5)
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(home.actor.stone_remaining == 0.0 and is_equal_approx(home.actor._total_mass(), mass))
	assert(home._has_valley_wind() and home.actor.recoveries == 0)
	return home.actor.location_id == Island.Mountain.UPDRAFT


func _energy_and_world_haste() -> bool:
	var start := Vector2(3710, 1285)
	_move(start)
	home.edge.elapsed = Edge.INTACT_SECONDS - 0.7
	home._tick_edge(0.0)
	assert(home._surfaces.has(Edge.CYCLE_SPAN) and not home.edge.time_owned)
	assert(_mix("ALC-R22", ["Hydro", "Electro"]) and home.drink_flask())
	for frame in 40:
		if home.actor.position.y >= 1430.0:
			break
		home.apply_player_input(Vector2.DOWN)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.y >= 1430.0 and home.actor.motion.grounded, "Q23: energy did not cross the remaining intact window")
	assert(home.edge.elapsed < Edge.INTACT_SECONDS and home.edge.elapsed > Edge.INTACT_SECONDS - 0.7)
	assert(home._edge_action() == "Взять Кнопку времени" and home.interact())
	assert(game.save_game() and game.load_game() and home.edge.time_owned)
	for frame in 60:
		await physics_frame
		if not home._surfaces.has(Edge.CYCLE_SPAN):
			break
	assert(not home._surfaces.has(Edge.CYCLE_SPAN))
	assert(_mix("ALC-R27", ["Electro", "Tempo"]) and home.drink_flask())
	var before: float = home.edge.elapsed
	var remaining: float = home._world_haste.remaining
	for frame in 12:
		await physics_frame
	assert(is_equal_approx(home.edge.elapsed - before, (remaining - home._world_haste.remaining) * 2.0))
	assert(game.save_game() and game.load_game() and home._world_haste.remaining > 0.0)
	for frame in 250:
		await physics_frame
		if home._surfaces.has(Edge.CYCLE_SPAN):
			break
	assert(home._surfaces.has(Edge.CYCLE_SPAN))
	assert(await _walk(start) and home.actor.motion.grounded)
	assert(home.edge.time_owned and home.actor.recoveries == 0)
	return home._edge_action() != "Взять Кнопку времени"


func _night_at_station() -> bool:
	# Owned flute models a returning visitor. Night supplies a real phase;
	# the player must still deliberately perform the already known melody.
	home.flute_owned = true
	_move(Island.City.MEADOWS_STATION)
	assert(home.world_clock.set_time_of_day(12 * 60))
	assert(home.perform_music(Island.Music.PHRASES["M02"]) and home.ghost_offer.is_empty())
	assert(_mix("ALC-R30", ["Limbo", "Lumo"]) and home.drink_flask())
	assert(home.world_clock.phase() == Island.WorldClock.Phase.NIGHT and home.ghost_offer.is_empty())
	assert(game.save_game() and game.load_game())
	assert(home.world_clock.phase() == Island.WorldClock.Phase.NIGHT)
	assert(home.perform_music(Island.Music.PHRASES["M02"]))
	assert(home.ghost_offer == Meadow.LOCATION_ID and not game._away)
	assert(not home.highland.camera_owned and not game.white_discovered)
	return true


func _size_at_great_tree() -> bool:
	var start := Vector2(1770, 345)
	var pocket := Island.Mountain.CAMERA_POINT
	_move(start)
	var luna := home.actor as Island.EntityBody
	var mass := luna._total_mass()
	var rights: Dictionary = home.access.snapshot()
	assert(_mix("ALC-R44", ["Cosmo", "Eterna"]) and home.drink_flask())
	assert(luna.body_size > 1.0 and is_equal_approx(luna._total_mass(), mass))
	assert(not luna._clear_step(pocket, 0.0))
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(luna.body_size == 1.0)
	assert(_mix("ALC-R26", ["Cosmo", "Geo"]) and home.drink_flask())
	assert(luna.body_size > 1.0 and luna._total_mass() > mass)
	assert(not luna._clear_step(pocket, 0.0))
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(_mix("ALC-R43", ["Cosmo", "Limbo"]) and home.drink_flask())
	assert(luna.body_size == 0.5 and await _walk(pocket))
	assert(luna.motion.grounded and home._highland_action() == "Взять Камеру")
	assert(home.interact() and home.highland.camera_owned)
	assert(await _walk(Vector2(1770, 312)))
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(luna.body_size == 0.5 and luna.potion_size_remaining == 0.0)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(luna.body_size == 0.5 and luna.potion_size_remaining == 0.0)
	assert(await _walk(start))
	assert(luna.body_size == 1.0 and luna.recoveries == 0 and home.highland.camera_owned)
	return home.access.snapshot() == rights


func _long_ice_crossing() -> bool:
	var west := Vector2(1480, 348)
	var east := Vector2(1660, 348)
	var water := Meadow.ICE_BOUNDS.get_center()
	_move(west)
	assert(_mix("ALC-R20", ["Hydro", "Cryo"]) and home._throw_flask(water))
	assert(await _portion() and home.ice_remaining > 0.0)
	var normal := home.ice_remaining
	assert(_mix("ALC-R37", ["Hydro", "Cryo", "Tempo"]) and home._throw_flask(water))
	assert(await _portion() and home.ice_remaining > normal)
	assert(home._surfaces.has(Meadow.ICE_SURFACE))
	assert(await _walk(water) and home.actor.motion.grounded)
	assert(game.save_game() and game.load_game() and home.actor.motion.grounded)
	assert(await _walk(east) and home.actor.motion.grounded)
	assert(await _walk(west) and home.actor.motion.grounded)
	assert(home.ice_remaining > normal and home.actor.recoveries == 0)
	assert(_mix("ALC-R03", ["Pyro"]) and home._throw_flask(water))
	assert(await _portion() and home.ice_remaining == 0.0)
	assert(not home._surfaces.has(Meadow.ICE_SURFACE))
	# Existing dry detour remains available after either ice recipe melts.
	for point in [Vector2(1377, 348), Vector2(1377, 597), Vector2(1900, 597), Vector2(1900, 348), east]:
		assert(await _walk(point, 240) and home.actor.motion.grounded)
	return home.actor.recoveries == 0 and home.actor._current_water() == null


func _long_air_route() -> bool:
	var start := Vector2(1970, 1840)
	var high := Vector2(2020, 1848)
	home._move_home_travelers(start, Island.Mountain.SKY, 18.0)
	var luna := home.actor as Island.EntityBody
	assert(_mix("ALC-R24", ["Pyro", "Anemo"]) and home.drink_flask())
	assert(luna.jet_remaining == 12.0)
	assert(_mix("ALC-R34", ["Pyro", "Anemo", "Tempo"]) and home.drink_flask())
	assert(luna.jet_remaining == 30.0 and luna.has_potion_flight())
	luna.thrust_requested = true
	for frame in 60:
		await physics_frame
		if luna.motion.elevation > 56.0:
			break
	assert(luna.motion.elevation > 56.0)
	luna.thrust_requested = false
	assert(await _walk(high))
	assert(await _land() and luna.motion.elevation == 48.0)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(luna.jet_remaining > 12.0)
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(not luna.can_fly())
	assert(_mix("ALC-R25", ["Anemo", "Cosmo"]) and home.drink_flask())
	assert(luna.glide_remaining == 14.0)
	assert(_mix("ALC-R35", ["Anemo", "Cosmo", "Tempo"]) and home.drink_flask())
	assert(luna.glide_remaining == 36.0 and not luna.can_fly())
	assert(await _land() and luna.motion.elevation == 48.0)
	assert(await _walk(start))
	assert(await _land() and luna.motion.elevation == 18.0)
	assert(luna.glide_remaining > 14.0 and luna.recoveries == 0)
	return luna.location_id == Island.Mountain.SKY


func _cave_temporary_supports() -> bool:
	# Lower dry W2 shelf: no invented bridge over the water. Both surfaces
	# are real short-lived footholds on the original supported floor.
	var center := Vector2(1980, 865)
	var side := center - Vector2(32, 0)
	_move(center)
	assert(_mix("ALC-R17", ["Geo", "Pyro"]) and home.drink_flask())
	assert(not home.actor.motion._has_support(center, 5.0, home._surfaces, false))
	assert(await _walk(side))
	for frame in 150:
		await physics_frame
		if home.actor.motion._has_support(center, 5.0, home._surfaces, false):
			break
	assert(home.actor.motion._has_support(center, 5.0, home._surfaces, false))
	assert(await _walk(center) and home.actor.motion.elevation == 5.0)
	assert(await _walk(side) and await _land() and home.actor.motion.elevation == 0.0)
	var tree := Vector2(1980, 910)
	assert(await _walk(tree))
	assert(_mix("ALC-R18", ["Geo", "Flora"]) and home.drink_flask())
	assert(home.actor.motion._has_support(tree, 22.0, home._surfaces, false))
	assert(not home.actor.motion._has_support(tree, 22.0, home._decks, true))
	home.actor.jump()
	assert(await _land() and home.actor.motion.elevation == 22.0)
	assert(game.save_game() and game.load_game() and home.actor.motion.elevation == 22.0)
	assert(await _walk(Vector2(2020, 910)) and await _land())
	return home.actor.motion.elevation == 0.0 and home.actor.recoveries == 0


func _magma_on_shallow_bed() -> bool:
	var shallow := Vector2(1890, 862)
	var stretch := Vector2(1876, 862)
	var bank := Vector2(1940, 862)
	var far_bank := Vector2(1760, 862)
	assert(home.alchemy_supports.plan("MAGMA", Island.MiaLab.DEEP.get_center(), -24.0, 24.0).is_empty())
	assert(home.alchemy_supports.plan("MAGMA", Vector2(1869, 862), -4.0, 24.0).is_empty())
	_move(Vector2(2040, 862))
	assert(_mix("ALC-R17", ["Geo", "Pyro"]) and home._throw_flask(shallow) and await _portion())
	assert(await _walk(Vector2(2020, 862)))
	assert(home._throw_flask(shallow) and await _portion())
	var patches: Array[Dictionary] = home.alchemy_supports.snapshot()
	assert(patches.size() == 2)
	assert(patches.all(func(patch): return patch["height"] == -4.0 and patch["cool"] > 0.0))
	assert(not home.actor.motion._has_support(stretch, 1.0, home._surfaces, false))
	assert(game.save_game() and game.load_game())
	assert(home.alchemy_supports.snapshot() == patches)
	assert(await _walk(bank))
	for frame in 150:
		if home.actor.motion._has_support(stretch, 1.0, home._surfaces, false):
			break
		await physics_frame
	assert(home.actor.motion._has_support(stretch, 1.0, home._surfaces, false))
	assert(await _walk(stretch) and home.actor.motion.grounded)
	assert(home.actor.motion.elevation == 1.0 and home.actor._is_dry(home.actor.position, 1.0))
	assert(game.save_game() and game.load_game() and home.actor.motion.elevation == 1.0)
	home.apply_player_input(Vector2.LEFT, true)
	assert(await _walk(far_bank) and await _land() and home.actor.motion.elevation == 0.0)
	home.apply_player_input(Vector2.RIGHT, true)
	assert(await _walk(stretch) and await _land() and home.actor.motion.elevation == 1.0)
	assert(await _walk(bank) and await _land() and home.actor.motion.elevation == 0.0)
	return home.actor.recoveries == 0 and not home.actor.motion._has_support(stretch, 1.0, home._decks, true)


func _bubble_retreat() -> bool:
	var start := Island.Tunnel.W1_RETURN
	_move(start)
	var luna := home.actor as Island.EntityBody
	assert(not luna.can_swim() and home._tunnel_action().is_empty())
	assert(_mix("ALC-R21", ["Anemo", "Hydro"]) and home.drink_flask())
	assert(luna.can_swim() and not home._bubble_started)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	home.apply_player_input(Vector2.DOWN)
	for frame in 180:
		await physics_frame
		if home._tunnel_action() == "Нырнуть в тоннель":
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home._bubble_started and home._tunnel_action() == "Нырнуть в тоннель")
	assert(home.interact() and luna.location_id == Island.Tunnel.LOCATION_ID)
	home.apply_player_input(Vector2.RIGHT)
	for frame in 100:
		await physics_frame
		if not luna._is_dry(luna.position, luna.motion.elevation):
			break
	home.apply_player_input(Vector2.ZERO)
	assert(not luna._is_dry(luna.position, luna.motion.elevation))
	# Deliberate cancellation in water must recover on the reached side,
	# never grant the far-side exit or permanent swimming.
	assert(_mix("ALC-R09", ["Limbo"]) and home.drink_flask())
	assert(not luna.can_swim() and luna.motion.grounded)
	assert(Island.Tunnel.WEST.has_point(luna.position) and luna.location_id == Island.Tunnel.LOCATION_ID)
	assert(await _walk(Island.Tunnel.WEST_EXIT))
	assert(home.interact() and luna._is_dry(luna.position, luna.motion.elevation))
	return luna.location_id != Island.Tunnel.LOCATION_ID and not luna.can_swim()


func _spatial_glitch_meadow() -> bool:
	var start := Vector2(1840, 350)
	_move(start)
	var count := home.entities.count_live()
	var rights: Dictionary = home.access.snapshot()
	var address: String = home.actor.location_id
	assert(_mix("ALC-R41", ["Cosmo", "Electro"]))
	for attempt in 3:
		var old: Vector2 = home.actor.position
		var view: Rect2 = home.spatial_shift.visible_world()
		assert(home.drink_flask())
		assert(old.distance_to(home.actor.position) >= home.SpatialShift.MIN_SHIFT)
		assert(home.actor.location_id == address and home.actor.motion.grounded)
		assert(home.actor._is_dry(home.actor.position, home.actor.motion.elevation))
		assert(home.actor.fits_walls_at(home.actor.position, home.actor.motion.elevation, home.actor.foot_radius()))
		assert(view.has_point(home.actor.position - Vector2(0, home.actor.motion.elevation)))
		assert(home.actor.motion._has_support(home.actor.position, home.actor.motion.elevation, home._decks, true))
	assert(game.save_game() and game.load_game())
	assert(not home.highland.camera_owned and home.entities.count_live() == count)
	return home.access.snapshot() == rights and home.actor.location_id == address


func _wait_phase_tick(target: int) -> bool:
	for frame in 2400:
		if home._phase_history._tick >= target:
			return true
		await physics_frame
	return false


func _fog_on_trollik() -> bool:
	var troll := home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody
	assert(troll != null and troll.get_parameter("behavior_mode") == "CHASE")
	var identity := troll.entity_id
	var relation: String = troll.get_parameter("luna_relation")
	var behavior: String = troll.get_parameter("behavior_mode")
	_move(troll.position + Vector2(0, 64))
	assert(not home.mist.obscures(troll, home.actor))
	assert(_mix("ALC-R23", ["Hydro", "Pyro"]) and home.drink_flask())
	await physics_frame
	await physics_frame
	assert(home.mist.obscures(troll, home.actor) and troll.luna_obscured)
	assert(game.save_game() and game.load_game())
	troll = home.entities.get_entity(identity) as Island.EntityBody
	assert(home.mist.obscures(troll, home.actor))
	for frame in 480:
		await physics_frame
		if home.mist.snapshot().is_empty():
			break
	assert(home.mist.snapshot().is_empty())
	await physics_frame
	assert(not troll.luna_obscured and not home.mist.obscures(troll, home.actor))
	assert(troll.entity_id == identity and troll.get_parameter("luna_relation") == relation)
	return troll.get_parameter("behavior_mode") == behavior


func _phase_bridge_crossing() -> bool:
	# Same authored M1 creek as the ice case: no new surface fixture or object.
	var west := Vector2(1480, 348)
	var east := Vector2(1660, 348)
	var water := Vector2(Meadow.CREEK.get_center().x, 348)
	_move(west)
	var rights: Dictionary = home.access.snapshot()
	var count := home.entities.count_live()
	var id: String = home.actor.entity_id
	assert(_mix("ALC-R40", ["Geo", "Hydro", "Flora"]))
	assert(not home.drink_flask(), "R40 is a medium effect, not a self buff")
	assert(await _wait_phase_tick(home._phase_history._tick + 1))
	var bank_tick: int = home._phase_history._tick
	var bank_position: Vector2 = home.actor.position
	assert(home._throw_flask(water) and await _portion())
	assert(home.alchemy_supports.snapshot().size() == 1)
	assert(await _walk(water) and home.actor.motion.grounded)
	assert(Meadow.CREEK.has_point(home.actor.position))
	assert(await _wait_phase_tick(home._phase_history._tick + 1))
	var bridge_tick: int = home._phase_history._tick
	var bridge_position: Vector2 = home.actor.position
	assert(game.save_game() and game.load_game())
	assert(home.actor.motion.grounded and home.alchemy_supports.snapshot().size() == 1)
	assert(await _walk(east) and home.actor.motion.grounded)
	assert(await _walk(west) and home.actor.motion.grounded)
	assert(await _walk(Vector2(1377, 348)) and home.actor.motion.grounded)
	# Wait in real physics, never seed the history or advance its counter by hand.
	Engine.time_scale = 4.0
	var reached := await _wait_phase_tick(bank_tick + 60)
	Engine.time_scale = 2.0
	assert(reached and home._phase_history._tick == bank_tick + 60)
	assert(home.alchemy_supports.snapshot().is_empty())
	assert(home.actor.position.distance_to(bank_position) > 60.0)
	var old: Vector3 = home._phase_history.past_position(id, home.actor.get_instance_id(), home._phase_scene(home.actor.position))
	assert(old.is_equal_approx(Vector3(bank_position.x, bank_position.y, 0.0)))
	assert(_mix("ALC-R36", ["Cosmo", "Limbo", "Tempo"]))
	assert(game.save_game() and game.load_game())
	var minute: int = home.world_clock.minute_of_day()
	var health: int = home.actor.get_parameter("health")
	assert(home.drink_flask() and home.actor.position.is_equal_approx(bank_position))
	assert(home.world_clock.minute_of_day() == minute and home.actor.get_parameter("health") == health)
	assert(await _wait_phase_tick(bridge_tick + 60))
	var unsafe: Vector3 = home._phase_history.past_position(id, home.actor.get_instance_id(), home._phase_scene(home.actor.position))
	assert(unsafe.is_equal_approx(Vector3(bridge_position.x, bridge_position.y, 0.0)))
	assert(home.drink_flask() and home.actor.position.is_equal_approx(bank_position), "R36 must refuse the expired bridge")
	assert(home.actor.motion.grounded and home.actor.recoveries == 0)
	assert(home.actor.entity_id == id and home.entities.count_live() == count)
	return home.access.snapshot() == rights and not home.highland.camera_owned and not game.white_discovered
