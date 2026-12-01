extends SceneTree
## Actual autonomous walks across meadow and city, one body and existing doors.
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Routes = preload("res://scripts/skeleton/friend_routes_2d.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game = Scene.instantiate()
	game.profile_path = "user://luna_friend_routes_%d.json" % OS.get_process_id()
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	var toffi = home.entities.get_entity(Island.City.TOFFI)
	assert(toffi != null and toffi.location_id == Island.Meadows.LOCATION_ID)
	assert(toffi.set_parameter("speed", 2.5))
	assert(home.world_clock.set_time_of_day(12 * 60))
	assert(await _reach(toffi, Routes.SHOP_TALK, 720), "Toffi shop position: %s" % str(toffi.position))
	assert(home.entities.get_entity(Island.City.TOFFI) == toffi and Island.City.SHOP.has_point(toffi.position))
	assert(home.social.meetings.is_empty() and home.antimemetic.stage == 0)
	# The shop conversation is not a substitute for the ordinary meadow meeting.
	home.actor.position = Routes.SHOP_TALK + Vector2(0, 30)
	home.actor.motion.reset_on_surface(home.actor.position, 0.0)
	home.actor.location_id = home._entity_location(home.actor.position)
	assert(home._toffi_shop_chat() and home._ordinary_friend_target() != "TOFFI")
	home.actor.position = Island.SPAWN
	home.actor.motion.reset_on_surface(home.actor.position, 0.0)
	home.actor.location_id = home._entity_location(home.actor.position)
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	assert(home.apply_snapshot(snapshot))
	toffi = home.entities.get_entity(Island.City.TOFFI)
	assert(is_equal_approx(float(toffi.get_parameter("speed")), 2.5))
	assert(toffi.set_parameter("ai_enabled", false))
	var stopped: Vector2 = toffi.position
	assert(home.world_clock.set_time_of_day(18 * 60))
	for tick in 10:
		await physics_frame
	assert(toffi.position.distance_to(stopped) < 1.0)
	assert(toffi.set_parameter("ai_enabled", true))
	assert(await _reach(toffi, Routes.TOFFI_MEADOW, 720), "Toffi return position: %s" % str(toffi.position))
	assert(home.entities.get_entity(Island.City.TOFFI) == toffi)
	var yuki = home.entities.get_entity(Island.City.YUKI)
	var ori = home.entities.get_entity(Island.City.ORI)
	assert(await _reach(yuki, Routes.YUKI_OUTSIDE[-1], 300), "Yuki evening position: %s" % str(yuki.position))
	assert(await _reach(ori, Routes.ORI_OUTSIDE[-1], 300), "Ori evening position: %s" % str(ori.position))
	var mia = home.entities.get_entity(Island.Life.MIA_ID)
	assert(await _reach(mia, Island.Life.MIA_ROUTE[-1], 360), "Mia evening position: %s" % str(mia.position))
	# The cafe is a normal destination even on a fresh world without invitations.
	assert(Routes.ORI_NIGHT_OUTSIDE[-1] == Island.City.DOORS[0]["outside"])
	assert(Routes.ORI_CAFE_INSIDE[0] == Island.City.DOORS[0]["inside"])
	assert(home.world_clock.set_time_of_day(22 * 60))
	assert(await _reach(ori, Routes.ORI_CAFE_INSIDE[-1], 720), "Ori night cafe position: %s" % str(ori.position))
	assert(home.entities.get_entity(Island.City.ORI) == ori and ori.location_id == Island.City.CAFE_ID)
	assert(home.evening_stage == 0 and home.social.invitations.is_empty())
	# RE11 is an ordinary causal episode, using the existing visitor and toast.
	var bread = home.entities.get_entity(Island.City.BREAD)
	assert(bread != null and not bread.get_parameter("alive"))
	var table_point: Vector2 = bread.position
	assert(bread.set_parameter("alive", true))
	assert(bread.set_parameter("ai_enabled", false))
	home._tick_cafe_bread()
	assert(bread.autonomous_destination == Vector2.INF)
	for tick in 12:
		await physics_frame
	assert(bread.position.distance_to(table_point) < 1.0)
	assert(bread.set_parameter("ai_enabled", true))
	assert(bread.set_parameter("speed", 1.5))
	var social_before: Dictionary = home.social.snapshot()
	var count_before: int = home.entities.list_ids().size()
	for tick in 240:
		if bread.motion.grounded and is_zero_approx(bread.motion.elevation) and bread.position.distance_to(Island.CAFE_BREAD_HIDE_POINT) < 12.0:
			break
		await physics_frame
	assert(bread.motion.grounded and is_zero_approx(bread.motion.elevation) and Island.CAFE_BREAD_ESCAPE.has_point(bread.position),
		"RE11 toast did not leave the real table: %s Z=%s" % [bread.position, bread.motion.elevation])
	assert(home.entities.get_entity(Island.City.BREAD) == bread and home.entities.list_ids().size() == count_before)
	assert(home.social.snapshot() == social_before and not game._has_confirmed_overload(game.journal))
	home.actor.position = Vector2(5680, 372)
	home.actor.motion.reset_on_surface(home.actor.position, 0.0)
	home.actor.location_id = home._entity_location(home.actor.position)
	assert(home._cafe_bread_action() == "Поговорить о хлебушке")
	# Ordinary meeting and invitation retain priority over optional chatter.
	assert(home.interact() and home.social.meetings.has("ORI"))
	assert(home.interact() and home.social.invitations.has("ORI"))
	assert(home.interact() and home.get_node("Interface/SaveNotice").text.contains("намазать"))
	assert(bread.set_parameter("behavior_mode", "IDLE"))
	home._tick_cafe_bread()
	assert(bread.autonomous_destination == Vector2.INF and home._cafe_bread_action().is_empty())
	assert(bread.set_parameter("behavior_mode", "WANDER"))
	home.actor.position = Island.SPAWN
	home.actor.motion.reset_on_surface(home.actor.position, 0.0)
	home.actor.location_id = home._entity_location(home.actor.position)
	var bread_point: Vector2 = bread.position
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	bread = home.entities.get_entity(Island.City.BREAD)
	assert(bread != null and bread.get_parameter("alive") and bread.position.distance_to(bread_point) < 1.0)
	yuki = home.entities.get_entity(Island.City.YUKI)
	ori = home.entities.get_entity(Island.City.ORI)
	mia = home.entities.get_entity(Island.Life.MIA_ID)
	assert(ori.location_id == Island.City.CAFE_ID and home.evening_stage == 0)
	assert(home.world_clock.set_time_of_day(9 * 60))
	assert(await _reach(yuki, Routes.YUKI_INSIDE[0], 300), "Yuki return position: %s" % str(yuki.position))
	assert(await _reach(ori, Routes.ORI_INSIDE[0], 900), "Ori return position: %s" % str(ori.position))
	assert(await _reach(mia, Island.Life.MIA_START, 360), "Mia return position: %s" % str(mia.position))
	assert(home.entities.get_entity(Island.City.YUKI) == yuki and home.entities.get_entity(Island.City.ORI) == ori)
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	# RE13: after reaching the original exit, Leia and the same turtle
	# walk independently into F3. The placements only set up the free path.
	var leia = home.entities.get_entity(Island.LEIA_ID)
	var turtle = home.entities.get_entity(Island.LEIA_TURTLE)
	assert(leia != null and turtle != null and not home.tamagotchi_owned)
	home._place_friend(leia, Island.LEIA_EXIT, 0.0)
	home._place_friend(turtle, Island.LEIA_SEAT, 0.0)
	home._tick_leia()
	assert(home.leia_free)
	assert(leia.set_parameter("speed", 2.5))
	assert(turtle.set_parameter("speed", 2.5))
	assert(home.world_clock.set_time_of_day(18 * 60))
	var forest_count: int = home.entities.list_ids().size()
	assert(await _reach(leia, Routes.LEIA_PATH[-1], 600), "RE13 Leia at %s" % leia.position)
	assert(await _reach(turtle, Routes.LEIA_TURTLE_PATH[-1], 600), "RE13 turtle at %s" % turtle.position)
	# Reaching an XY waypoint alone is insufficient: both residents must
	# actually stop on the same dry plane, away from the hidden flute steps.
	for tick in 45:
		if leia.motion.grounded and turtle.motion.grounded and leia.position.distance_to(Routes.LEIA_PATH[-1]) < 7.0 and turtle.position.distance_to(Routes.LEIA_TURTLE_PATH[-1]) < 7.0:
			break
		await physics_frame
	var reunion_state := "Leia %s Z=%s grounded=%s; turtle %s Z=%s grounded=%s" % [leia.position, leia.motion.elevation, leia.motion.grounded, turtle.position, turtle.motion.elevation, turtle.motion.grounded]
	assert(leia.motion.grounded and turtle.motion.grounded and is_zero_approx(leia.motion.elevation) and is_zero_approx(turtle.motion.elevation), reunion_state)
	assert(home._leia_reunion_line().contains("черепашка"), reunion_state)
	assert(home.entities.get_entity(Island.LEIA_TURTLE) == turtle and home.entities.list_ids().size() == forest_count)
	# Equal XY never grants recognition across different elevation planes.
	var same_plane: Vector2 = turtle.position
	turtle.motion.elevation = 18.0
	assert(home._leia_reunion_line().is_empty())
	home._place_friend(turtle, same_plane, 0.0)
	home._place_friend(home.actor, Vector2(1960, -280), 0.0)
	assert(home.interact() and home.social.meetings.has("LEIA") and not home.tamagotchi_owned)
	assert(home.get_node("Interface/SaveNotice").text.contains("наша черепашка"))
	assert(home.interact() and home.social.invitations.has("LEIA") and not home.tamagotchi_owned)
	# The recognition follows actual positions rather than a remembered flag.
	var turtle_point: Vector2 = turtle.position
	home._place_friend(turtle, Island.LEIA_SEAT, 0.0)
	assert(home._leia_reunion_line().is_empty())
	home._place_friend(turtle, turtle_point, 0.0)
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	leia = home.entities.get_entity(Island.LEIA_ID)
	turtle = home.entities.get_entity(Island.LEIA_TURTLE)
	assert(home._leia_reunion_line().contains("черепашка") and not home.tamagotchi_owned)
	assert(turtle.set_parameter("ai_enabled", false))
	var forest_stop: Vector2 = turtle.position
	home._place_friend(home.actor, Island.SPAWN, 0.0)
	assert(home.world_clock.set_time_of_day(9 * 60))
	for tick in 15:
		await physics_frame
	assert(turtle.position.distance_to(forest_stop) < 1.0)
	assert(turtle.set_parameter("ai_enabled", true))
	assert(await _reach(turtle, Island.LEIA_SEAT, 600), "RE13 turtle return: %s" % turtle.position)
	assert(await _reach(leia, Island.LEIA_EXIT, 600), "RE13 Leia return: %s" % leia.position)
	assert(home._leia_reunion_line().is_empty() and not home.tamagotchi_owned)
	assert(home.entities.get_entity(Island.LEIA_TURTLE) == turtle and home.entities.list_ids().size() == forest_count)
	game.queue_free()
	await process_frame
	print("Ordinary friend schedules, threshold travel, stable identity, save, autonomy and RE13 passed")
	quit()


func _reach(body: Node, point: Vector2, ticks: int) -> bool:
	for tick in ticks:
		if body.position.distance_to(point) < 12.0:
			return true
		await physics_frame
	return false
