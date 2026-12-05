extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = Adventure.Island
const Map = Island.WaterfallGuardian
const W1 = Island.Valley
const PINK := "W1_AXOLOTL_PINK"
const GOLD := "W1_AXOLOTL_GOLD"

var game: Adventure
var home: Island
var profile := "user://luna_axolotl_encounter_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 3.0
	game = Scene.instantiate()
	game.profile_path = profile
	home = game.get_node("Home")
	home.keyboard = false
	root.add_child(game)
	await physics_frame
	var legacy := home.make_snapshot()
	legacy.erase("axolotl_layout")
	legacy["entities"] = legacy["entities"].filter(func(entry): return not W1.AXOLOTLS.has(entry["id"]))
	assert(game.apply_local_rollback(legacy) and game.apply_local_rollback(legacy))
	assert(home.entities.query_ids({"category": Island.Axolotl.SPECIES}).size() == W1.AXOLOTLS.size())
	assert(home._set_wand_mode(home.AccessState.PLAYFUL))
	home._move_home_travelers(Island.SecretFinds.FLUTE_POINT, home.ForestBank.LOCATION_ID, Island.SecretFinds.FLUTE_HEIGHT)
	assert(home.interact() and home.flute_owned)
	home._move_home_travelers(Vector2(2210, 426), W1.LOCATION_ID)
	assert(home.world_clock.set_time_of_day(9 * 60 + 4))
	var pink := _body(PINK)
	var gold := _body(GOLD)
	for frame in 30:
		await physics_frame
		if pink.emotion == "AFFECTION" and gold.emotion == "AFFECTION":
			break
	assert(pink.attention == gold and gold.attention == pink and pink.emotion == "AFFECTION")
	assert(pink.get_parameter("luna_relation") == "NEUTRAL" and gold.get_parameter("luna_relation") == "NEUTRAL")
	assert(home.world_clock.set_time_of_day(9 * 60))
	for frame in 46:
		await physics_frame
		if W1.ORDINARY_POOL.has_point(pink.position) and W1.ORDINARY_POOL.has_point(gold.position) \
				and pink.motion.elevation < -1.0 and gold.motion.elevation < -1.0:
			break
	assert(pink.motion.elevation < -1.0 and gold.motion.elevation < -1.0)
	assert(home.perform_music(home.Music.PHRASES["M02"]))
	for frame in 70:
		await physics_frame
		if pink.motion.grounded and not W1.ORDINARY_POOL.has_point(pink.position):
			break
	assert(pink.motion.grounded and not W1.ORDINARY_POOL.has_point(pink.position),
		"M02 bank approach: %s at height %s" % [pink.position, pink.motion.elevation])
	for target: Vector2 in [Vector2(2208, 382), Vector2(2208, 351), Map.ENTRY]:
		assert(await _walk_to(target))
	for frame in 50:
		await physics_frame
		if home.waterfall_guardian._following_axolotl() != null:
			break
	assert(home.waterfall_guardian._following_axolotl() != null,
		"M02 portal approach: %s and %s while Luna is %s" % [pink.position, gold.position, home.actor.position])
	assert(home.interact() and home.actor.location_id == Map.PLACE)
	var visitor: Island.Axolotl
	for identity: String in W1.AXOLOTLS:
		var animal := _body(identity)
		if animal.location_id == Map.PLACE:
			assert(visitor == null)
			visitor = animal
	assert(visitor != null and visitor.position.distance_to(home.actor.position) < 55.0)
	var visitor_id := visitor.entity_id
	assert(visitor == pink or visitor == gold)
	assert(home.request_wand_parameter_edit(visitor_id, "LUNA_RELATION", "FRIEND"))
	assert(home.request_wand_parameter_edit(visitor_id, "BEHAVIOR_MODE", "FOLLOW"))
	assert(await _walk_to(Vector2(8511, 3105)))
	var guard := _body(Map.ID)
	assert(await _wait_for(guard, "AFFECTION"))
	assert(guard.attention == visitor and visitor.attention == guard)
	assert(not home.waterfall_guardian._is_hostile(guard) and guard.get_parameter("luna_relation") == "HOSTILE")

	home.mia_experienced = true
	home.flask_state = 1
	assert(await _throw_at_visitor(visitor, "ALC-R14"))
	assert(await _wait_for(guard, "JEALOUS") and home.waterfall_guardian._is_hostile(guard))
	assert(game.save_game() and game.load_game())
	visitor = _body(visitor_id)
	guard = _body(Map.ID)
	assert(visitor.alchemy_social_mode() == "CHARM" and visitor.get_parameter("luna_relation") == "FRIEND")
	assert(await _wait_for(guard, "JEALOUS"))
	assert(await _throw_at_visitor(visitor, "ALC-R09"))
	assert(await _wait_for(guard, "AFFECTION") and not home.waterfall_guardian._is_hostile(guard))
	assert(home.request_wand_parameter_edit(visitor_id, "BEHAVIOR_MODE", "FLEE"))
	assert(home.waterfall_guardian._is_hostile(guard), "The guard must react as soon as the visitor stops reciprocating")
	assert(home.request_wand_parameter_edit(visitor_id, "BEHAVIOR_MODE", "FOLLOW"))
	assert(home.request_wand_parameter_edit(visitor_id, "LUNA_RELATION", "LOVE"))
	assert(await _wait_for(guard, "JEALOUS"))
	assert(game.save_game() and game.load_game())
	visitor = _body(visitor_id)
	guard = _body(Map.ID)
	assert(visitor.location_id == Map.PLACE and visitor.get_parameter("luna_relation") == "LOVE")
	assert(await _wait_for(guard, "JEALOUS"))
	assert(home.request_wand_parameter_edit(visitor_id, "LUNA_RELATION", "FRIEND"))
	assert(await _wait_for(guard, "AFFECTION"))
	# Finish the original social route before exploring the optional reward.
	assert(await _walk_to(Map.LEAVE))
	for frame in 80:
		await physics_frame
		if home.waterfall_guardian._following_axolotl() == visitor:
			break
	assert(home.waterfall_guardian._following_axolotl() == visitor)
	assert(home.interact() and home.actor.location_id == W1.LOCATION_ID)
	assert(visitor.location_id == W1.LOCATION_ID and not game.white_discovered and home.social.meetings.is_empty())
	assert(await _compass_substitution())

	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("Axolotls: mutual W1 cues, real M02 escort, FOLLOW, Amora and LOVE jealousy, saved identity and safe retreat passed")
	quit()


func _body(identity: String) -> Island.Axolotl:
	return home.entities.get_entity(identity) as Island.Axolotl


func _throw_at_visitor(visitor: Island.Axolotl, recipe: String) -> bool:
	var reach := home.actor.foot_radius() + visitor.foot_radius() + 2.0
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
		var approach := visitor.position + direction * reach
		if not home._ordinary_arrival_is_safe(Map.PLACE, approach, visitor.motion.elevation):
			continue
		home._move_home_travelers(approach, Map.PLACE, visitor.motion.elevation)
		home._fill_flask(recipe)
		if not home._throw_flask(visitor.position):
			return false
		for frame in 110:
			await physics_frame
			if not is_instance_valid(home._flask_portion):
				return visitor.loves_luna() == (recipe == "ALC-R14")
		return false
	return false


func _wait_for(body: Island.Axolotl, mood: String) -> bool:
	for frame in 160:
		await physics_frame
		if body.emotion == mood:
			return true
	print("Expected ", mood, ", got ", body.emotion, " at ", body.position,
		" with ", body.attention.position if is_instance_valid(body.attention) else "no nearby axolotl")
	return false


func _walk_to(destination: Vector2) -> bool:
	for frame in 260:
		var offset: Vector2 = destination - home.actor.position
		if offset.length() <= 5.0:
			home.apply_player_input(Vector2.ZERO)
			return true
		home.apply_player_input(offset.normalized() * 0.38)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	print("Unable to reach ", destination, " from ", home.actor.position)
	return false


func _compass_substitution() -> bool:
	# Independent old, unowned profile: exactly one physical original migrates.
	var legacy := home.make_snapshot()
	legacy.erase("guardian_reward_layout")
	legacy["entities"] = legacy["entities"].filter(func(entry): return entry["id"] != Map.COMPASS_ID)
	assert(not home.highland.compass_owned and game.apply_local_rollback(legacy))
	assert(game.apply_local_rollback(home.make_snapshot()))
	var original := home.entities.get_entity(Map.COMPASS_ID) as Island.EntityBody
	assert(original != null and home.waterfall_guardian.familiar_reward_present())
	# The earlier test already walked the entire M02/courtship route. This
	# independent shelf fixture isolates actual physical copy and pickup.
	home._move_home_travelers(Map.NICHE_SHELF - Vector2(0, 12), Map.PLACE, Map.COMPASS_HEIGHT)
	assert(home.get_wand_editor_tabs(Map.COMPASS_ID).has("Общее"))
	var shell_id := home.request_wand_copy(Map.COMPASS_ID)
	assert(not shell_id.is_empty() and shell_id != Map.COMPASS_ID)
	var shell := home.entities.get_entity(shell_id) as Island.EntityBody
	assert(shell != null and shell.record.display_name == original.record.display_name)
	assert(shell.get_parameter("color") == original.get_parameter("color"))
	assert(not home.cycle_compass())
	assert(home._nearby_action() == "Взять Гравитационный компас" and home.interact())
	assert(home.highland.compass_owned and home.entities.get_entity(Map.COMPASS_ID) == null)
	assert(home.waterfall_guardian.familiar_reward_present())
	assert(game.save_game() and game.load_game())
	shell = home.entities.get_entity(shell_id) as Island.EntityBody
	assert(shell != null and home.waterfall_guardian.familiar_reward_present())
	# Carrying the shell removes its physical presence, even while nearby.
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.try_pick_up(shell))
	assert(not home.waterfall_guardian.familiar_reward_present())
	assert(home.highland.compass_owned and home.cycle_compass())
	assert(home.actor.try_drop())
	assert(game.save_game() and game.load_game())
	assert(home.highland.compass_owned and home.entities.get_entity(Map.COMPASS_ID) == null)
	assert(home.entities.get_entity(shell_id) != null)
	return true
