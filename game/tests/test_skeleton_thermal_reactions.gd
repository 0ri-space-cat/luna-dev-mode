extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const FOX := "M_QUIET_FOX_N"

var path := "user://luna_thermal_test_%d.json" % OS.get_process_id()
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
	var baseline: Dictionary = home.make_snapshot()
	assert(await _mia_fern_walk())
	assert(home.apply_snapshot(baseline))
	assert(await _ordinary_wand_at_mia_lab())
	assert(home.apply_snapshot(baseline))
	assert(await _borrow_and_keep_mia_flask())
	assert(home.apply_snapshot(baseline))
	home.mia_experienced = true
	home.flask_state = 1
	assert(await _burn_and_extinguish())
	assert(await _wet_creatures())
	assert(await _melt_ice())
	assert(await _cold_recipes())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Thermal: Mia's original flask loan, dry route and gift; real throws, saved fire, water and Limbo, temporary pacification, Electro synergy, two thawed supports, chilled movement and saved statues passed")
	quit()


func _ordinary_wand_at_mia_lab() -> bool:
	assert(home.world_clock.set_time_of_day(9 * 60))
	var mia := home.entities.get_entity(Island.Life.MIA_ID) as Island.EntityBody
	assert(mia.position.distance_to(Island.Life.MIA_START) < 3.0)
	var shore := Vector2(1993, 874)
	var shallows := Vector2(1886, 874)
	home._move_home_travelers(shore, home._entity_location(shore))
	assert(home.access.wand_mode == home.AccessState.ORDINARY and home.flask_state == 0)
	assert(home.select_wand_spell(1) and home.cast_wand_spell(shallows) and await _finish_wand_shot())
	assert(home._lab_ice.remaining > 0.0 and home._surfaces.has(Island.Life.ICE[0]))
	var near_mia := mia.position + Vector2(-14, 8)
	home._move_home_travelers(near_mia, home._entity_location(near_mia))
	assert(home._mia_experiment_line().contains("замёрзла"))
	home._move_home_travelers(shore, home._entity_location(shore))
	assert(home.select_wand_spell(0) and home.cast_wand_spell(shallows) and await _finish_wand_shot())
	assert(home._lab_ice.remaining == 0.0 and not home._surfaces.has(Island.Life.ICE[0]))
	home._move_home_travelers(near_mia, home._entity_location(near_mia))
	assert(home._mia_experiment_line().is_empty())
	assert(home.flask_state == 0 and not ("MIA" in home.social.meetings))
	return true


func _borrow_and_keep_mia_flask() -> bool:
	assert(home.world_clock.set_time_of_day(9 * 60))
	var station := Island.MiaLab.STATION
	home._move_home_travelers(station, home._entity_location(station))
	var panel := home._alchemy_panel
	assert(home.interact() and panel.visible and not panel._borrow.visible)
	panel._buttons["Lumo"].button_pressed = true
	panel._mix()
	assert(not panel._try.disabled)
	panel._try.pressed.emit()
	assert(home.mia_experienced and not panel.visible and "MIA" in home.social.meetings)
	assert(home.interact() and panel._borrow.visible and not panel._fill.visible)
	panel._borrow.pressed.emit()
	assert(home.flask_state == 1 and panel.visible and panel._fill.visible and not panel._borrow.visible)
	panel._fill.pressed.emit()
	assert(home.flask_effect == "ALC-R08" and not panel.visible)
	assert(game.save_game() and game.load_game())
	assert(home.flask_state == 1 and home.flask_effect == "ALC-R08" and home._context_tools().count("") == 1)
	for point in [Vector2(2075, 875), Vector2(2075, 950), Vector2(2075, 1010),
			Vector2(2075, 1080), Vector2(1905, 1080)]:
		assert(await _walk_to_lab_point(point))
	for frame in 150:
		if home._mia_at_upper():
			break
		await physics_frame
	# Mia offers the flask even after the ordinary dry approach. Step into
	# the niche and use the borrowed flask to see its real reflected light.
	assert(home._mia_at_upper() and home.mia_cave_experience == home.MiaCaveExperience.ARRIVAL)
	assert(home._nearby_action() == "Поговорить с Мией")
	# Clear the lab's earlier sample before approaching the niche.
	home._apply_consumable([{"id": "CLEAR"}], home.actor)
	for point in [Vector2(1725, 1080), Vector2(1725, 1125)]:
		assert(await _walk_to_lab_point(point))
	assert(not home._mia_niche_has_light() and home.mia_cave_experience == home.MiaCaveExperience.ARRIVAL)
	assert(home.drink_flask())
	await physics_frame
	await physics_frame
	assert(home._mia_niche_illuminated and home.mia_cave_experience == home.MiaCaveExperience.CRYSTALS)
	var old_loan := home.make_snapshot()
	old_loan.erase("mia_cave_experience")
	assert(game.save_game() and home.apply_snapshot(old_loan))
	assert(home.flask_state == 1 and home.mia_cave_experience == home.MiaCaveExperience.ARRIVAL)
	assert(game.load_game() and home.mia_cave_experience == home.MiaCaveExperience.CRYSTALS)
	home._apply_consumable([{"id": "CLEAR"}], home.actor)
	assert(not home._mia_niche_has_light())
	for point in [Vector2(1725, 1080), Vector2(1905, 1080)]:
		assert(await _walk_to_lab_point(point))
	var friends_before := home.social.snapshot()
	assert(home._friend_invitation_target() == "MIA")
	assert(home._nearby_action() == "Поговорить с Мией" and home.interact())
	assert(home.flask_state == 2 and home.flask_effect == "ALC-R08" and home.social.snapshot() == friends_before)
	assert(home.get_node("Interface/SaveNotice").text.contains("кристаллы"))
	assert(home._nearby_action() == "Пригласить в кафе" and home.interact())
	assert(game.save_game() and game.load_game())
	assert(home.flask_state == 2 and home._context_tools().count("") == 1)
	assert(home.actor.recoveries == 0)
	return true


func _walk_to_lab_point(point: Vector2) -> bool:
	for frame in 160:
		var offset: Vector2 = point - home.actor.position
		if offset.length() <= 4.0:
			break
		home.apply_player_input(offset.normalized())
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	# A descending body needs time to make contact with the lower shelf.
	for frame in 45:
		if home.actor.motion.grounded:
			break
		await physics_frame
	return home.actor.position.distance_to(point) <= 4.0 and home.actor.motion.grounded


func _finish_wand_shot() -> bool:
	for frame in 90:
		await physics_frame
		if not is_instance_valid(home._wand_shot):
			return true
	return false


func _mix(element: String, recipe: String, other_elements: Array[String] = []) -> bool:
	var panel := home._alchemy_panel
	for previous in panel.selected.duplicate():
		panel._select(false, previous)
	panel._select(true, element)
	for other in other_elements:
		panel._select(true, other)
	panel._mix()
	if panel._effect != recipe or panel._fill.disabled:
		return false
	panel.fill_effect.emit(recipe)
	return home.flask_effect == recipe


func _burn_and_extinguish() -> bool:
	var branch := home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	assert(branch.get_parameter("material") == "WOOD" and not branch.get_parameter("alive"))
	var origin := branch.position - Vector2(95, 0)
	home._move_home_travelers(origin, home._entity_location(origin))
	assert(_mix("Pyro", "ALC-R03"))
	assert(home._throw_flask(branch.position) and await _finish_throw())
	assert(branch.thermal_state.get("mode") == "burn" and not branch.get_parameter("alive"))
	assert(game.save_game() and game.load_game())
	branch = home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	assert(branch.thermal_state.get("mode") == "burn")
	assert(_mix("Hydro", "ALC-R02"))
	assert(home._throw_flask(branch.position) and await _finish_throw())
	assert(branch.thermal_state.is_empty())

	home._move_home_travelers(Vector2(1937, 879), home._entity_location(Vector2(1937, 879)))
	assert(_mix("Pyro", "ALC-R03") and home.drink_flask())
	assert(home.actor.thermal_state.get("mode") == "burn")
	for frame in 36:
		await physics_frame
	assert(home.actor.get_parameter("health") < 100)
	home.apply_player_input(Vector2.LEFT)
	for frame in 70:
		await physics_frame
		if home.actor.thermal_state.is_empty():
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor._current_water() != null and home.actor.thermal_state.is_empty())
	return true


func _wet_creatures() -> bool:
	var fox := home.get_natural_fauna(FOX) as Island.EntityBody
	var patch := Vector2(370, 470)
	home._move_home_travelers(patch, home._entity_location(patch))
	home._place_friend(fox, patch + Vector2(93, 0), 0.0)
	fox.location_id = home._entity_location(fox.position)
	fox.set_parameter("ai_enabled", false)
	fox.set_parameter("luna_relation", "HOSTILE")
	fox.set_parameter("behavior_mode", "AUTO")
	fox.set_parameter("target_group", "LUNA")
	fox.set_parameter("sense_range", 3.0)
	fox.brain.direction_for(fox, home.entities, 0.1)
	assert(fox.brain.last_target_id == home.actor.entity_id)
	assert(_mix("Hydro", "ALC-R02"))
	assert(home._throw_flask(fox.position) and await _finish_throw())
	assert(fox.is_alchemically_wet() and fox._current_water() == null)
	assert(fox.brain.direction_for(fox, home.entities, 0.1) == Vector2.ZERO and fox.brain.last_target_id.is_empty())
	assert(fox.get_parameter("luna_relation") == "HOSTILE" and fox.get_parameter("behavior_mode") == "AUTO")
	var before_pause: Dictionary = fox.thermal_state.duplicate()
	assert(game.system_pause.begin(Island.SystemPause.EDITOR, home, home.actor))
	for frame in 6:
		await physics_frame
	assert(fox.thermal_state == before_pause)
	game.system_pause.finish()
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(FOX) as Island.EntityBody
	assert(fox.is_alchemically_wet() and fox.get_parameter("luna_relation") == "HOSTILE")
	assert(home._apply_alchemy("ALC-R02") and home.actor.is_alchemically_wet() and not home.actor.temporary_swim)
	assert(home._apply_alchemy("ALC-R09") and not home.actor.is_alchemically_wet())
	var before: int = fox.get_parameter("health")
	assert(_mix("Electro", "ALC-R07"))
	assert(home._throw_flask(fox.position) and await _finish_throw())
	assert(fox.get_parameter("health") == before - 16 and fox.electric_charge["armed"])
	assert(fox.electric_charge["remaining"] > 8.0)
	var guard := home.entities.get_entity(Island.WaterfallGuardian.ID) as Island.EntityBody
	assert(home.waterfall_guardian._is_hostile(guard))
	assert(home._apply_consumable([{"id": "HYDRO", "value": 1}], guard))
	assert(not home.waterfall_guardian._is_hostile(guard) and guard.get_parameter("luna_relation") == "HOSTILE")
	for frame in 55:
		await physics_frame
		if not guard.is_alchemically_wet():
			break
	assert(home.waterfall_guardian._is_hostile(guard))
	return true


func _melt_ice() -> bool:
	var near_creek := Vector2(1460, 346)
	home._move_home_travelers(near_creek, home._entity_location(near_creek))
	home.freeze_selected = true
	assert(home.interact() and home._surfaces.has(Island.Meadows.ICE_SURFACE))
	home.freeze_selected = false
	assert(_mix("Pyro", "ALC-R03"))
	assert(home._throw_flask(Island.Meadows.ICE_BOUNDS.get_center()) and await _finish_throw())
	assert(home.ice_remaining == 0.0 and not home._surfaces.has(Island.Meadows.ICE_SURFACE))
	var shore := Vector2(1993, 874)
	home._move_home_travelers(shore, home._entity_location(shore))
	assert(_mix("Hydro", "ALC-R20", ["Cryo"]))
	assert(home.drink_flask() and home._surfaces.has(Island.Life.ICE[0]) and not home.actor.is_alchemically_frozen())
	assert(_mix("Pyro", "ALC-R03"))
	assert(home._throw_flask(Vector2(1840, shore.y)) and await _finish_throw())
	assert(home._lab_ice.remaining == 0.0 and not home._surfaces.has(Island.Life.ICE[0]))
	# RE22: isolate the physical experiment from Mia's separate Q08 walk.
	# Place her on the east side of Luna, not between the flask and the ice.
	home.mia_route_step = Island.Life.MIA_ROUTE.size()
	var mia := home.entities.get_entity(Island.Life.MIA_ID) as Island.EntityBody
	home._place_friend(mia, Vector2(2020, 874), 0.0)
	home._move_home_travelers(Vector2(1993, 874), home._entity_location(Vector2(1993, 874)))
	assert(home._mia_experiment_line().is_empty())
	assert(_mix("Hydro", "ALC-R20", ["Cryo"]) and home.drink_flask())
	assert(home._mia_experiment_line().contains("замёрзла"))
	var social_before := home.social.snapshot()
	assert(game.save_game() and game.load_game())
	assert(home._mia_experiment_line().contains("замёрзла") and home.social.snapshot() == social_before)
	assert(_mix("Pyro", "ALC-R03"))
	assert(home._throw_flask(Vector2(1840, shore.y)) and await _finish_throw())
	assert(home._lab_ice.remaining == 0.0 and not home._surfaces.has(Island.Life.ICE[0]))
	assert(home._mia_experiment_line().is_empty())
	# RE22: a genuine glowing object, using the existing ALIVE and GLOW laws.
	# RE50's wet-object cold contract remains open; do not pretend a dead dry
	# prop accepts the living-creature ice recipe or change the global rules.
	mia = home.entities.get_entity(Island.Life.MIA_ID) as Island.EntityBody
	var branch := home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	home._place_friend(branch, Vector2(1950, 900), 0.0)
	assert(not home._apply_consumable(home.ConsumableProfile.RECIPES["ALC-R20"], branch))
	assert(not branch.is_alchemically_frozen() and home._mia_experiment_line().is_empty())
	assert(branch.set_parameter("alive", true))
	assert(home._apply_consumable(home.ConsumableProfile.RECIPES["ALC-R08"], branch))
	assert(branch.consumable_glow_remaining > 0.0 and home._mia_experiment_line().contains("светом"))
	assert(home._apply_consumable(home.ConsumableProfile.RECIPES["ALC-R09"], branch))
	assert(branch.consumable_glow_remaining == 0.0 and home._mia_experiment_line().is_empty())
	assert(branch.set_parameter("alive", false) and home.social.snapshot() == social_before)
	return true


func _cold_recipes() -> bool:
	var bank := Vector2(1460, 346)
	home._move_home_travelers(bank, home._entity_location(bank))
	assert(_mix("Cryo", "ALC-R05"))
	assert(home._throw_flask(Island.Meadows.ICE_BOUNDS.get_center()) and await _finish_throw())
	assert(home.ice_remaining > 6.0 and home._surfaces.has(Island.Meadows.ICE_SURFACE))
	assert(_mix("Hydro", "ALC-R37", ["Cryo", "Tempo"]))
	assert(home._throw_flask(Island.Meadows.ICE_BOUNDS.get_center()) and await _finish_throw())
	assert(home.ice_remaining > 74.0 and game.save_game() and game.load_game())
	assert(home.ice_remaining > 74.0 and home._surfaces.has(Island.Meadows.ICE_SURFACE))
	assert(_mix("Pyro", "ALC-R03"))
	assert(home._throw_flask(Island.Meadows.ICE_BOUNDS.get_center()) and await _finish_throw())
	assert(home.ice_remaining == 0.0)

	var fox := home.get_natural_fauna(FOX) as Island.EntityBody
	var patch := Vector2(370, 470)
	home._move_home_travelers(patch, home._entity_location(patch))
	home._place_friend(fox, patch + Vector2(93, 0), 0.0)
	var speed: float = fox.get_parameter("speed")
	assert(_mix("Cryo", "ALC-R05"))
	assert(home._throw_flask(fox.position) and await _finish_throw())
	assert(fox.thermal_state.get("mode") == "chill" and fox._can_act())
	assert(is_equal_approx(fox.movement_multiplier(), speed / 4.0) and fox.get_parameter("speed") == speed)
	assert(_mix("Cryo", "ALC-R20", ["Hydro"]))
	assert(home._throw_flask(fox.position) and await _finish_throw())
	assert(fox.is_alchemically_frozen() and not fox._can_act() and fox.get_parameter("alive"))
	assert(fox.thermal_state["remaining"] <= 40.0)
	assert(_mix("Hydro", "ALC-R37", ["Cryo", "Tempo"]))
	assert(home._throw_flask(fox.position) and await _finish_throw())
	assert(fox.thermal_state["remaining"] > 74.0)
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(FOX) as Island.EntityBody
	assert(fox.is_alchemically_frozen() and not fox._can_act())
	assert(_mix("Pyro", "ALC-R03"))
	assert(home._throw_flask(fox.position) and await _finish_throw())
	assert(fox.thermal_state.is_empty() and fox._can_act() and fox.get_parameter("speed") == speed)

	assert(_mix("Cryo", "ALC-R20", ["Hydro"]))
	assert(home.drink_flask() and home.actor.is_alchemically_frozen())
	assert(not home.actor.accepts_player_input() and home.actor.thermal_state["remaining"] <= 5.0)
	assert(home.world_clock.set_mode(Island.WorldClock.FAST))
	for frame in 165:
		await physics_frame
		if home.actor.accepts_player_input():
			break
	assert(home.actor.accepts_player_input())
	return true


func _finish_throw() -> bool:
	for frame in 145:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			return true
	return false


func _mia_fern_walk() -> bool:
	var start := Vector2(1725, 880)
	home._move_home_travelers(start, home._entity_location(start))
	assert(home._mia_fern.visible and home.flask_state == 0)
	var social_before: Dictionary = home.social.snapshot()
	var access_before: Dictionary = home.access.snapshot()
	var count_before: int = home.entities.list_ids().size()
	for point in [Vector2(1725, 950), Vector2(1725, 1010), Vector2(1725, 1080)]:
		assert(await _walk_to_lab_point(point))
	assert(home.actor.motion.elevation == 18.0 and home._mia_fern.visible)
	assert(await _walk_to_lab_point(Vector2(1725, 1125)))
	assert(not home._mia_fern.visible and home.wand_pair.original.carried)
	assert(game.save_game() and game.load_game() and not home._mia_fern.visible)
	assert(home.flask_state == 0 and home.entities.list_ids().size() == count_before)
	for point in [Vector2(1725, 1080), Vector2(1725, 1010), Vector2(1725, 950), start]:
		assert(await _walk_to_lab_point(point), "W2 fern return %s at %s Z=%s" % [point, home.actor.position, home.actor.motion.elevation])
	return home._mia_fern.visible and home.actor.recoveries == 0 and home.social.snapshot() == social_before and home.access.snapshot() == access_before
