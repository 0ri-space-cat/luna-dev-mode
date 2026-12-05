extends SceneTree

const Start = preload("res://scenes/skeleton/start_island.tscn")
const Lake = preload("res://scripts/skeleton/duplicate_lake_layout.gd")
const Valley = preload("res://scripts/skeleton/valley_dry_layout.gd")
const Clock = preload("res://scripts/runtime2d/world_clock_2d.gd")
const Mia = preload("res://scripts/skeleton/mia_lab_layout.gd")
const Recipes = preload("res://scripts/runtime2d/alchemy_recipes_2d.gd")
const Tunnel = preload("res://scripts/skeleton/waterfall_tunnel_layout.gd")
const Crystal = preload("res://scripts/skeleton/crystal_observation_layout.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	Engine.time_scale = 3.0
	var scene = Start.instantiate()
	scene.keyboard = false
	scene.observation_fixture = true
	scene.ancient_console_enabled = true
	root.add_child(scene)
	await physics_frame
	# Start at an existing forest-bank support; walk the entire new physical
	# connector in both directions with ordinary equipment and no water skill.
	scene.actor.position = Vector2(2140, 120)
	scene.actor.motion.reset_on_surface(scene.actor.position, 0.0)
	await physics_frame
	var points := [Vector2(2140, 220), Vector2(2130, 305), Vector2(2240, 305),
		Vector2(2240, 425), Vector2(2265, 425), Vector2(2340, 425), Lake.SHORE]
	for point in points:
		assert(await _walk_to(scene, point))
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
		if point == Vector2(2140, 220):
			assert(scene.actor.location_id == Valley.FOREST_ID)
		elif point.x < 2280.0:
			assert(scene.actor.location_id == Valley.LOCATION_ID)
		else:
			assert(scene.actor.location_id == Lake.LOCATION_ID)
		if point == Vector2(2130, 305):
			assert(await _rain_bridge_stone(scene, point))
		if point == Vector2(2265, 425):
			assert(await _w4_light(scene))
	assert(Lake.LOCATION_ID == "ET_DUPLICATE_LAKE_CAVERN" and Lake.FEATURE_ID == "ET_DUPLICATE_LAKE")
	assert(scene.wand_pair.duplicate_in_water(Lake.SHORE + Vector2(17, 0), Lake.LOCATION_ID))
	var saved: Dictionary = scene.make_snapshot()
	assert(saved["address_schema"] == scene.ADDRESS_SCHEMA)
	for schema in range(12, scene.ADDRESS_SCHEMA):
		var recent: Dictionary = saved.duplicate(true)
		recent["address_schema"] = schema
		assert(scene.apply_snapshot(recent))
	var previous_v11: Dictionary = saved.duplicate(true)
	previous_v11["address_schema"] = 11
	assert(scene.apply_snapshot(previous_v11))
	var previous_v10: Dictionary = saved.duplicate(true)
	previous_v10["address_schema"] = 10
	assert(scene.apply_snapshot(previous_v10))
	var previous_v9: Dictionary = saved.duplicate(true)
	previous_v9["address_schema"] = 9
	assert(scene.apply_snapshot(previous_v9))
	var previous_v8: Dictionary = saved.duplicate(true)
	previous_v8["address_schema"] = 8
	assert(scene.apply_snapshot(previous_v8))
	var previous_v7: Dictionary = saved.duplicate(true)
	previous_v7["address_schema"] = 7
	assert(scene.apply_snapshot(previous_v7))
	var previous_v6: Dictionary = saved.duplicate(true)
	previous_v6["address_schema"] = 6
	assert(scene.apply_snapshot(previous_v6))
	var previous_v5: Dictionary = saved.duplicate(true)
	previous_v5["address_schema"] = 5
	assert(scene.apply_snapshot(previous_v5))
	var previous_v4: Dictionary = saved.duplicate(true)
	previous_v4["address_schema"] = 4
	assert(scene.apply_snapshot(previous_v4))
	var previous_v3: Dictionary = saved.duplicate(true)
	previous_v3["address_schema"] = 3
	assert(scene.apply_snapshot(previous_v3))
	var previous_v2: Dictionary = saved.duplicate(true)
	previous_v2["address_schema"] = 2
	assert(scene.apply_snapshot(previous_v2))
	var previous: Dictionary = saved.duplicate(true)
	previous["address_schema"] = 1
	assert(scene.apply_snapshot(previous))
	# Restore the legacy name of the same cave and the duplicate wand.
	var legacy: Dictionary = saved.duplicate(true)
	legacy.erase("address_schema")
	for entry in legacy["entities"]:
		if entry["location_id"] == Lake.LOCATION_ID:
			entry["location_id"] = Lake.LEGACY_LOCATION_ID
	legacy["wand_pair"]["duplicate"]["location_id"] = Lake.LEGACY_LOCATION_ID
	assert(scene.apply_snapshot(legacy))
	assert(scene.actor.location_id == Lake.LOCATION_ID)
	assert(scene.wand_pair.duplicate.ground_location_id == Lake.LOCATION_ID)
	assert(legacy["wand_pair"]["duplicate"]["location_id"] == Lake.LEGACY_LOCATION_ID)
	assert(scene.exchange_nearby_wand())
	assert(scene.wand_pair.original.ground_location_id == Lake.LOCATION_ID)
	# A fabricated legacy address outside its old partition is not accepted.
	var invalid: Dictionary = legacy.duplicate(true)
	for entry in invalid["entities"]:
		if entry["id"] == scene.FRIDGE_ID:
			entry["location_id"] = Lake.LEGACY_LOCATION_ID
	var body = scene.actor
	assert(not scene.apply_snapshot(invalid) and scene.actor == body)
	# Walk around the same duplicate lake to the independent crystal caves.
	var crystal_path := [Vector2(2445, 550), Vector2(2735, 550),
		Vector2(2735, 420), Vector2(2850, 420), Valley.W7_ENTRY]
	for point in crystal_path:
		assert(await _walk_to(scene, point))
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
	assert(scene.actor.location_id == Valley.CRYSTAL_ID)
	assert(await _walk_to(scene, Crystal.NEAR_POINT))
	scene.crystal_observer.facing = Vector2.RIGHT
	scene._sync_crystal_observation()
	assert(not scene._surfaces.has(Crystal.BRIDGE) and scene._crystal_door_solid)
	scene.crystal_observer.facing = Vector2.LEFT
	scene._sync_crystal_observation()
	assert(scene._surfaces.has(Crystal.BRIDGE) and scene._crystal_door_solid)
	scene.set_luna_eyes(false)
	assert(scene._surfaces.has(Crystal.BRIDGE) and not scene._crystal_door_solid)
	assert(await _walk_to(scene, Crystal.FAR_POINT))
	assert(await _walk_to(scene, Crystal.ROOM_POINT))
	var closed_save: Dictionary = scene.make_snapshot()
	scene.set_luna_eyes(true)
	assert(scene._crystal_door_solid)
	assert(scene.apply_snapshot(closed_save))
	assert(not scene.crystal_observer.luna_eyes_open and not scene._crystal_door_solid)
	assert(await _walk_to(scene, Crystal.FAR_POINT))
	assert(await _walk_to(scene, Crystal.NEAR_POINT))
	scene.set_luna_eyes(true)
	assert(await _walk_to(scene, Valley.W7_ENTRY))
	var crystal_save: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(crystal_save))
	assert(scene.actor.location_id == Valley.CRYSTAL_ID)
	crystal_path.reverse()
	for point in crystal_path:
		assert(await _walk_to(scene, point))
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
	assert(await _walk_to(scene, Lake.SHORE))
	points.reverse()
	for point in points:
		assert(await _walk_to(scene, point))
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
	assert(await _walk_to(scene, Vector2(2140, 120)))
	assert(scene.actor.location_id == Valley.FOREST_ID)
	assert(scene.wand_pair.original.ground_location_id == Lake.LOCATION_ID)
	# The ordinary W1 lake has a physical dry loop, not a second duplicate pool.
	var lake_loop := [Vector2(2140, 220), Vector2(2130, 305), Vector2(2130, 351),
		Vector2(2055, 351), Vector2(2055, 485), Vector2(2190, 485),
		Vector2(2190, 425), Vector2(2240, 425)]
	for point in lake_loop:
		assert(await _walk_to(scene, point))
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
		if point == Vector2(2055, 485):
			assert(scene.actor.location_id == Valley.LOCATION_ID)
			var shore_save: Dictionary = scene.make_snapshot()
			assert(scene.apply_snapshot(shore_save))
			assert(scene.actor.location_id == Valley.LOCATION_ID)
	lake_loop.reverse()
	for point in lake_loop:
		assert(await _walk_to(scene, point))
		assert(scene.actor.motion.grounded and scene.actor.recoveries == 0)
	assert(scene.wand_pair.original.ground_location_id == Lake.LOCATION_ID)
	# W3 appears in the evening and is a separate persistent interior.
	for point in [Vector2(2140, 220), Vector2(2130, 305), Vector2(2130, 351),
			Vector2(2055, 351), Vector2(2005, 351), Valley.W3_VIEW]:
		assert(await _walk_to(scene, point), "tower approach %s" % point)
	assert(scene.world_clock.set_time_of_day(Clock.START_MINUTE))
	assert(not scene.interact())
	assert(scene.world_clock.set_time_of_day(Clock.EVENING_MINUTE))
	assert(scene.interact() and scene.actor.location_id == Valley.TOWER_ID)
	for point in [Vector2(3675, 435), Vector2(3675, 320), Vector2(3675, 245),
			Vector2(3675, 185), Valley.TOWER_UPPER_VIEW]:
		assert(await _walk_to(scene, point), "tower stair %s" % point)
	assert(scene.actor.motion.elevation == 18.0)
	assert(not scene.social.prism_owned and not scene._tower_field_note_near())
	var social_before: Dictionary = scene.social.snapshot()
	var access_before: Dictionary = scene.access.snapshot()
	# Seed only the instrument for this independent observation test.
	scene.social.prism_owned = true
	assert(scene.toggle_prism() and scene._tower_field_note_near())
	assert(scene._nearby_action() == "Рассмотреть чертежи Башни")
	assert(scene.interact() and scene.get_node("Interface/SaveNotice").text.contains("контур продолжается"))
	scene.set_luna_eyes(false)
	assert(not scene._tower_field_note_near())
	scene.set_luna_eyes(true)
	assert(scene.toggle_prism() and not scene._tower_field_note_near())
	scene.social.prism_owned = false
	assert(scene.social.snapshot() == social_before and scene.access.snapshot() == access_before)
	assert(scene.world_clock.set_time_of_day(Clock.NIGHT_MINUTE))
	var tower_save: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(tower_save) and scene.actor.location_id == Valley.TOWER_ID)
	for point in [Vector2(3675, 185), Vector2(3675, 245), Vector2(3675, 320),
			Vector2(3675, 400), Valley.TOWER_ENTRY]:
		assert(await _walk_to(scene, point), "tower descent %s" % point)
	assert(scene.interact() and scene.actor.location_id == Valley.LOCATION_ID)
	assert(not scene.interact())
	assert(scene.actor.recoveries == 0)
	# Visit the laboratory along the existing valley road, no quest gates.
	for point in [Vector2(2055, 351), Vector2(2130, 351), Vector2(2240, 351),
			Vector2(2240, 525), Vector2(2140, 525), Vector2(2140, 730), Mia.STATION]:
		assert(await _walk_to(scene, point), "Mia approach %s" % point)
	assert(Recipes.RECIPES.size() == 57 and Recipes.NAMES.size() == 45)
	assert(Recipes.resolve(["Tempo", "Limbo"]) == "ALC-R45")
	assert(Recipes.resolve(["Limbo", "Lumo"]) == "ALC-R30")
	assert(Recipes.resolve(["Pyro", "Lumo"]) == "ALC-R08")
	assert(Recipes.resolve(["Lumo", "Lumo"]).is_empty())
	assert(scene.interact() and scene._alchemy_panel.visible)
	scene._apply_lab_effect("ALC-R08")
	assert(scene._alchemy_light.enabled and not scene._alchemy_panel.visible)
	var glow_save: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(glow_save) and scene._alchemy_light.enabled)
	scene._apply_lab_effect("ALC-R09")
	assert(not scene._alchemy_light.enabled)
	scene._apply_lab_effect("ALC-R30")
	assert(scene.world_clock.phase() == Clock.Phase.NIGHT)
	# The second cave approach is a walkable elevated route, not a puzzle flag.
	for point in [Vector2(2075, 875), Vector2(2075, 950), Vector2(2075, 1010),
			Vector2(2075, 1080), Mia.UPPER_VIEW, Vector2(1725, 1080),
			Vector2(1725, 1010), Vector2(1725, 950), Vector2(1725, 880)]:
		assert(await _walk_to(scene, point), "Mia cave %s" % point)
	assert(scene.actor.motion.elevation == 0.0 and scene.actor.recoveries == 0)
	assert(not scene.actor._is_dry(Vector2(1820, 870), -24.0))
	# Bubble is a temporary overlay, with no permanent SWIM or water mutation.
	for point in [Vector2(1725, 950), Vector2(1725, 1010), Vector2(1725, 1080),
			Vector2(2075, 1080), Vector2(2075, 1010), Vector2(2075, 950),
			Vector2(2075, 875), Mia.STATION]:
		assert(await _walk_to(scene, point))
	assert(not scene.actor.can_swim())
	scene._apply_lab_effect("ALC-R21")
	assert(scene.actor.can_swim() and not scene._bubble_started)
	var bubble_save: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(bubble_save) and scene.actor.can_swim())
	for point in [Vector2(2140, 730), Vector2(2140, 525), Vector2(2240, 525),
			Vector2(2240, 351), Vector2(2125, 351)]:
		assert(await _walk_to(scene, point))
	# Descend into actual W1 water. Enter only when immersed.
	scene.actor.direction = Vector2.DOWN
	for tick in range(180):
		await physics_frame
		if scene._tunnel_action() == "Нырнуть в тоннель":
			break
	scene.actor.direction = Vector2.ZERO
	assert(scene._bubble_started and scene.interact())
	assert(scene.actor.location_id == Tunnel.LOCATION_ID)
	var wet_base: Dictionary = scene.actor.water_snapshot()
	assert(not wet_base["swim_enabled"])
	# Reach the opposite shelf through real water with the same temporary skill.
	scene.actor.direction = Vector2.RIGHT
	for tick in range(400):
		await physics_frame
		if scene.actor.position.x >= Tunnel.EAST_EXIT.x - 8.0:
			break
	scene.actor.direction = Vector2.ZERO
	assert(Tunnel.EAST.has_point(scene.actor.position), str(scene.actor.position))
	assert(scene.actor.motion.grounded)
	var tunnel_action: String = scene._tunnel_action()
	var arrival_checks: Array = []
	for point in Lake.TUNNEL_ARRIVALS:
		arrival_checks.append(scene._ordinary_arrival_is_safe(Lake.LOCATION_ID, point))
	assert(scene.interact() and scene.actor.location_id == Lake.LOCATION_ID, "Tunnel action=%s, safe arrivals=%s, pos=%s" % [tunnel_action, str(arrival_checks), str(scene.actor.position)])
	assert(Lake.TUNNEL_ARRIVALS.any(func(point): return scene.actor.position.distance_to(point) < 3.0))
	assert(scene.actor.motion.grounded and scene.actor._is_dry(scene.actor.position, scene.actor.motion.elevation))
	# Existing alternate entrance must also support a physical return from W6.
	scene._clear_bubble()
	assert(not scene.actor.can_swim())
	# Both ordinary pools use the same reversible corridor and return shelves.
	assert(Tunnel.WATER_SURFACES[0]["bounds"] == Tunnel.WATER)
	assert(scene._ordinary_arrival_is_safe(Valley.LOCATION_ID, Tunnel.W1_RETURN))
	var tunnel_return: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(tunnel_return) and scene.actor.location_id == Lake.LOCATION_ID)
	assert(scene._apply_alchemy("ALC-R21"))
	# Walk to a clear shore, then swim past the real shallow shelf before diving.
	# Stopping directly over the mouth leaves Luna standing on its -4 support.
	assert(await _walk_to(scene, Vector2(2465, 426)))
	scene.actor.direction = Vector2.RIGHT
	for tick in range(220):
		scene.actor.swim_intent = -1.0
		await physics_frame
		if scene._tunnel_action() == "Нырнуть в обратный тоннель":
			break
		if scene.actor.position.x >= Lake.SHALLOW_SURFACE["bounds"].end.x + 15.0:
			scene.actor.direction = Vector2.ZERO
	scene.actor.direction = Vector2.ZERO
	scene.actor.swim_intent = 0.0
	assert(scene._tunnel_action() == "Нырнуть в обратный тоннель", "W6 return mouth: %s Z=%s" % [scene.actor.position, scene.actor.motion.elevation])
	assert(scene.actor.motion.elevation <= -12.0 and scene.actor.can_swim())
	assert(scene.interact() and scene.actor.location_id == Tunnel.LOCATION_ID)
	scene.actor.direction = Vector2.LEFT
	for tick in range(400):
		await physics_frame
		if scene.actor.position.x <= Tunnel.WEST_EXIT.x + 8.0:
			break
	scene.actor.direction = Vector2.ZERO
	assert(Tunnel.WEST.has_point(scene.actor.position) and scene.actor.motion.grounded)
	assert(scene.interact() and scene.actor.location_id == Valley.LOCATION_ID)
	assert(scene.actor._is_dry(scene.actor.position, scene.actor.motion.elevation))
	scene._clear_bubble()
	assert(not scene.actor.can_swim())
	# The integrated ecology fixture has an original and unique DUPLICATE.
	scene.queue_free()
	await process_frame
	var ecology = Start.instantiate()
	ecology.keyboard = false
	ecology.observation_fixture = true
	ecology.ecology_fixture = true
	root.add_child(ecology)
	await physics_frame
	var snail = ecology.entities.get_entity(ecology.MIRROR_SNAIL)
	assert(snail != null and ecology._duplicate_holder() == snail)
	ecology.actor.position = Vector2(2945, 415)
	ecology.actor.motion.reset_on_surface(ecology.actor.position, 0.0)
	await physics_frame
	assert(ecology._duplicate_self(snail))
	var child = ecology.entities.get_entity(ecology.DUPLICATE_PREFIX + "1")
	assert(child != null and child != snail and child.record.category == "mirror_snail")
	assert(child.record.get_component("ABILITY_SET").get("instances", {}).is_empty())
	assert(ecology.ability_bank.move_instance(ecology.ENTITY_ID, snail.entity_id, ecology.DUPLICATE_MODULE_ID, true))
	assert(ecology._duplicate_holder() == null and not ecology._duplicate_self(snail))
	assert(not ecology.catalog_install_existing(child.entity_id, "DUPLICATE"))
	ecology.ori.ownership = 1
	ecology.actor.position = child.position + Vector2(32, 0)
	ecology.actor.motion.reset_on_surface(ecology.actor.position, child.motion.elevation)
	assert(ecology.catalog_install_existing(child.entity_id, "DUPLICATE"))
	assert(ecology._duplicate_holder() == child)
	ecology.ori.ownership = 0
	var child_id: String = child.entity_id
	var duplicate_save: Dictionary = ecology.make_snapshot()
	assert(ecology.apply_snapshot(duplicate_save))
	assert(ecology._duplicate_holder().entity_id == child_id)
	assert(ecology.entities.get_entity(ecology.MIRROR_SNAIL) != null)
	# Real contact at the shallow shelf, distinct from the snail module.
	ecology.actor.position = Vector2(2505, 420)
	ecology.actor.motion.elevation = -4.0
	ecology.actor.motion.grounded = true
	ecology._tick_lake(0.1)
	assert(ecology.entities.get_entity(ecology.LAKE_CHIBI_PREFIX + "1") != null)
	ecology._tick_lake(ecology.LAKE_INTERVAL)
	assert(ecology.entities.get_entity(ecology.LAKE_CHIBI_PREFIX + "2") != null)
	var stone = ecology.entities.get_entity(ecology.LAKE_STONE_ID)
	stone.position = Vector2(2508, 442)
	stone.motion.elevation = -4.0
	stone.motion.grounded = true
	ecology._tick_lake(0.0)
	var copy_id: String = ecology.LAKE_PROP_PREFIX + ecology.LAKE_STONE_ID
	assert(ecology.entities.get_entity(copy_id) != null)
	assert(not ecology._copy_lake_prop(stone))
	assert(ecology.entities.get_entity(copy_id).record.get_component("ABILITY_SET").get("instances", {}).is_empty())
	ecology.queue_free()
	await process_frame
	print("M3.89: unique DUPLICATE module and independent mirror offspring passed")
	quit()

# Isolated optional R08 use on the actual W4 walk. Restore the ordinary
# equipment-free snapshot before continuing the same route to the lake.
func _w4_light(scene: Node) -> bool:
	scene._update_alchemy_light()
	assert(not scene._w4_crystal_has_light() and not scene._w4_crystal_illuminated)
	var ordinary: Dictionary = scene.make_snapshot()
	var surfaces_before: int = scene._surfaces.size()
	var origin: Vector2 = scene.actor.position
	# Test setup represents already owning Mia's flask, not a W4 reward.
	scene.mia_experienced = true
	scene.flask_state = 1
	scene._fill_flask("ALC-R08")
	assert(scene.drink_flask())
	await physics_frame
	scene._update_alchemy_light()
	assert(scene._w4_crystal_has_light() and scene._w4_crystal_illuminated)
	var glowing: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(glowing))
	scene._update_alchemy_light()
	assert(scene._w4_crystal_illuminated and scene.actor.position.distance_to(origin) < 3.0)
	# The same actual local light cannot illuminate the crystal across the
	# independently addressed lake partition; walking remains available.
	assert(await _walk_to(scene, Vector2(2340, 425)))
	scene._update_alchemy_light()
	assert(scene._alchemy_glow.remaining > 0.0 and not scene._w4_crystal_has_light())
	assert(await _walk_to(scene, Vector2(2265, 425)))
	scene._update_alchemy_light()
	assert(scene._w4_crystal_illuminated)
	scene._fill_flask("ALC-R09")
	assert(scene.drink_flask())
	scene._update_alchemy_light()
	assert(not scene._w4_crystal_illuminated and scene._surfaces.size() == surfaces_before)
	assert(scene.apply_snapshot(ordinary))
	scene._update_alchemy_light()
	assert(not scene._w4_crystal_illuminated and scene.actor.position.distance_to(origin) < 3.0)
	print("W4 PASS: real local R08 reflection, save, distance/address, neutralization and ordinary route")
	assert(await _w4_body_light(scene))
	assert(scene.apply_snapshot(ordinary))
	return true


# Stage an existing regional animal at the dry crystal, then exercise the
# normal effect receiver and countdown. No new entity or unlock is created.
func _w4_body_light(scene: Node) -> bool:
	var identity := "W_QUIET_LIZARD"
	var source = scene.get_natural_fauna(identity)
	assert(source != null and not source.emits_local_light())
	var point := Vector2(2250, 399)
	assert(source.fits_walls_at(point, 0.0, source.foot_radius()))
	source.position = point
	source.motion.reset_on_surface(point, 0.0)
	source.location_id = Valley.LOCATION_ID
	assert(source.set_parameter("behavior_mode", "IDLE"))
	source._sync_projection()
	assert(scene._apply_consumable(scene.ConsumableProfile.RECIPES["ALC-R08"], source))
	await physics_frame
	assert(source.emits_local_light() and scene._w4_crystal_illuminated)
	assert(scene._alchemy_glow.remaining == 0.0)
	var remote := Vector2(2140, 190)
	assert(remote.distance_to(Valley.W4_CRYSTAL) > 220.0)
	scene._move_home_travelers(remote, Valley.FOREST_ID)
	await physics_frame
	assert(scene._w4_crystal_has_light() and scene._w4_crystal_illuminated)
	var saved: Dictionary = scene.make_snapshot()
	assert(scene.apply_snapshot(saved))
	source = scene.get_natural_fauna(identity)
	assert(source != null and source.emits_local_light() and scene._w4_crystal_illuminated)
	assert(scene._apply_consumable([{"id": "CLEAR"}], source))
	assert(not scene._w4_crystal_has_light())
	# A shorter valid GLOW payload tests natural expiration without skipping
	# the timer or changing the authored default R08 duration.
	assert(scene._apply_consumable([{"id": "GLOW", "value": 2}], source))
	assert(scene._w4_crystal_has_light())
	for frame in 180:
		await physics_frame
		if source.consumable_glow_remaining <= 0.0:
			break
	await physics_frame
	assert(not source.emits_local_light() and not scene._w4_crystal_has_light()
		and not scene._w4_crystal_illuminated)
	print("W4 BODY GLOW PASS: independent carrier, remote observer, saved effect and natural expiry")
	return true


func _rain_bridge_stone(scene: Node, return_point: Vector2) -> bool:
	var legacy: Dictionary = scene.make_snapshot()
	legacy["lake_layout"] = 1
	legacy["entities"] = legacy["entities"].filter(func(state): return state["id"] != Valley.RAIN_STONE_ID)
	assert(scene.apply_snapshot(JSON.parse_string(JSON.stringify(legacy))))
	var stone = scene.entities.get_entity(Valley.RAIN_STONE_ID)
	assert(stone != null and stone.position == Valley.RAIN_STONE_START)
	assert(await _walk_to(scene, Valley.RAIN_STONE_START - Vector2(56, 0)))
	assert(scene.select_wand_spell(3) and scene.cast_wand_spell(stone.position))
	assert(stone._impulse_velocity.x > 0.0)
	for frame in 90:
		await physics_frame
		if stone._impulse_velocity.length() < 1.0:
			break
	assert(stone.motion.grounded and Valley.RAIN_BRIDGE.has_point(stone.position), str(stone.position))
	assert(not scene.actor.motion._has_support(stone.position, 0.0, scene._decks, true))
	assert(await _walk_to(scene, return_point))
	var moved: Vector2 = stone.position
	assert(scene.apply_snapshot(JSON.parse_string(JSON.stringify(scene.make_snapshot()))))
	stone = scene.entities.get_entity(Valley.RAIN_STONE_ID)
	assert(stone != null and stone.position.is_equal_approx(moved))
	assert(scene.actor.recoveries == 0)
	print("W0 PASS: ordinary wind, physical hidden support, saved stone and dry return")
	return true


func _walk_to(scene: Node, point: Vector2) -> bool:
	for tick in range(180):
		var offset: Vector2 = point - scene.actor.position
		if offset.length_squared() < 9.0:
			scene.apply_player_input(Vector2.ZERO)
			await physics_frame
			return scene.actor.motion.grounded
		# At accelerated time a full input can step past the waypoint. Use
		# proportional analog input for the final step, keeping real physics.
		var step_length: float = scene.actor.WALK_SPEED * Engine.time_scale / Engine.physics_ticks_per_second
		scene.apply_player_input((offset / step_length).limit_length())
		await physics_frame
	scene.apply_player_input(Vector2.ZERO)
	push_error("Could not walk to %s at %s" % [point, scene.actor.position])
	return false
