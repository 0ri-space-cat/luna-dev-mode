extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Map = preload("res://scripts/skeleton/forest_depths_2d.gd")
const Under = preload("res://scripts/skeleton/forest_underside_2d.gd")
const Access = preload("res://scripts/runtime2d/access_state_2d.gd")
var path := "user://luna_forest_depths_test_%d.json" % OS.get_process_id()
var game: Node
var home: Island


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 2.4
	game = Scene.instantiate()
	game.profile_path = path
	home = game.get_node("Home") as Island
	home.keyboard = false
	root.add_child(game)
	await physics_frame
	var old_save := home.make_snapshot()
	old_save.erase("forest_depths")
	old_save["am_layout"] = 3
	old_save["entities"] = old_save["entities"].filter(func(entry): return entry["id"] != Under.GLADE_EMOT)
	assert(game.apply_local_rollback(old_save))
	assert(home.entities.get_entity(Under.GLADE_EMOT) != null)
	assert(await _garden())
	assert(await _awake_visit())
	assert(await _sleep_visit())
	assert(await _leaf_bridge())
	assert(await _field_crossing())
	assert(await _root_hollow())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Forest Depths: ruins, both camps, lowland, dream, leaf bridge, two-field cliff passage and ordinary root hollow passed")
	quit()


func _garden() -> bool:
	var old_floor_position := Vector2(2010, -252)
	home._move_home_travelers(old_floor_position, Island.ForestBank.LOCATION_ID)
	assert(game.save_game() and game.load_game() and home.actor.position.is_equal_approx(old_floor_position))
	home._move_home_travelers(Vector2(1900, 120), Island.ForestBank.LOCATION_ID)
	assert(await _walk([Vector2(1850, -83), Vector2(1850, -160), Vector2(1558, -160), Vector2(1558, -318)]))
	home.apply_player_input(Vector2.RIGHT)
	for frame in 38:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.x < Map.ARCH["bounds"].position.x and home._walls.has(Map.ARCH))
	assert(not home.perform_music(Island.Music.PHRASES["M05"]))
	var baseline := home.make_snapshot()
	assert(await _scout_closed_arch())
	assert(home.apply_snapshot(baseline))
	assert(await _cross_closed_arch_in_ghost_form())
	assert(home.apply_snapshot(baseline))
	assert(home.actor.set_parameter("size", 0.5))
	assert(await _walk([Vector2(1605, -233.5), Vector2(1670, -233.5), Vector2(1670, -319)]))
	assert(home.actor.set_parameter("size", 1.0) and home._walls.has(Map.ARCH))
	home.flute_owned = true
	assert(not home.perform_music("LLUR"))
	assert(home.perform_music(Island.Music.PHRASES["M05"]))
	assert(not home._walls.has(Map.ARCH) and game.save_game() and game.load_game())
	assert(not home._walls.has(Map.ARCH) and home.forest_depths.gate_open)
	assert(await _walk([Vector2(1595, -319), Vector2(1710, -315), Map.SHRINE]))
	assert(not home.perform_music(Island.Music.PHRASES["M09"]))
	return true


func _scout_closed_arch() -> bool:
	# The late spell is equipped here so normal acquisition is independent of the test route.
	var held: String = home.wand_pair.held
	assert(home.access.set_wand_mode(Access.DEVELOPER))
	assert(home.wand_magic.set_enabled(held, 0, false))
	assert(home.wand_magic.set_enabled(held, 9, true))
	home.social.prism_owned = true
	home.flute_owned = true
	assert(home.toggle_prism())
	assert(await _walk([Vector2(1614, -318)]))
	var origin: Vector2 = home.actor.position
	assert(home.select_wand_spell(0) and home.cast_wand_spell(origin))
	home.apply_player_input(Vector2.RIGHT)
	# PHANTOM now moves and expires on the same monotonic real clock.
	# Let its actual process run; expiration also bounds this wait.
	while home.phantom_active() and home.wand_spatial.phantom_position.x < Map.SHRINE.x - 12.0:
		await process_frame
	assert(home.phantom_active() and home.wand_spatial.phantom_position.x >= Map.SHRINE.x - 12.0,
		"PHANTOM must reach the shrine through the closed arch within five real seconds")
	print("FOREST PHANTOM PASS: shrine reached without moving Luna")
	assert(home.actor.position == origin and home._walls.has(Map.ARCH) and home.forest_depths._previous_prism)
	assert(not home.interact() and not home.perform_music(Island.Music.PHRASES["M10"]) and not game.save_game())
	home.wand_spatial.end_phantom()
	assert(home.actor.position == origin and not home.phantom_active())
	return true


func _cross_closed_arch_in_ghost_form() -> bool:
	home.mia_experienced = true
	home.flask_state = 1
	home._fill_flask("ALC-R29")
	assert(home.drink_flask() and home.actor.ghost_phased)
	var inside: Vector2 = (Map.ARCH["bounds"] as Rect2).get_center()
	inside.y = home.actor.position.y
	assert(await _walk([inside]))
	var ghost := home.actor as Island.EntityBody
	assert(ghost.ghost_phased and not ghost.fits_walls_at(ghost.position, ghost.motion.elevation, ghost.foot_radius()))
	var anchor: Array = ghost.motion.snapshot()["anchor"]
	assert(float(anchor[0]) < Map.ARCH["bounds"].position.x)
	assert(not game.mark_safe_state())
	assert(home._apply_alchemy("ALC-R09") and ghost.ghost_phased and ghost.ghost_remaining == 0.0)
	assert(game.save_game() and game.load_game())
	assert(home.actor.ghost_phased and home.actor.ghost_remaining == 0.0 and home.actor.motion.snapshot()["anchor"] == anchor)
	var invalid := home.make_snapshot()
	for entry in invalid["entities"]:
		if entry["id"] == Island.ENTITY_ID:
			entry.erase("alchemy_ghost")
	assert(not home.apply_snapshot(invalid) and home.actor.ghost_phased)
	assert(await _walk([Vector2(1690, inside.y), Map.SHRINE]))
	assert(not home.actor.ghost_phased and home._walls.has(Map.ARCH))
	# Ordinary geometry obstructs the same body again after the effect ends.
	home.apply_player_input(Vector2.LEFT)
	for frame in 75:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.x > Map.ARCH["bounds"].end.x and home.actor.recoveries == 0)
	return true


func _awake_visit() -> bool:
	assert(home.perform_music(Island.Music.PHRASES["M10"]))
	assert(home.actor.position.is_equal_approx(Map.ARRIVAL) and home.actor.location_id == Map.ID)
	assert(not home.forest_dream_active() and home.flute_owned)
	assert(game.save_game() and game.load_game() and home.interact())
	assert(home.actor.position.distance_to(Map.SHRINE) <= 4.0)
	assert(await _walk([Vector2(1558, -319), Vector2(1558, -160), Vector2(1850, -160), Vector2(1850, 48), Vector2(2310, 92), Island.AncientConsole.RETURN_POINT]))
	assert(home.access.set_wand_mode(Access.PLAYFUL) and home.interact())
	assert(home.ancient_console.is_open())
	home.ancient_console.field.text_submitted.emit("TELEPORT " + Map.ID)
	assert(not home.ancient_console.is_open() and not home.forest_dream_active())
	assert(home.actor.position.is_equal_approx(Map.ARRIVAL) and home.actor.location_id == Map.ID)
	assert(home.interact() and home.actor.position.distance_to(Island.AncientConsole.RETURN_POINT) <= 4.0)
	return true


func _sleep_visit() -> bool:
	assert(await _walk([Vector2(2210, 116), Vector2(2130, 116), Vector2(2130, 66), Map.LOWLAND_NOTES]))
	assert(await _lowland())
	var older_bank := home.make_snapshot()
	for entry: Dictionary in older_bank["entities"]:
		if entry["id"] == Island.AM.CURIOUS:
			entry["position"] = [2095.0, 130.0]
			entry["motion"] = {"elevation": 0.0, "vertical_speed": 0.0, "grounded": true, "anchor": [2095.0, 130.0, 0.0]}
	assert(home.apply_snapshot(older_bank))
	var emot := home.entities.get_entity(Island.AM.CURIOUS) as Island.EntityBody
	assert(not home.prism_active and not home.antimemetic.active and emot != null and not emot.visible)
	assert(emot.position.is_equal_approx(Vector2(2100, 130)))
	var farthest := 0
	for index in Island.AM.F3_EMOT_WALK.size():
		if emot.position.distance_squared_to(Island.AM.F3_EMOT_WALK[index]) > emot.position.distance_squared_to(Island.AM.F3_EMOT_WALK[farthest]):
			farthest = index
	assert(home.world_clock.set_time_of_day(farthest * 4))
	for frame in 50:
		await physics_frame
		if home._am_audio.pitch_scale > 1.0 and (home._am_tracks.get(emot.entity_id, []) as Array).size() >= 2:
			break
	assert(Island.AM.F3_EMOT_BANK.has_point(emot.position) and home._am_audio.pitch_scale > 1.0)
	assert((home._am_tracks[emot.entity_id] as Array).size() >= 2)
	assert(home.perform_music(Island.Music.PHRASES["M09"]) and home._am_echo_id == emot.entity_id,
		"M09 at %s (%s), emot at %s (%s), flute: %s, clear: %s" % [home.actor.position, home.actor.location_id,
			emot.position, emot.location_id, home.flute_owned, home._am_line_clear(emot.position)])
	assert(home.entities.get_entity(Island.AM.CURIOUS) == emot and not emot.visible)
	assert(await _walk([Vector2(2131, 70), Vector2(2132, 123), Vector2(2150, 150), Vector2(2120, 270)]))
	assert(home.actor.location_id == Island.Valley.LOCATION_ID and home._nearby_action().is_empty())
	assert(await _walk([Vector2(2120, 158), Vector2(2025, 158), Map.ORDINARY_CAMP]))
	assert(home.actor.location_id == Island.ForestBank.LOCATION_ID)
	assert(home.world_clock.set_time_of_day(Island.WorldClock.START_MINUTE))
	assert(home.access.set_wand_mode(Access.ORDINARY))
	var ordinary_position := home.actor.position
	assert(home._nearby_action() == "Отдохнуть до ночи" and home.interact())
	assert(home.world_clock.minute_of_day() == Island.WorldClock.NIGHT_MINUTE)
	assert(home.actor.position == ordinary_position and not home.forest_dream_active())
	assert(game.save_game() and game.load_game())
	assert(home.actor.position == ordinary_position and home.world_clock.minute_of_day() == Island.WorldClock.NIGHT_MINUTE)
	assert(home._nearby_action() == "Отдохнуть до утра" and home.interact())
	assert(home.world_clock.minute_of_day() == Island.WorldClock.MORNING_MINUTE and not home.forest_dream_active())

	assert(await _walk([Vector2(2010, 75), Vector2(2155, 45), Map.CAMP]))
	assert(home._nearby_action() == "Отдохнуть")
	assert(home.interact())
	var dreams := home.forest_depths
	assert(home.forest_dream_active() and home.actor.position.is_equal_approx(Map.ARRIVAL))
	assert(dreams.address_glimpse() == Map.ID)
	await physics_frame
	assert(not home.get_node("Interface/Controls").visible)
	assert(not home.toggle_prism() and not home.perform_music(Island.Music.PHRASES["M10"]))
	assert(not home.request_wand_parameter_edit(Island.ENTITY_ID, "SCALE", 0.5))
	home.apply_player_input(Vector2.RIGHT)
	for frame in 135:
		await physics_frame
		if Map.DREAM_BANK.has_point(home.actor.position):
			break
	home.apply_player_input(Vector2.ZERO)
	assert(Map.DREAM_BANK.has_point(home.actor.position) and home.actor.location_id == Map.ID, str(home.actor.position))
	assert(home.actor.recoveries == 0 and home.forest_dream_active())
	assert(game.save_game() and game.load_game() and home.forest_dream_active())
	assert(await _walk([Vector2(8620, 1150), Vector2(8710, 1150), Vector2(8722, 1214),
		Vector2(8900, 1224), Map.SQUARE]))
	assert(home.interact() and not home.forest_dream_active() and home.actor.position.is_equal_approx(Map.CAMP))
	assert(home.flute_owned and home.access.wand_mode == Access.ORDINARY)
	assert(home.social.meetings.is_empty() and not game.white_discovered)
	var invalid: Dictionary = home.make_snapshot()
	invalid["forest_depths"]["asleep"] = true
	assert(not game.apply_local_rollback(invalid) and home.actor.position.is_equal_approx(Map.CAMP))
	return true


func _lowland() -> bool:
	var mint_id: String = Island.QuietRegions.FROG_IDS[0]
	var mint := home.get_natural_fauna(mint_id) as Island.SquareFrog
	var peach := home.get_natural_fauna(Island.QuietRegions.FROG_IDS[1]) as Island.SquareFrog
	assert(mint != null and peach != null and mint.visible and peach.visible)
	assert(mint.get_parameter("alive") and peach.get_parameter("alive") and not mint.has_active_ability("POISON"))
	assert(mint.get_parameter("color") != peach.get_parameter("color"))
	var hopped := false
	var croaked := false
	for tick in 100:
		await physics_frame
		hopped = hopped or mint.motion.elevation > 4.0
		croaked = croaked or mint._croak.playing
		if hopped and croaked:
			break
	assert(hopped and croaked and home._am_echo_remaining == 0.0)
	for tick in 50:
		if mint.motion.grounded:
			break
		await physics_frame
	assert(home._tamagotchi_can_bind(mint))
	assert(await _walk([Map.LOWLAND_WATER.get_center()]))
	assert(not home.actor._is_dry(home.actor.position, home.actor.motion.elevation))
	assert(home.actor.recoveries == 0 and home.actor.motion.grounded)
	assert(game.save_game() and game.load_game())
	assert(Map.LOWLAND_WATER.has_point(home.actor.position) and home.get_natural_fauna(mint_id) is Island.SquareFrog)
	assert(await _walk([Map.LOWLAND_NOTES]))
	return home.actor._is_dry(home.actor.position, home.actor.motion.elevation)


func _leaf_bridge() -> bool:
	var bridge_center := Map.LEAF_BRIDGE.get_center()
	assert(await _walk([Vector2(1980, 40), Vector2(1889, 61), Vector2(1900, 101), Vector2(1972, 102)]))
	assert(home.actor.motion.elevation == Map.LEAF_HEIGHT)
	home.forest_depths._leaf_time = 3.2
	assert(await _walk([bridge_center]))
	assert(home.forest_depths._leaf_time >= 2.3 and home.actor.motion.elevation == Map.LEAF_HEIGHT)
	assert(not game.mark_safe_state())
	assert(game.save_game() and game.load_game() and home.actor.motion.elevation == Map.LEAF_HEIGHT)
	assert(await _walk([Vector2(2040, 102)]))
	assert(home.actor.motion.elevation == Map.LEAF_HEIGHT and game.mark_safe_state())
	assert(await _walk([Vector2(2040, 141), Vector2(1994, 140), bridge_center]))
	assert(home.actor.motion.elevation == 0.0 and home.actor.recoveries == 0)
	assert(home.actor.location_id == Island.ForestBank.LOCATION_ID and home.access.wand_mode == Access.ORDINARY)
	return true


func _field_crossing() -> bool:
	var forest := Island.ForestBank.LOCATION_ID
	var approach := Vector2(1817, -56)
	var far_bank := Vector2(1687, -56)
	var span := Vector2(1740, -56)
	assert(await _walk([Vector2(1870, 62), Vector2(1850, -56), approach]))
	var route := home.forest_underside
	assert(not route.open and not home._surfaces.has(Under.SPAN) and home._nearby_action().is_empty())
	home.apply_player_input(Vector2.LEFT)
	for tick in 32:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.x > Under.FOOTPRINT.end.x and home._walls.has(Under.CLIFF_SEAM))

	# Stage the two already authored wand instances, then use an ordinary drop.
	# A wand on the far shore reaches the span but cannot reach Luna here.
	home._move_home_travelers(Vector2(2180, 142), forest)
	var other_shore := Vector2(1652, 10)
	assert(home.wand_pair.duplicate_in_water(other_shore, home._entity_location(other_shore)))
	home.wand_magic.sync_pair(home.wand_pair.retained, true)
	home.wand_pair.duplicate.radius = 110.0
	assert(home.drop_held_wand())
	home._move_home_travelers(approach, forest)
	await process_frame
	assert(home.wand_pair.outside_all_on_plane(home.actor.position) and not route.open)
	home.wand_pair.duplicate.radius = 40.0
	await process_frame
	assert(route.open and home._surfaces.has(Under.SPAN))

	assert(await _walk([Vector2(1785, -56)]))
	home.wand_pair.duplicate.radius = 110.0
	await process_frame
	assert(not route.open and not home._walls.has(Under.CLIFF_SEAM))
	assert(game.save_game() and game.load_game() and not home._walls.has(Under.CLIFF_SEAM))
	assert(await _walk([approach]))
	assert(home._walls.has(Under.CLIFF_SEAM) and not home._surfaces.has(Under.SPAN))

	home.wand_pair.duplicate.radius = 28.0
	await process_frame
	assert(route.open and await _walk([span]))
	assert(home.actor.motion.elevation == 0.0 and game.save_game() and game.load_game())
	home.wand_pair.duplicate.radius = 110.0
	await process_frame
	assert(not home._surfaces.has(Under.SPAN))
	assert(await _walk([span]) and home.actor.motion.elevation == -30.0)
	assert(await _lower_return())

	home.wand_pair.duplicate.radius = 28.0
	await process_frame
	assert(await _walk([approach, span, far_bank]))
	var emot := home.entities.get_entity(Under.GLADE_EMOT) as Island.EntityBody
	assert(route.open and not emot.visible and emot.get_parameter("alive"))
	assert(home.perform_music(Island.Music.PHRASES["M09"]) and home._am_echo_id == emot.entity_id)
	home.wand_pair.duplicate.radius = 110.0
	await process_frame
	assert(not route.open and Under.GLADE.has_point(home.actor.position))
	assert(game.save_game() and game.load_game())
	assert(await _walk([Vector2(1687, -27)]) and home.actor.motion.elevation == -30.0)
	assert(await _lower_return())
	assert(home.actor.recoveries == 0 and home.access.wand_mode == Access.ORDINARY)
	return true


func _lower_return() -> bool:
	assert(await _walk([Vector2(1740, -27), Vector2(1740, 24), Vector2(1870, 24)]))
	return home.actor.motion.elevation == 0.0 and home.actor.location_id == Island.ForestBank.LOCATION_ID


func _root_hollow() -> bool:
	var forest := Island.ForestBank.LOCATION_ID
	home._move_home_travelers(Vector2(2180, 142), forest)
	assert(home.exchange_nearby_wand())
	var public_edge := Vector2(2203, 10)
	home._move_home_travelers(public_edge, forest)
	await physics_frame
	assert(home.forest_depths._root_cover.visible and not home.forest_underside.open)
	assert(await _walk([Vector2(2203, -54), Vector2(2244, -54), Vector2(2244, -82)]))
	assert(Map.ROOT_HOLLOW.has_point(home.actor.position) and home.actor.location_id == forest)
	assert(not home.forest_depths._root_cover.visible and home.actor.body_size == 1.0 and not home.prism_active)
	assert(game.save_game() and game.load_game())
	assert(await _walk([Vector2(2244, -54), Vector2(2203, -54), public_edge]))
	assert(home.forest_depths._root_cover.visible and home.actor.recoveries == 0)
	return true


func _walk(points: Array) -> bool:
	for point: Vector2 in points:
		for frame in 310:
			var gap: Vector2 = point - home.actor.position
			if gap.length_squared() < 9.0 and home.actor.motion.grounded:
				break
			home.apply_player_input((gap / 12.0).limit_length())
			await physics_frame
		home.apply_player_input(Vector2.ZERO)
		if home.actor.position.distance_to(point) > 3.0 or not home.actor.motion.grounded:
			push_error("Forest route did not reach %s from %s" % [point, home.actor.position])
			return false
		await physics_frame
	return true
