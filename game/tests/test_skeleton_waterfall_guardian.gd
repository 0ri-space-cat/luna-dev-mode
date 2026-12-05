extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Map = preload("res://scripts/skeleton/waterfall_guardian_2d.gd")
const Access = preload("res://scripts/runtime2d/access_state_2d.gd")
var path := "user://luna_waterfall_guardian_test_%d.json" % OS.get_process_id()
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
	old_save.erase("guardian_layout")
	old_save["entities"] = old_save["entities"].filter(func(body): return body["id"] != Map.ID)
	assert(game.apply_local_rollback(old_save))
	var guard = home.entities.get_entity(Map.ID)
	assert(guard != null and guard.get_parameter("alive"))
	assert(_learn_lullaby())
	home._move_home_travelers(Vector2(2160, 299), Island.Valley.LOCATION_ID)
	assert(await _walk([Vector2(2162, 328), Map.ENTRY]) and home.interact())
	assert(home.actor.location_id == Map.PLACE and home.access.wand_mode == Access.ORDINARY)
	assert(home.get_wand_editor_tabs(Map.ID).is_empty())
	assert(await _walk([Map.LEAVE]) and home.interact())
	assert(home.actor.location_id == Island.Valley.LOCATION_ID)
	assert(await _walk([Map.ENTRY]) and home.interact())
	assert(await _walk([Vector2(8440, 3167)]))
	home.apply_player_input(Vector2.RIGHT)
	for frame in 120:
		await physics_frame
		if home.actor.motion.grounded and home.actor.motion.elevation < -18.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.motion.elevation < -18.0 and not home.actor.can_swim())
	assert(home.interact() and home.actor.position.is_equal_approx(Map.ARRIVAL))
	assert(await _fight_and_edit(guard))
	assert(await _walk([Vector2(8668, 3105), Vector2(8830, 3105), Map.FAR_EXIT]) and home.interact())
	assert(home.actor.location_id == Island.Lake.LOCATION_ID and home.actor.motion.grounded)
	assert(not game.white_discovered and home.social.meetings.is_empty())
	assert(game.ecology.episodes.is_empty() and home.access.wand_mode == Access.PLAYFUL)
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Waterfall guardian: physical branch, retreat, telegraphed hit, real HP, saved edit and independent lake arrival passed")
	quit()


func _fight_and_edit(guard: Node) -> bool:
	assert(await _walk([Vector2(8515, 3105)]))
	var director := home.waterfall_guardian
	var signaled := false
	for frame in 140:
		await physics_frame
		signaled = signaled or director._phase == "windup"
		if home.actor.get_parameter("health") < 100:
			break
	assert(signaled and director._phase == "opening", "%s at %s" % [director._phase, guard.position])
	assert(guard.position.distance_to(Map.CHOKE) < 12.0)
	assert(home.actor.get_parameter("health") == 100 - Map.DAMAGE)
	assert(director._bar.value == 100.0 and director._bar.visible)
	assert(home.access.set_wand_mode(Access.PLAYFUL))
	assert(await _walk([Vector2(8515, 3105)]))
	home.city_tools.owned.append("GRAVITY_GUN")
	assert(home.gravity_pull() and director._phase == "opening")
	home.apply_player_input(Vector2.RIGHT)
	var reached_above := false
	for frame in 95:
		await physics_frame
		reached_above = reached_above or home.actor.motion.elevation > guard.body_height()
		if home.actor.position.x >= 8633.0 and home.actor.motion.grounded:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(reached_above and home.actor.position.x >= 8633.0, str(home.actor.position))
	assert(guard.get_parameter("luna_relation") == "HOSTILE")
	assert(not home.get_wand_editor_tabs(Map.ID).is_empty())
	home._toggle_debug_editor()
	assert(is_instance_valid(home._debug_editor) and game.system_pause.mode == game.SystemPause.EDITOR)
	await create_timer(0.65, true, false, true).timeout
	assert(not is_instance_valid(home._debug_editor) and game.system_pause.mode.is_empty())
	assert("взревел" in home.get_node("Interface/SaveNotice").text and home.access.wand_mode == Access.PLAYFUL)
	assert(guard._roar_remaining > 0.0 and guard._roar_audio.stream.get_length() > 0.5)
	assert(home.wand_magic.set_enabled(home.wand_pair.held, 0, false))
	assert(home.wand_magic.set_enabled(home.wand_pair.held, Island.WandMagic.HACK, true))
	assert(await _open_guard_editor_with_shot(guard))
	var near_hit: Vector2 = home.actor.position
	home._move_home_travelers(guard.position + Vector2(245, 0), Map.PLACE)
	assert(director._can_interrupt_editor(guard))
	home._move_home_travelers(near_hit, Map.PLACE)
	await create_timer(0.65, true, false, true).timeout
	assert(not is_instance_valid(home._debug_editor) and game.system_pause.mode.is_empty())
	assert(await _throw_sleep_at_guard(guard))
	guard = home.entities.get_entity(Map.ID)
	assert(guard.get_parameter("asleep") and guard.get_parameter("alive") and not director._is_hostile(guard))
	assert(not director._can_interrupt_editor(guard) and guard.collision_layer == 0)
	# R45 is an independent way to collect the original, without music or
	# creating a shell. Walk from the actual successful potion throw.
	assert(await _walk([Vector2(8802, 3105), Vector2(8887, 3197), Map.NICHE_SHELF]))
	assert(guard.get_parameter("asleep") and home.actor.motion.elevation == Map.COMPASS_HEIGHT)
	assert(home._nearby_action() == "Взять Гравитационный компас" and home.interact())
	assert(home.highland.compass_owned and home.entities.get_entity(Map.COMPASS_ID) == null)
	assert(not director.familiar_reward_present() and not director._is_hostile(guard))
	assert(await _walk([Vector2(8887, 3197), Vector2(8802, 3105), Vector2(8515, 3105), near_hit]) and guard.get_parameter("asleep"))
	guard.take_nonlethal_damage(1)
	assert(not guard.get_parameter("asleep"))
	assert(_play_lullaby() and guard.get_parameter("alive") and guard.get_parameter("asleep"))
	assert(guard.sleep_remaining > 20.0 and guard.life_suspended_remaining == 0.0)
	assert(game.save_game() and game.load_game())
	guard = home.entities.get_entity(Map.ID)
	assert(guard.get_parameter("asleep") and guard.sleep_remaining > 20.0)
	home._toggle_debug_editor(Map.ID)
	assert(is_instance_valid(home._debug_editor))
	await create_timer(0.65, true, false, true).timeout
	assert(is_instance_valid(home._debug_editor))
	home._toggle_debug_editor()
	await create_timer(2.1).timeout
	assert(await _open_guard_editor_with_shot(guard))
	await create_timer(0.65, true, false, true).timeout
	assert(is_instance_valid(home._debug_editor) and guard.get_parameter("asleep"))
	home._toggle_debug_editor()
	guard.take_nonlethal_damage(1)
	assert(not guard.get_parameter("asleep") and guard.get_parameter("alive"))
	assert(home.request_wand_parameter_edit(Map.ID, "HEALTH", 54))
	assert(home.request_wand_parameter_edit(Map.ID, "LUNA_RELATION", "FRIEND"))
	home._toggle_debug_editor(Map.ID)
	assert(is_instance_valid(home._debug_editor))
	await create_timer(0.65, true, false, true).timeout
	assert(is_instance_valid(home._debug_editor))
	home._toggle_debug_editor()
	assert(game.save_game() and game.load_game())
	await physics_frame
	guard = home.entities.get_entity(Map.ID)
	assert(guard.get_parameter("health") == 54 and guard.get_parameter("luna_relation") == "FRIEND")
	assert(home.actor.get_parameter("health") == 75 and guard.collision_layer == 0)
	return true


func _throw_sleep_at_guard(guard: Node) -> bool:
	home.mia_experienced = true
	home.flask_state = 1
	home._fill_flask("ALC-R45")
	# Let the moving guardian complete its normal charge and aim from the
	# dry far-side span, outside the attack ring. A missed throw is not sleep.
	assert(await _walk([Vector2(8695, 3105)]))
	var director := home.waterfall_guardian
	var hit := false
	for attempt in 3:
		var opportunity := false
		for frame in 420:
			await physics_frame
			if director._phase == "opening" and director._elapsed < 2.4 \
					and guard.can_fall_asleep() and guard.position.distance_to(Map.CHOKE) < 12.0:
				opportunity = true
				break
		assert(opportunity, "Guardian did not present a grounded opening for an aimed throw")
		assert(home._throw_flask(guard.position))
		for frame in 120:
			await physics_frame
			if not is_instance_valid(home._flask_portion):
				break
		assert(not is_instance_valid(home._flask_portion), "Sleep portion never finished its flight")
		if guard.get_parameter("asleep"):
			hit = true
			break
	assert(hit and guard.get_parameter("alive"), "Real sleep portion missed guardian: phase=%s guard=%s Luna=%s" % [director._phase, guard.position, home.actor.position])
	assert(guard.life_suspended_remaining == 0.0 and guard.sleep_remaining > 0.0)
	assert(game.save_game() and game.load_game())
	await physics_frame
	await physics_frame
	return true


func _open_guard_editor_with_shot(guard: Node) -> bool:
	if not home.select_wand_spell(0) or not home.cast_wand_spell(guard.position):
		return false
	if not is_instance_valid(home._wand_shot) or is_instance_valid(home._debug_editor):
		return false
	for frame in 45:
		if is_instance_valid(home._debug_editor):
			return home._hack_editor_body == guard
		await physics_frame
	return false


func _learn_lullaby() -> bool:
	var hiding_place := Island.SecretFinds
	home._move_home_travelers(hiding_place.FLUTE_POINT, home.ForestBank.LOCATION_ID, hiding_place.FLUTE_HEIGHT)
	assert(home.interact() and home.flute_owned)
	var fox := home.entities.get_entity("F1_FOX") as Island.EntityBody
	var point := fox.position + Vector2(0, 35)
	home._move_home_travelers(point, home._entity_location(point))
	assert(_play_lullaby() and fox.get_parameter("alive") and fox.get_parameter("asleep"))
	assert(not home.entities.get_entity(Map.ID).get_parameter("asleep"))
	fox.take_nonlethal_damage(1)
	assert(not fox.get_parameter("asleep"))
	return true


func _play_lullaby() -> bool:
	assert(home._set_music_focus(true))
	for letter in home.Music.PHRASES["M11"]:
		assert(home._play_note(letter))
	var heard := home.perform_music(home.music.phrase)
	home._set_music_focus(false)
	return heard


func _walk(points: Array) -> bool:
	for point: Vector2 in points:
		for frame in 250:
			var gap: Vector2 = point - home.actor.position
			if gap.length_squared() < 9.0 and home.actor.motion.grounded:
				break
			home.apply_player_input((gap / 12.0).limit_length())
			await physics_frame
		home.apply_player_input(Vector2.ZERO)
		if home.actor.position.distance_to(point) > 3.0 or not home.actor.motion.grounded:
			push_error("Waterfall branch did not reach %s from %s at height %s" % [point, home.actor.position, home.actor.motion.elevation])
			return false
		await physics_frame
	return true
