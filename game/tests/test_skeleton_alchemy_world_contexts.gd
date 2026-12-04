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
	var cases: Array[Callable] = [_ghost_roots, _roots_and_sink_on_trollik,
		_garden_and_healing, _magnetic_branch, _vortex_native_fox,
		_energy_and_world_haste, _night_at_station]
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
	print("World alchemy: all seven independent contexts passed")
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


func _roots_and_sink_on_trollik() -> bool:
	var troll := home.entities.get_entity(Meadow.TROLLIK_ID) as Island.EntityBody
	assert(troll != null and troll.get_parameter("behavior_mode") == "CHASE")
	_move(troll.position + Vector2(0, 64))
	var id := troll.entity_id
	var behavior: String = troll.get_parameter("behavior_mode")
	assert(_mix("ALC-R06", ["Flora"]) and home._throw_flask(troll.position))
	assert(await _portion())
	assert(troll.root_remaining > 0.0 and home.actor.root_remaining == 0.0)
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
	_move(fox.position - Vector2(44, 0))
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
	for frame in 360:
		await physics_frame
		if not fox.vortex_captured:
			break
	assert(not fox.vortex_captured and fox.visible and fox.get_parameter("alive"))
	assert(home.entities.count_live() == count and not game.white_discovered and not game._away)
	return fox.entity_id == id and fox.location_id == Meadow.LOCATION_ID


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
