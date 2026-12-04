extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const PROFILE := "user://luna_city_tools_regression.json"
const C7 = preload("res://scripts/skeleton/luma_underside_2d.gd")
const Observe = preload("res://scripts/skeleton/luma_observation_2d.gd")


func _initialize() -> void:
	call_deferred("_run")


func _place(home: Node, point: Vector2) -> void:
	home.actor.position = point
	home.actor.motion.reset_on_surface(point, 0.0)
	home.actor.location_id = home._entity_location(point)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE + ".bak"))
	var game = Scene.instantiate()
	game.profile_path = PROFILE
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	var baseline: Dictionary = home.make_snapshot()
	assert(await _foundation_route(game, home))
	assert(home.apply_snapshot(baseline))
	assert(await _city_eye_door(game, home))
	assert(home.apply_snapshot(baseline))
	assert(await _city_roof(game, home))
	assert(home.apply_snapshot(baseline))
	assert(await _station_awning(game, home))
	assert(home.apply_snapshot(baseline))
	# Ordinary resident is the same physical body as the later machine target.
	var resident = home.entities.get_entity(Island.PASSERBY)
	_place(home, resident.position + Vector2(0, 30))
	assert(home.world_clock.set_time_of_day(12 * 60))
	assert(home._near_city_resident() and home.interact())
	assert(not home.get_node("Interface/SaveNotice").text.contains("подстриглась"))
	assert(home.world_clock.set_time_of_day(16 * 60 + 15))
	var before_social: Dictionary = home.social.snapshot()
	var before_access: Dictionary = home.access.snapshot()
	assert(home.interact())
	var remark: String = home.get_node("Interface/SaveNotice").text
	assert(remark.contains("подстриглась") and not remark.contains("META_WHITE_VOID"))
	assert(home.social.snapshot() == before_social and home.access.snapshot() == before_access)
	assert(not game.white_discovered and not game.meta.merged)
	var actual_meta: Callable = home.meta_merged
	home.meta_merged = func(): return true
	assert(home.interact() and not home.get_node("Interface/SaveNotice").text.contains("подстриглась"))
	home.meta_merged = actual_meta
	assert(home.social.snapshot() == before_social and home.access.snapshot() == before_access)
	assert(home.world_clock.set_time_of_day(9 * 60))
	for key in Island.TOOL_POINTS:
		_place(home, Island.TOOL_POINTS[key])
		if key == "GRAVITY_GUN":
			assert(not home._take_city_tool(key))
			home.actor.motion.reset_on_surface(home.actor.position, Island.SecretFinds.GRAVITY_HEIGHT)
		assert(home._take_city_tool(key))
		assert(not home._take_city_tool(key))
	var cat = home.entities.get_entity(Island.City.CAT)
	_place(home, cat.position + Vector2(-30, 0))
	home._observe_city_tools()
	assert("cat" in home.city_tools.seen)
	var crate = home.entities.get_entity(Island.City.CRATE)
	_place(home, crate.position + Vector2(90, 0))
	assert(home.gravity_pull(Island.City.CRATE))
	assert(crate._impulse_velocity.x > 0.0)
	# Real finite source in the common bank; no permanent stamped instance.
	_place(home, Island.RIFT_SPOT + Vector2(0, -44))
	assert(home.interact())
	var donor = home.entities.get_entity(Island.ORI_GLOW_DONOR)
	_place(home, donor.position + Vector2(30, 0))
	assert(home.request_extract_ori(Island.ORI_GLOW_DONOR, Island.ORI_GLOW_INSTANCE))
	_place(home, cat.position + Vector2(-30, 0))
	assert(home.stamp_ability(Island.City.CAT, "GLOW"))
	assert(cat.temporary_ability == "GLOW" and not cat.has_active_ability("GLOW"))
	assert(home.ability_bank.amount(home.ENTITY_ID, "GLOW") == 1)
	var saved: Dictionary = home.make_snapshot()
	assert(home.apply_snapshot(saved))
	cat = home.entities.get_entity(Island.City.CAT)
	assert(cat.temporary_ability == "GLOW")
	home._tick_stamps(8.0)
	assert(cat.temporary_ability.is_empty())
	# An actual physical machine on the plaza changes the same resident.
	var fridge = home.entities.get_entity(Island.YUKI_FRIDGE)
	fridge.position = Vector2(5230, 475)
	fridge.motion.reset_on_surface(fridge.position, 0.0)
	fridge.location_id = Island.City.CITY_ID
	_place(home, fridge.position + Vector2(-30, 0))
	home.yuki.ownership = 1
	assert(home.install_yuki_rule(Island.YUKI_FRIDGE, "EVERY 1 SPAWN CAT"))
	home._tick_yuki(1.0)
	var person = home.entities.get_entity(Island.PASSERBY)
	assert(person.record.category == "mouse")
	assert(not home._near_city_resident())
	assert(home.set_yuki_running(false))
	home._tick_yuki(6.0)
	assert(person.record.category == "resident")
	assert(home.entities.get_entity(Island.YUKI_CAT_PREFIX + "1") == null)
	assert(home.apply_snapshot(home.make_snapshot()))
	# Real food, repeatable ordinary Copy, persisted independent servings.
	var snack = home.entities.get_entity(Island.CAFE_SNACK)
	_place(home, snack.position + Vector2(0, 28))
	assert(home._eat_nearby_food() and snack.get_parameter("portions") == 1)
	assert(home.request_wand_parameter_edit(Island.CAFE_SNACK, "EDIBLE", false))
	assert(not home._eat_nearby_food())
	assert(home.request_wand_parameter_edit(Island.CAFE_SNACK, "EDIBLE", true))
	var copy_id: String = home.request_wand_copy(Island.CAFE_SNACK)
	assert(not copy_id.is_empty())
	var copy = home.entities.get_entity(copy_id)
	assert(copy != snack and copy.get_parameter("portions") == 1 and copy.record.get_components().is_empty())
	assert(home._eat_nearby_food() and snack.get_parameter("portions") == 0 and copy.get_parameter("portions") == 1)
	assert(home.apply_snapshot(home.make_snapshot()))
	assert(home.entities.get_entity(Island.CAFE_SNACK).get_parameter("portions") == 0 and home.entities.get_entity(copy_id).get_parameter("portions") == 1)
	assert(home.request_wand_copy(Island.LunaDoor.ID).is_empty())
	# One original physical door. No old tool pickup or remote flag activation.
	var door = home.entities.get_entity(Island.LunaDoor.ID)
	assert(door != null and not door.get_parameter("pickable"))
	assert("LUNA_ROOM_DOOR" not in home.city_tools.owned)
	_place(home, Vector2(5100, 370))
	assert(not home.use_luna_door() and not home._take_city_tool("LUNA_ROOM_DOOR"))
	_place(home, Island.City.DOORS[1]["outside"])
	assert(home.interact() and home.actor.location_id == Island.City.HOME_ID)
	assert(not home.interact_with_attachment(Island.LunaDoor.ID))
	_place(home, door.position + Vector2(0, -26))
	assert(home.request_wand_parameter_edit(Island.LunaDoor.ID, "PICKABLE", true))
	assert(home.interact_with_attachment(Island.LunaDoor.ID) and home.actor._rider == door)
	assert("LUNA_ROOM_DOOR" in home.city_tools.owned)
	assert(home.apply_snapshot(home.make_snapshot()))
	door = home.entities.get_entity(Island.LunaDoor.ID)
	assert(home.actor._rider == door and door.get_parameter("pickable"))
	_place(home, Island.City.DOORS[1]["inside"])
	home.actor._update_rider_position()
	assert(home.interact() and home.actor.location_id == Island.City.CITY_ID)
	assert(home.actor._rider == door)
	assert(home.interact_with_attachment() and not door.is_attached())
	# The ordinary drop releases at hand height; it must land under gravity.
	assert(not door.motion.grounded and not home.use_luna_door())
	for tick in 90:
		if door.motion.grounded:
			break
		await physics_frame
	assert(door.motion.grounded and is_zero_approx(door.motion.elevation), "Door did not settle: %s Z=%s" % [door.position, door.motion.elevation])
	var source: Vector2 = door.position
	assert(not home._copy_lake_prop(door))
	# Move away from the public room threshold: E acts on the placed original.
	_place(home, source + Vector2(30, 0))
	assert(home._nearby_action() == "Пройти через Дверь Луны")
	assert(home.interact() and home.actor.location_id == Island.City.HOME_ID, "Settled original must open the home session")
	assert(home.apply_snapshot(home.make_snapshot()))
	door = home.entities.get_entity(Island.LunaDoor.ID)
	assert(door.position.is_equal_approx(source) and not door.is_attached())
	assert(home.use_luna_door() and home.actor.position.distance_to(source) <= 35.0)
	assert(home.close_luna_door() and home.luna_door_session.is_empty())
	_place(home, Vector2(5100, 370))
	assert(not home.use_luna_door())
	# Legacy owned/session snapshots acquire one physical original without mutating input.
	var legacy: Dictionary = home.make_snapshot()
	legacy.erase("luna_door_layout")
	legacy["entities"] = legacy["entities"].filter(func(entry): return entry["id"] != Island.LunaDoor.ID)
	legacy["luna_door_session"] = {"address": Island.City.CITY_ID, "x": source.x, "y": source.y}
	assert(home.apply_snapshot(legacy))
	assert(not legacy.has("luna_door_layout"))
	door = home.entities.get_entity(Island.LunaDoor.ID)
	assert(door.position.is_equal_approx(source) and door.get_parameter("pickable"))
	assert(home.make_snapshot()["luna_door_layout"] == 1)
	# A current-format missing original is rejected non-destructively.
	var broken: Dictionary = home.make_snapshot()
	broken["entities"] = broken["entities"].filter(func(entry): return entry["id"] != Island.LunaDoor.ID)
	assert(not home.apply_snapshot(broken))
	assert(home.entities.get_entity(Island.LunaDoor.ID) == door)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE + ".bak"))
	print("M3.123–132: city finds, bestiary, real pull, finite temporary stamp, resident transformation, physical unique door and legacy migration")
	quit()


func _foundation_route(game: Node, home: Island) -> bool:
	var city := Island.City.CITY_ID
	var approach := Vector2(5000, 747)
	var span := Vector2(5000, 954)
	var shelf := Vector2(5000, 1002)
	var route := home.luma_underside
	var recoveries: int = home.actor.recoveries
	home._move_home_travelers(Vector2(5000, 690), city)
	assert(await _walk_foundation(home, [approach]))
	assert(not route.open and route.action().is_empty() and home._walls.has(C7.FOUNDATION))
	home.apply_player_input(Vector2.DOWN)
	for frame in 22:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.y < C7.FOUNDATION["bounds"].position.y)
	home._move_home_travelers(Vector2(4840, 430), city)
	assert(home.wand_pair.duplicate_in_water(Vector2(5080, 710), city))
	home.wand_magic.sync_pair(home.wand_pair.retained, true)
	home.wand_pair.duplicate.radius = 80.0
	assert(home.drop_held_wand())
	home._move_home_travelers(Vector2(5000, 690), city)
	assert(await _walk_foundation(home, [approach]))
	assert(home.wand_pair.outside_all_on_plane(approach) and not route.open)
	home.wand_pair.duplicate.radius = 28.0
	await process_frame
	assert(route.open and await _walk_foundation(home, [C7.OUTSIDE[0]]))
	assert(home.interact() and C7.BALCONY.has_point(home.actor.position))
	assert(home.actor.location_id == city and home._phase_scene(home.actor.position).ends_with("DOOR_UNDERSIDE_LUMA"))
	assert(await _walk_foundation(home, [span]))
	assert(home.actor.motion.elevation == 0.0 and game.save_game() and game.load_game())
	assert(await _walk_foundation(home, [shelf]))
	home.wand_pair.duplicate.radius = 400.0
	await process_frame
	assert(not route.open and not home._surfaces.has(C7.BRIDGE))
	assert(game.save_game() and game.load_game() and C7.SHELF.has_point(home.actor.position))
	assert(await _walk_foundation(home, [span]) and home.actor.motion.elevation == -24.0)
	assert(await _walk_foundation(home, [Vector2(5063, 993), Vector2(5063, 936), C7.INSIDE[0]]))
	assert(home.actor.motion.elevation == 0.0 and home.interact())
	assert(C7.NICHE.has_point(home.actor.position) and route.action().is_empty())
	assert(await _walk_foundation(home, [approach]))
	assert(home._walls.has(C7.FOUNDATION) and home.actor.location_id == city)
	assert(not home.highland.camera_owned and home.highland.camera_mode == "FOLLOW")
	return home.actor.recoveries == recoveries


func _walk_foundation(home: Island, destinations: Array) -> bool:
	for point: Vector2 in destinations:
		for frame in 300:
			var gap: Vector2 = point - home.actor.position
			if gap.length_squared() < 9.0 and home.actor.motion.grounded:
				break
			home.apply_player_input((gap / 12.0).limit_length())
			await physics_frame
		home.apply_player_input(Vector2.ZERO)
		if home.actor.position.distance_to(point) >= 3.0 or not home.actor.motion.grounded:
			push_error("C7 approach %s stopped at %s, Z=%s" % [point, home.actor.position, home.actor.motion.elevation])
			return false
		await physics_frame
	return true


func _city_eye_door(game: Node, home: Island) -> bool:
	var city := Island.City.CITY_ID
	var entry := Vector2(4804, 225)
	var threshold := Vector2(4804, 199)
	var inside := Vector2(4804, 163)
	home._move_home_travelers(entry, city)
	assert(home.luma_observation.door_solid())
	home.apply_player_input(Vector2.UP)
	for frame in 22:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.y > Observe.EYE_DOOR["bounds"].end.y)
	home.crystal_observer.facing = Vector2.DOWN
	home.set_luna_eyes(true)
	assert(home.luma_observation.door_solid())
	home.set_luna_eyes(false)
	assert(not home.luma_observation.door_solid())
	assert(await _walk_foundation(home, [threshold]))
	home.set_luna_eyes(true)
	assert(not home.luma_observation.door_solid())
	assert(game.save_game() and game.load_game() and not home.luma_observation.door_solid())
	assert(await _walk_foundation(home, [inside]))
	assert(home.luma_observation.door_solid())
	assert(game.save_game() and game.load_game() and home.luma_observation.door_solid())
	home.set_luna_eyes(false)
	assert(await _walk_foundation(home, [entry]))
	home.set_luna_eyes(true)
	return home.luma_observation.door_solid() and not home.highland.camera_owned and home.wand_pair.original.carried


func _city_roof(game: Node, home: Island) -> bool:
	var city := Island.City.CITY_ID
	var foot := Vector2(5225, 680)
	var near := Vector2(5345, 680)
	var far := Vector2(5507, 680)
	home._move_home_travelers(foot, city)
	assert(await _walk_foundation(home, [near]))
	assert(home.actor.motion.elevation == 18.0)
	home._update_local_camera()
	home._camera.reset_smoothing()
	home._sync_mountain_bridge()
	assert(not home._surfaces.has(Observe.ROOF_BRIDGE))
	home.set_luna_eyes(false)
	assert(not home._surfaces.has(Observe.ROOF_BRIDGE))
	home.set_luna_eyes(true)
	# The actual Camera is acquired at its established place, not from C7.
	home._move_home_travelers(Island.Mountain.CAMERA_POINT, home._entity_location(Island.Mountain.CAMERA_POINT))
	assert(home.interact() and home.highland.camera_owned)
	home._move_home_travelers(Island.City.ARRIVAL, city)
	assert(home.toggle_camera_lock())
	home._move_home_travelers(foot, city)
	assert(await _walk_foundation(home, [near]))
	assert(home._surfaces.has(Observe.ROOF_BRIDGE) and home.wand_pair.original.carried)
	assert(await _walk_foundation(home, [Observe.ROOF_BRIDGE["bounds"].get_center()]))
	assert(home.actor.motion.elevation == 18.0 and game.save_game() and game.load_game())
	assert(await _walk_foundation(home, [far]))
	assert(home.actor.motion.elevation == 18.0)
	assert(home.return_to_luna() and not home._surfaces.has(Observe.ROOF_BRIDGE))
	assert(await _walk_foundation(home, [Vector2(5420, 680)]))
	assert(home.actor.motion.elevation == 0.0 and home.actor.recoveries == 0)
	return await _walk_foundation(home, [Vector2(5420, 727), Vector2(5340, 727), Vector2(5225, 727)])


func _station_awning(game: Node, home: Island) -> bool:
	var social_before := home.social.snapshot()
	var access_before := home.access.snapshot()
	var city := Island.City.CITY_ID
	home._move_home_travelers(Island.City.ARRIVAL, city)
	assert(not home.luma_observation.awning_revealed())
	assert(await _walk_foundation(home, [Vector2(4560, 355)]))
	assert(home.luma_observation.awning_revealed())
	home.apply_player_input(Vector2.ZERO, true)
	for frame in 30:
		await physics_frame
		if home.actor.motion.elevation >= Island.LumaObservation.AWNING_HEIGHT + 5.0:
			break
	assert(home.actor.motion.elevation > Island.LumaObservation.AWNING_HEIGHT)
	assert(not home.luma_observation.awning_revealed())
	for frame in 80:
		await physics_frame
		if home.actor.motion.grounded:
			break
	await physics_frame
	assert(home.actor.motion.grounded and home.luma_observation.awning_revealed())
	assert(game.save_game() and game.load_game())
	assert(home.luma_observation.awning_revealed())
	assert(not home.flute_owned and not game.white_discovered and home.wand_pair.original.carried)
	assert(await _walk_foundation(home, [Island.City.ARRIVAL]))
	return not home.luma_observation.awning_revealed() and home.social.snapshot() == social_before and home.access.snapshot() == access_before
