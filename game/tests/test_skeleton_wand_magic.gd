extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Magic = preload("res://scripts/skeleton/wand_magic_2d.gd")
var path := "user://luna_wand_magic_test_%d.json" % OS.get_process_id()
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
	assert(home.access.wand_mode == home.AccessState.ORDINARY and home.flask_state == 0)
	var baseline: Dictionary = home.make_snapshot()
	baseline.erase("wand_magic")
	assert(home.apply_snapshot(baseline) and home.wand_magic.selected == 0)
	assert(not home.select_wand_spell(4))
	assert(await _context_wheel_hud())
	assert(home.apply_snapshot(baseline))
	assert(await _echo_yuki_bench())
	assert(home.apply_snapshot(baseline))
	assert(await _echo_and_stasis_mia())
	assert(home.apply_snapshot(baseline))
	assert(await _blink_on_mountain_stairs())
	assert(home.apply_snapshot(baseline))
	assert(await _blink_back_through_start_island())
	assert(home.apply_snapshot(baseline))
	assert(await _blink_to_coastal_rim())
	assert(home.apply_snapshot(baseline))
	assert(await _time_button_with_late_wand())
	assert(home.apply_snapshot(baseline))
	assert(await _stasis_on_collapsing_span())
	assert(home.apply_snapshot(baseline))
	assert(await _fire())
	assert(home.apply_snapshot(baseline))
	assert(await _ice_and_fire())
	assert(home.apply_snapshot(baseline))
	assert(await _wind_on_meadow_branch())
	assert(home.apply_snapshot(baseline))
	assert(await _swap_meadow_banks())
	assert(home.apply_snapshot(baseline))
	assert(await _lightning_and_wind())
	assert(home.access.wand_mode == home.AccessState.ORDINARY and home.flask_state == 0)
	assert(game.journal.serial == 0)
	assert(home.apply_snapshot(baseline))
	assert(await _two_wands())
	assert(home.apply_snapshot(baseline))
	assert(await _space_and_time())
	assert(home.apply_snapshot(baseline))
	assert(await _projections())
	assert(home.apply_snapshot(baseline))
	assert(await _phantom_great_tree())
	assert(home.apply_snapshot(baseline))
	assert(_catalogue_migration())
	assert(await _cave_interactions())
	assert(home.apply_snapshot(baseline))
	assert(_cave_legacy_clearance())
	assert(home.apply_snapshot(baseline))
	assert(await _highland_air_magic())
	assert(home.apply_snapshot(baseline))
	assert(await _forest_illusion())
	assert(home.apply_snapshot(baseline))
	assert(await _cave_grass_bridge())
	assert(home.apply_snapshot(baseline))
	assert(_late_magic())
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Wand magic: ordinary four slots, shared thermal/electric/wind contacts, mana, saved cooldown and flight, no flask or access upgrade passed")
	quit()


func _context_wheel_hud() -> bool:
	home.keyboard = true
	home._refresh_wand_hud()
	await process_frame
	var hud := home._wand_hud
	assert(hud.is_visible_in_tree() and hud._tool.tooltip_text.begins_with("Палочка"))
	for slot in 4:
		assert(hud._slots[slot].visible and hud._slots[slot].text.begins_with(str(slot + 1)))
	var spell_area := Vector2(400, 180)
	var tool_center := hud._tool.get_global_rect().get_center()
	await _scroll_at(tool_center)
	assert(home._active_city_tool == "wand" and home.wand_magic.selected == 0)
	await _scroll_at(spell_area)
	assert(home.wand_magic.selected == 1 and hud._slots[1].button_pressed)
	hud._slots[2].pressed.emit()
	assert(home.wand_magic.selected == 2 and hud._slots[2].button_pressed)
	home.wand_magic.cooldowns[2] = 1.5
	home._refresh_wand_hud()
	assert("1.5 с" in hud._slots[2].text)
	# Exercise the same owned-tool list used by the story rewards.
	home.tamagotchi_owned = true
	await _scroll_at(tool_center)
	assert(home._active_city_tool == "tamagotchi" and home.wand_magic.selected == 2)
	assert(not hud._slots[2].visible and hud._tool.tooltip_text.begins_with("Тамагочи"))
	await _scroll_at(spell_area)
	assert(home._active_city_tool == "tamagotchi" and home.wand_magic.selected == 2)
	await _scroll_at(tool_center)
	assert(home._active_city_tool == "wand" and home.wand_magic.selected == 2)
	assert(hud._slots[2].visible and home.wand_magic.cooldowns[2] > 0.0)
	home._world_map.show()
	await _scroll_at(spell_area)
	assert(not hud.visible and home.wand_magic.selected == 2)
	home._world_map.hide()
	home._refresh_wand_hud()
	assert(home.drop_held_wand())
	home._refresh_wand_hud()
	assert(not hud._slots[2].visible)
	assert(home.exchange_nearby_wand())
	home.keyboard = false
	return true


func _scroll_at(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	event.position = point
	event.global_position = point
	event.pressed = true
	root.push_input(event, true)
	await physics_frame
	await process_frame


func _fire() -> bool:
	var branch := home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	var origin := branch.position - Vector2(95, 0)
	home._move_home_travelers(origin, home._entity_location(origin))
	assert(home.select_wand_spell(0))
	assert(home.cast_wand_spell(branch.position))
	assert(home.player_mana == 90.0 and home.wand_magic.cooldowns[0] == 1.0)
	assert(not home.cast_wand_spell(branch.position))
	assert(home.select_wand_spell(2) and home.select_wand_spell(0))
	assert(home.wand_magic.cooldowns[0] == 1.0)
	var before := home._wand_shot.snapshot()
	assert(game.save_game() and game.load_game())
	assert(home._wand_shot.snapshot() == before and home.wand_magic.cooldowns[0] == 1.0)
	var invalid: Dictionary = home.make_snapshot()
	invalid["wand_magic"]["cooldowns"][0] = 100.0
	assert(not home.apply_snapshot(invalid) and is_instance_valid(home._wand_shot))
	assert(await _finish_shot())
	branch = home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	assert(branch.thermal_state.get("mode") == "burn" and not branch.get_parameter("alive"))
	return true


func _ice_and_fire() -> bool:
	var shore := Vector2(1460, 346)
	var opposite_bank := Vector2(1660, 346)
	var water := Island.Meadows.ICE_BOUNDS.get_center()
	home._move_home_travelers(shore, home._entity_location(shore))
	assert(home.select_wand_spell(1) and home.freeze_selected)
	assert(home.cast_wand_spell(water))
	assert(await _finish_shot())
	assert(home.ice_remaining > 0.0 and home._surfaces.has(Island.Meadows.ICE_SURFACE))
	assert(await _walk_dry_to(water))
	assert(Island.Meadows.CREEK.has_point(home.actor.position) and home.actor.motion.elevation == 0.0)
	assert(await _walk_dry_to(opposite_bank))
	assert(home.select_wand_spell(0) and not home.freeze_selected)
	assert(home.cast_wand_spell(water))
	assert(await _finish_shot())
	assert(home.ice_remaining == 0.0 and not home._surfaces.has(Island.Meadows.ICE_SURFACE))
	for point in [Vector2(1900, 346), Vector2(1900, 597), Vector2(1377, 597), Vector2(1377, 346), shore]:
		assert(await _walk_dry_to(point))
	assert(home.actor.location_id == Island.Meadows.LOCATION_ID)
	return true


func _walk_dry_to(point: Vector2) -> bool:
	for frame in 210:
		var offset: Vector2 = point - home.actor.position
		if offset.length() <= 5.0:
			break
		home.apply_player_input(offset.normalized())
		await physics_frame
		assert(home.actor.motion.grounded and home.actor._current_water() == null)
	home.apply_player_input(Vector2.ZERO)
	return home.actor.position.distance_to(point) <= 5.0


func _lightning_and_wind() -> bool:
	var patch := Vector2(370, 470)
	var fox := home.get_natural_fauna("M_QUIET_FOX_N") as Island.EntityBody
	home._move_home_travelers(patch, home._entity_location(patch))
	home._place_friend(fox, patch + Vector2(93, 0), 0.0)
	assert(fox.set_parameter("ai_enabled", false))
	var health: int = fox.get_parameter("health")
	assert(home.select_wand_spell(2) and home.cast_wand_spell(fox.position))
	assert(await _finish_shot())
	assert(fox.get_parameter("health") == health - 8 and fox.electric_charge["armed"])
	var start := fox.position
	assert(home.select_wand_spell(3) and home.cast_wand_spell(start))
	for frame in 8:
		await physics_frame
	assert(fox.position.x > start.x + 1.0)
	var mana := home.player_mana
	assert(home.drop_held_wand())
	assert(not home.cast_wand_spell(start) and home.player_mana == mana)
	assert(home.exchange_nearby_wand())
	home.player_mana = 0.0
	assert(home.select_wand_spell(0) and not home.cast_wand_spell(start))
	return true


func _two_wands() -> bool:
	var point := Vector2(370, 470)
	home._move_home_travelers(point, home._entity_location(point))
	var pair := home.wand_pair
	var first := home.WandPair.ORIGINAL
	var second := home.WandPair.DUPLICATE
	assert(pair.duplicate_in_water(point + Vector2(20, 0), home._entity_location(point)))
	assert(home.get_wand_editor_tabs(second).is_empty())
	assert(home._set_wand_mode(home.AccessState.PLAYFUL))
	assert(home.get_wand_editor_tabs(second).has("Заклинания"))
	assert(home.get_wand_editor_tabs(first).is_empty())
	assert(not home.request_wand_parameter_edit(second, "SPELL_POWER_0", 18))
	home._toggle_debug_editor(second)
	assert(is_instance_valid(home._debug_editor))
	assert(home.request_wand_parameter_edit(second, "SPELL_ENABLED_1", false))
	assert(home.request_wand_parameter_edit(second, "SPELL_POWER_0", 18))
	assert(not home.request_wand_parameter_edit(second, "SPELL_POWER_0", 21))
	assert(not home.request_wand_parameter_edit(second, "ACCESS_LEVEL", home.AccessState.DEVELOPER))
	home._toggle_debug_editor()
	assert(home.wand_magic.power(0) == 8 and home.wand_magic.slots == [0, 1, 2, 3])
	assert(home.exchange_nearby_wand())
	assert(home.wand_pair.held == second and home.wand_magic.power(0) == 18)
	assert(home.wand_magic.slots == [0, -1, 2, 3] and not home.select_wand_spell(1))
	assert(home.select_wand_spell(0) and home.wand_magic.cycle_slot(1) == 2)
	assert(home.cast_wand_spell(point + Vector2(95, 0)))
	assert(home._wand_shot.effects[0]["value"] == 18)
	assert(home.exchange_nearby_wand() and home.wand_magic.power(0) == 8)
	assert(home.wand_magic.cooldowns[0] > 0.0)
	assert(not home.cast_wand_spell(point + Vector2(95, 0)))
	assert(game.save_game() and game.load_game())
	assert(home.wand_pair.held == first and home._wand_shot.effects[0]["value"] == 18)
	var corrupted: Dictionary = home.make_snapshot()
	corrupted["wand_magic"]["loadouts"][second]["slots"] = [0, 0, 2, 3]
	assert(not home.apply_snapshot(corrupted) and home.wand_pair.held == first)
	assert(home.exchange_nearby_wand())
	assert(home.wand_magic.power(0) == 18 and home.wand_magic.slots[1] == -1)
	home._toggle_debug_editor(first)
	assert(is_instance_valid(home._debug_editor))
	assert(home.request_wand_parameter_edit(first, "SPELL_ENABLED_0", false))
	assert(home.request_wand_parameter_edit(first, "SPELL_ENABLED_0", true))
	assert(home.wand_magic.loadouts[first]["slots"] == [0, 1, 2, 3])
	home._toggle_debug_editor()
	assert(await _finish_shot())
	return true


func _equip(indices: Array, echo_seconds: int = 0, swap_reach: int = 0) -> bool:
	var point := Vector2(370, 470)
	home._move_home_travelers(point, home._entity_location(point))
	var second := home.WandPair.DUPLICATE
	assert(home.wand_pair.duplicate_in_water(point + Vector2(20, 0), home._entity_location(point)))
	assert(home._set_wand_mode(home.AccessState.PLAYFUL))
	home._toggle_debug_editor(second)
	assert(is_instance_valid(home._debug_editor))
	assert(not home.request_wand_parameter_edit(second, "SPELL_ENABLED_4", true))
	for index in 4:
		assert(home.request_wand_parameter_edit(second, "SPELL_ENABLED_" + str(index), false))
	for index in indices:
		assert(home.request_wand_parameter_edit(second, "SPELL_ENABLED_" + str(index), true))
	if echo_seconds > 0:
		assert(home.request_wand_parameter_edit(second, "SPELL_POWER_6", echo_seconds))
	if swap_reach > 0:
		assert(home.request_wand_parameter_edit(second, "SPELL_POWER_5", swap_reach))
	home._toggle_debug_editor()
	assert(home.exchange_nearby_wand())
	return true


func _echo_yuki_bench() -> bool:
	assert(_equip([6], 1))
	var start := Vector2(4985, 517)
	home._move_home_travelers(start, Island.City.CITY_ID)
	var bench := home.entities.get_entity(Island.City.BENCH) as Island.EntityBody
	assert(bench != null and bench.get_parameter("alive") and home.city_bench_active)
	var route_start := bench.position
	var past := Vector3.INF
	for frame in 130:
		await physics_frame
		past = home._phase_history.past_position(bench.entity_id, bench.get_instance_id(),
			home._phase_scene(bench.position), 1)
		if past.is_finite() and bench.position.x < past.x - 12.0 and home.city_bench_observed:
			break
	assert(past.is_finite() and past.x > bench.position.x + 12.0 and bench.position.x < route_start.x)
	var active_step := home.city_bench_step
	var programs := home.yuki.snapshot()
	assert(home.select_wand_spell(0) and home.cast_wand_spell(bench.position))
	assert(bench.position.is_equal_approx(Vector2(past.x, past.y)) and home.actor.position == start)
	assert(home.city_bench_active and home.city_bench_step == active_step and home.yuki.snapshot() == programs)
	for frame in 24:
		await physics_frame
	assert(bench.position.x < past.x - 5.0)
	return true


func _space_and_time() -> bool:
	assert(_equip([4, 5, 6, 7]))
	var target := Vector2(373, 502)
	var fox := home.get_natural_fauna("M_QUIET_FOX_N") as Island.EntityBody
	var fox_start := Vector2(463, 502)
	home._place_friend(fox, fox_start, 0.0)
	assert(fox.set_parameter("ai_enabled", false))
	assert(home.select_wand_spell(0))
	var mana := home.player_mana
	assert(not home.cast_wand_spell(Vector2(1300, 350)) and home.player_mana == mana)
	assert(home.cast_wand_spell(target) and home.actor.position == target)
	assert(home.select_wand_spell(1) and home.cast_wand_spell(fox.position))
	assert(home.actor.position == fox_start and fox.position == target)
	var past := Vector2(440, 455)
	home._place_friend(fox, past, 0.0)
	var history := home._phase_history
	for sample in 12:
		while not history.advance(0.25):
			pass
		history.observe(fox.entity_id, fox.get_instance_id(), home._phase_scene(fox.position),
			Vector3(fox.position.x, fox.position.y, 0.0))
		if sample == 1:
			home._place_friend(fox, target, 0.0)
	assert(fox.record.set_parameter("health", 72))
	assert(home.select_wand_spell(2) and home.cast_wand_spell(fox.position))
	assert(fox.position == past and fox.get_parameter("health") == 72)
	assert(fox.apply_impulse(Vector2(60, 0)))
	var impulse := fox._impulse_velocity
	var frozen_position := fox.position
	assert(home.select_wand_spell(3) and home.cast_wand_spell(fox.position))
	assert(fox.magic_stasis_remaining > 0.0 and not fox.apply_impulse(Vector2(100, 0)))
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna("M_QUIET_FOX_N") as Island.EntityBody
	assert(fox.magic_stasis_remaining > 0.0 and fox._impulse_velocity == impulse)
	assert(home.wand_spatial._stasis_target == fox)
	var malformed: Dictionary = home.make_snapshot()
	for state in malformed["entities"]:
		if state["id"] != fox.entity_id and state["id"] != home.actor.entity_id and state["life"]["alive"]:
			state["magic_stasis"] = 1.0
			break
	assert(not home.apply_snapshot(malformed) and home.wand_spatial._stasis_target == fox)
	for frame in 5:
		await physics_frame
	assert(fox.position == frozen_position and fox._impulse_velocity == impulse)
	for frame in 180:
		await physics_frame
		if fox.magic_stasis_remaining <= 0.0:
			break
	assert(fox.magic_stasis_remaining <= 0.0)
	for frame in 5:
		await physics_frame
	assert(fox.position.x > frozen_position.x)
	return true


func _projections() -> bool:
	assert(_equip([8, 9]))
	var actor := home.actor as Island.EntityBody
	var origin := actor.position
	var fox := home.get_natural_fauna("M_QUIET_FOX_N") as Island.EntityBody
	home._place_friend(fox, Vector2(463, 502), 0.0)
	assert(fox.set_parameter("ai_enabled", true))
	assert(fox.set_parameter("behavior_mode", "IDLE"))
	var count := home.entities.count_live()
	assert(home.select_wand_spell(0) and home.cast_wand_spell(Vector2(420, 502)))
	assert(fox.magic_illusion_target == Vector2(420, 502))
	assert(fox._wander_on_support(0.1).x < 0.0 and home.entities.count_live() == count)
	assert(home.select_wand_spell(1) and home.cast_wand_spell(actor.position))
	assert(home.phantom_active() and home.wand_spatial.phantom_deadline - Time.get_ticks_msec() <= 5000)
	assert(home.wand_spatial.is_processing())
	assert(not home.interact() and not home.cast_wand_spell(actor.position) and not game.save_game())
	home.apply_player_input(Vector2.RIGHT)
	while home.phantom_active() and home.wand_spatial.phantom_position.x <= origin.x + 5.0:
		await process_frame
	assert(home.phantom_active() and home.wand_spatial.phantom_position.x > origin.x and actor.position == origin)
	assert(home.entities.count_live() == count)
	home.wand_spatial.phantom_deadline = Time.get_ticks_msec() - 1
	home.wand_spatial._process(0.0)
	assert(not home.phantom_active() and actor.position == origin and not home.wand_spatial.is_processing())
	return true


func _catalogue_migration() -> bool:
	var magic := Magic.new()
	var old := magic.snapshot({})
	old["cooldowns"].resize(10)
	for config in old["loadouts"].values():
		config["powers"].resize(10)
		config["slots"] = [4, 5, 6, 9]
		config["selected"] = 4
	old["selected"] = 4
	assert(magic.restore(old))
	assert(magic.slots == [4, 5, 6, 9] and magic.selected == 4 and magic.cooldowns.size() == 12)
	assert(magic.loadouts[magic.retained]["powers"].size() == 12 and not magic.slots.has(Magic.SUPERNOVA))
	assert(not magic.set_enabled(magic.retained, Magic.HACK, true))
	return true


func _cave_interactions() -> bool:
	assert(_equip([Magic.HACK, 9]))
	var origin := Vector2(1708, 1140)
	var wall_aim := Vector2(1746, 1140)
	home._move_home_travelers(origin, home._entity_location(origin), 18.0)
	assert(home._phase_scene(origin) == home._phase_scene(wall_aim))
	assert(not home.actor.fits_walls_at(wall_aim, 18.0, home.actor.foot_radius()))
	# Actual Lumo portion returns to the player from the existing cave niche.
	home.mia_experienced = true
	home.flask_state = 1
	home._fill_flask("ALC-R08")
	assert(not home._mia_niche_has_light())
	assert(home._throw_flask(wall_aim))
	var bounced := false
	for frame in 90:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
		bounced = bounced or home._flask_portion.bounced
	assert(bounced and not is_instance_valid(home._flask_portion))
	assert(home._alchemy_glow.remaining > 0.0 and home._mia_niche_has_light())
	home._alchemy_glow.restore(0.0)
	home._update_alchemy_light()
	assert(not home._mia_niche_illuminated)
	# The same wall and actual collision path under both access levels.
	assert(home.select_wand_spell(0) and home.cast_wand_spell(wall_aim))
	bounced = false
	for frame in 90:
		await physics_frame
		if not is_instance_valid(home._wand_shot):
			break
		bounced = bounced or home._wand_shot.bounced
	await process_frame
	assert(bounced and not is_instance_valid(home._debug_editor))
	assert(home.access.wand_mode == home.AccessState.PLAYFUL)
	assert(home._set_wand_mode(home.AccessState.DEVELOPER))
	home.wand_magic.tick(2.0)
	assert(home.select_wand_spell(0) and home.cast_wand_spell(wall_aim))
	bounced = false
	for frame in 90:
		await physics_frame
		if not is_instance_valid(home._wand_shot):
			break
		if home._wand_shot.bounced and not bounced:
			bounced = true
			var reflected := home._wand_shot.snapshot()
			assert(game.save_game() and game.load_game())
			assert(home._wand_shot.snapshot() == reflected)
	await process_frame
	assert(bounced and is_instance_valid(home._debug_editor))
	home._toggle_debug_editor()
	# Projection can cross the ordinary rock; the body and ownership stay put.
	var count := home.entities.count_live()
	assert(home.select_wand_spell(1) and home.cast_wand_spell(origin))
	home.wand_spatial.move_phantom(Vector2.RIGHT)
	while home.phantom_active() and home.wand_spatial.phantom_position.x <= 1752.0:
		await process_frame
	assert(home.phantom_active() and home.wand_spatial.phantom_position.x > 1752.0)
	assert(home.actor.position == origin and home.entities.count_live() == count)
	home.wand_spatial.end_phantom()
	assert(not home.phantom_active() and home.actor.position == origin)
	return true


func _blink_on_mountain_stairs() -> bool:
	assert(_equip([4]))
	# The top tread projects over a real part of the lower mountain trail.
	var origin := Vector2(1740, 1530)
	var top := Vector2(1830, 1586)
	home._move_home_travelers(origin, Island.Mountain.MOUNTAIN)
	await physics_frame
	home._update_local_camera()
	assert(home.select_wand_spell(0))
	assert(home.cast_wand_spell(top - Vector2(0, 18)))
	assert(home.actor.position == top and home.actor.motion.elevation == 18.0)
	assert(home.actor.motion.grounded and home.actor.location_id == Island.Mountain.MOUNTAIN)
	assert(game.save_game() and game.load_game())
	assert(home.actor.position == top and home.actor.motion.snapshot()["anchor"] == [top.x, top.y, 18.0])
	home.wand_magic.tick(3.0)
	var mana := home.player_mana
	var oracle := Island.Mountain.ORACLE_POINT
	assert(home._entity_location(oracle) == Island.Mountain.ORACLE)
	assert(not home.cast_wand_spell(oracle - Vector2(0, 18)))
	assert(home.actor.position == top and home.player_mana == mana and home.wand_magic.cooldowns[4] == 0.0)
	assert(home.cast_wand_spell(origin))
	assert(home.actor.position == origin and home.actor.motion.elevation == 0.0 and home.actor.recoveries == 0)
	return true


func _blink_back_through_start_island() -> bool:
	assert(_equip([4]))
	# A return from the meadows, with the original sleeping yeti still on the bridge.
	var trail := Vector2(1020, 374)
	var west := Vector2(685, 374)
	var yeti := home.entities.get_entity(Island.BRIDGE_YETI_ID) as Island.EntityBody
	assert(yeti.get_parameter("asleep"))
	home._move_home_travelers(trail, Island.ISLAND_ID)
	home.apply_player_input(Vector2.LEFT)
	for frame in 130:
		await physics_frame
		if home.actor.position.x < 790.0 and absf(home.actor.velocity.x) < 0.1:
			break
	home.apply_player_input(Vector2.ZERO)
	var stopped := home.actor.position
	assert(stopped.x > yeti.position.x and stopped.x < 790.0 and home.actor.motion.grounded)
	var mana := home.player_mana
	assert(home.select_wand_spell(0) and not home.cast_wand_spell(yeti.position))
	assert(home.player_mana == mana and home.wand_magic.cooldowns[4] == 0.0)
	assert(home.spatial_shift.visible_world().has_point(west))
	assert(home.cast_wand_spell(west))
	assert(home.actor.position == west and home.actor.motion.grounded)
	assert(yeti.position == Island.BRIDGE_SPOT and yeti.get_parameter("asleep") and home.retreat_step == -1)
	assert(not home.has_donut and home.actor.recoveries == 0)
	return true


func _blink_to_coastal_rim() -> bool:
	assert(_equip([4]))
	assert(home.world_clock.set_time_of_day(12 * 60))
	var coast := Island.Coast
	var origin := Vector2(2732, 720)
	var rim := Vector2(2788, 720)
	var inner_rim := Vector2(2840, 720)
	home._move_home_travelers(origin, coast.LOCATION_ID)
	await physics_frame
	assert(home._coast_tide.surface == 30.0)
	assert(await _walk_dry_to(rim) and home.actor.motion.elevation == 0.0)
	assert(await _walk_dry_to(origin))
	assert(home.select_wand_spell(0))
	var mana := home.player_mana
	assert(not home.cast_wand_spell(inner_rim - Vector2(0, 18)))
	assert(home.player_mana == mana and home.wand_magic.cooldowns[4] == 0.0)
	assert(home.cast_wand_spell(rim - Vector2(0, 18)))
	assert(home.actor.position == rim and home.actor.motion.elevation == 18.0)
	assert(game.save_game() and game.load_game())
	assert(home.actor.location_id == coast.LOCATION_ID and home.actor.motion.elevation == 18.0)
	assert(await _walk_dry_to(inner_rim) and home.actor.location_id == coast.GROTTO_ID)
	assert(await _walk_dry_to(rim) and home.actor.location_id == coast.LOCATION_ID)
	assert(home.actor.recoveries == 0)
	return true


func _time_button_with_late_wand() -> bool:
	assert(_equip([4, 9]))
	var edge_map := Island.Edge
	var approach := Vector2(3710, 1308)
	var unstable := Vector2(3710, 1363)
	var far_bank := Vector2(3710, 1414)
	home._move_home_travelers(approach, edge_map.SERVICE)
	home.edge.elapsed = edge_map.INTACT_SECONDS + 1.0
	home._tick_edge(0.0)
	await physics_frame
	assert(not home._surfaces.has(edge_map.CYCLE_SPAN))
	assert(home.select_wand_spell(1) and home.cast_wand_spell(approach))
	home.apply_player_input(Vector2.DOWN)
	while home.phantom_active() and home.wand_spatial.phantom_position.y < far_bank.y:
		await process_frame
	assert(home.phantom_active(), "The projection must reach the far bank within its real-time limit")
	print("PHANTOM PASS: actual real-time crossing without transferring body")
	assert(home.actor.position == approach and not home.interact() and not home.edge.time_owned)
	home.wand_spatial.end_phantom()
	assert(home.select_wand_spell(0))
	var mana: float = home.player_mana
	assert(not home.cast_wand_spell(unstable) and home.player_mana == mana)
	assert(home.cast_wand_spell(far_bank) and home.actor.position == far_bank)
	assert(home.interact() and home.edge.time_owned)
	# Wait out the normal Blink cooldown without changing the state of the deck.
	for frame in 105:
		if home.wand_magic.cooldowns[4] <= 0.0:
			break
		await physics_frame
	assert(not home._surfaces.has(edge_map.CYCLE_SPAN))
	assert(home.cast_wand_spell(approach) and home.actor.position == approach)
	assert(home.actor.recoveries == 0 and home.edge.time_owned)
	return true


func _stasis_on_collapsing_span() -> bool:
	assert(_equip([7]))
	var edge := Island.Edge
	var approach := Vector2(3710, 1285)
	var crossing := Vector2(3710, 1360)
	home._move_home_travelers(approach, edge.SERVICE)
	home.edge.elapsed = edge.INTACT_SECONDS - 0.3
	home._tick_edge(0.0)
	assert(home.select_wand_spell(0) and home.cast_wand_spell(crossing))
	assert(await _walk_dry_to(crossing))
	assert(home.edge.elapsed > edge.INTACT_SECONDS and home.edge_span.stasis_remaining > 0.0)
	assert(home._surfaces.has(edge.CYCLE_SPAN) and home.actor.motion.elevation == 0.0)
	assert(_save_and_restore_span())
	assert(await _walk_dry_to(edge.DESK))
	assert(home.interact() and home.edge.time_owned)
	for frame in 130:
		if home.edge_span.motion.elevation < -4.0:
			break
		await physics_frame
	assert(home.edge_span.stasis_remaining == 0.0 and home.edge_span.is_exposed())
	assert(home.edge_span.motion.vertical_speed < 0.0 and not home._surfaces.has(edge.CYCLE_SPAN))
	assert(_save_and_restore_span())
	var falling_height := home.edge_span.motion.elevation
	await physics_frame
	await physics_frame
	assert(home.edge_span.motion.elevation < falling_height and home.edge.time_owned)
	for frame in 390:
		if home._surfaces.has(edge.CYCLE_SPAN):
			break
		await physics_frame
	assert(home._surfaces.has(edge.CYCLE_SPAN) and home._edge_action() != "Взять Кнопку времени")
	assert(await _walk_dry_to(approach))
	# A later attempt catches a beam that already has downward velocity.
	home.edge.elapsed = edge.INTACT_SECONDS - 0.08
	for frame in 20:
		if home.edge_span.motion.elevation < -5.0:
			break
		await physics_frame
	var moving_height := home.edge_span.motion.elevation
	var moving_speed := home.edge_span.motion.vertical_speed
	assert(moving_height < 0.0 and moving_speed < 0.0)
	assert(home.select_wand_spell(0) and home.cast_wand_spell(crossing - Vector2(0, moving_height)))
	for frame in 12:
		await physics_frame
	assert(home.edge_span.motion.elevation == moving_height and home.edge_span.motion.vertical_speed == moving_speed)
	assert(_save_and_restore_span())
	for frame in 140:
		if home.edge_span.stasis_remaining <= 0.0:
			break
		await physics_frame
	await physics_frame
	await physics_frame
	assert(home.edge_span.motion.elevation < moving_height and home.edge_span.motion.vertical_speed < moving_speed)
	return home.actor.recoveries == 0 and home.edge.time_owned


func _save_and_restore_span() -> bool:
	var phase: float = home.edge.elapsed
	var motion: Dictionary = home.edge_span.snapshot()
	var point: Vector2 = home.actor.position
	return game.save_game() and game.load_game() and home.edge.elapsed == phase \
		and home.edge_span.snapshot() == motion and home.actor.position == point


func _highland_air_magic() -> bool:
	assert(_equip([5, 7]))
	var origin := Vector2(1825, 1735)
	home._move_home_travelers(origin, home._entity_location(origin))
	assert(home.world_clock.set_time_of_day(9 * 60 + 1))
	var ray := home.entities.get_entity(Island.Mountain.RAY_ID) as Island.EntityBody
	assert(ray.can_fly() and ray.motion.grounded)
	# Real take-off from the existing H3 resident, not a synthetic target.
	for frame in 100:
		await physics_frame
		if not ray.motion.grounded and ray.motion.elevation >= 22.0:
			break
	assert(not ray.motion.grounded and ray.motion.elevation >= 22.0)
	assert(ray.apply_impulse(Vector2(18, 0), 15.0))
	var airborne := ray.position
	var height := ray.motion.elevation
	var vertical := ray.motion.vertical_speed
	var impulse := ray._impulse_velocity
	assert(home.select_wand_spell(1) and home.cast_wand_spell(airborne - Vector2(0, height + 8.0)))
	assert(ray.magic_stasis_remaining > 0.0)
	assert(game.save_game() and game.load_game())
	ray = home.entities.get_entity(Island.Mountain.RAY_ID) as Island.EntityBody
	assert(ray.motion.elevation == height and ray.motion.vertical_speed == vertical and ray._impulse_velocity == impulse)
	for frame in 140:
		await physics_frame
		if ray.magic_stasis_remaining <= 0.0:
			break
	assert(ray.magic_stasis_remaining <= 0.0)
	var destination := ray.position
	var destination_height := ray.motion.elevation
	assert(not ray.motion.grounded and destination_height > 0.0)
	assert(home.select_wand_spell(0) and home.cast_wand_spell(destination - Vector2(0, destination_height + 8.0)))
	assert(home.actor.position == destination and not home.actor.motion.grounded and ray.position == origin)
	assert(home.actor.motion.snapshot()["anchor"] == [origin.x, origin.y, 0.0])
	var swapped_height := home.actor.motion.elevation
	assert(is_equal_approx(swapped_height, destination_height))
	assert(game.save_game() and game.load_game())
	assert(not home.actor.motion.grounded and home.actor.motion.elevation == swapped_height)
	for frame in 100:
		await physics_frame
		if home.actor.motion.grounded:
			break
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 0.0)
	return true


func _forest_illusion() -> bool:
	assert(_equip([8]))
	var origin := Vector2(2010, 106)
	var lure := Vector2(2010, 55)
	home._move_home_travelers(origin, home._entity_location(origin))
	var leia := home.entities.get_entity(Island.LEIA_ID) as Island.EntityBody
	var fox := home.entities.get_entity("F1_FOX") as Island.EntityBody
	var trollik := home.entities.get_entity("F1_TROLLIK") as Island.EntityBody
	assert(not home.leia_free and not home.tamagotchi_owned)
	var original_fox := fox.position
	var original_trollik := trollik.position
	var count := home.entities.count_live()
	assert(home.select_wand_spell(0) and home.cast_wand_spell(lure))
	assert(fox.magic_illusion_target == lure and trollik.magic_illusion_target == lure and not leia.magic_illusion_target.is_finite())
	for frame in 180:
		await physics_frame
		if home.leia_free:
			break
	assert(home.leia_free and leia.position.distance_to(Island.LEIA_EXIT) < 8.0)
	assert(fox.position.distance_to(original_fox) > 20.0 and trollik.position.distance_to(original_trollik) > 20.0)
	assert(home.entities.count_live() == count and not home.tamagotchi_owned)
	return true


func _cave_grass_bridge() -> bool:
	var bank := Vector2(1960, 870)
	home._move_home_travelers(bank, home._entity_location(bank))
	home.mia_experienced = true
	home.flask_state = 1
	home._fill_flask("ALC-R40")
	assert(home._throw_flask(Vector2(1820, 870)))
	for frame in 110:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(home.alchemy_supports.snapshot().size() == 1)
	assert(home.alchemy_supports.snapshot()[0]["kind"] == "GRASS_BRIDGE")
	home.apply_player_input(Vector2.LEFT)
	for frame in 90:
		await physics_frame
		if home.actor.position.x < 1870.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.motion.grounded and Island.MiaLab.SHALLOW.has_point(home.actor.position))
	assert(game.save_game() and game.load_game() and home.actor.motion.grounded)
	home.apply_player_input(Vector2.LEFT)
	for frame in 100:
		await physics_frame
		if home.actor.position.x < 1760.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(Island.MiaLab.FAR_BANK.has_point(home.actor.position) and home.actor.motion.grounded)
	assert(home.alchemy_supports.plan("GRASS_BRIDGE", Vector2(1850, 828), 0.0, 30.0).is_empty())
	assert(game.load_game() and Island.MiaLab.SHALLOW.has_point(home.actor.position))
	home.alchemy_supports.tick(45.0, home.entities.list_ids())
	for frame in 20:
		await physics_frame
	assert(home.alchemy_supports.snapshot().is_empty() and home.actor.motion.elevation < 0.0)
	home.apply_player_input(Vector2.RIGHT)
	for frame in 170:
		await physics_frame
		if Island.MiaLab.LOWER.has_point(home.actor.position) and home.actor.motion.grounded:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(Island.MiaLab.LOWER.has_point(home.actor.position) and home.actor.motion.grounded)
	return true


func _cave_legacy_clearance() -> bool:
	var original := Vector2(1746, 1137)
	var approach := Vector2(1700, 1137)
	home._move_home_travelers(approach, home._entity_location(approach), 18.0)
	var state := home.make_snapshot()
	for entry: Dictionary in state["entities"]:
		if entry["id"] == Island.ENTITY_ID:
			entry["position"] = [original.x, original.y]
			entry["motion"]["anchor"] = [original.x, original.y, 18.0]
	assert(not home.apply_snapshot(state))
	state["address_schema"] = Island.CAVE_CLEARANCE_SCHEMA - 1
	assert(home.apply_snapshot(state))
	var safe := home.actor.position
	assert(safe.distance_to(original) < 30.0 and safe != original)
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 18.0)
	assert(home.actor.motion.snapshot()["anchor"] == [safe.x, safe.y, 18.0])
	assert(game.save_game() and game.load_game() and home.actor.position == safe)
	return true


func _late_magic() -> bool:
	assert(_equip([Magic.SUPERNOVA, Magic.HACK]))
	var fox := home.get_natural_fauna("M_QUIET_FOX_N") as Island.EntityBody
	home._place_friend(fox, home.actor.position + Vector2(55, 0), 0.0)
	assert(fox.set_parameter("ai_enabled", false))
	assert(home.select_wand_spell(0) and home.cast_wand_spell(home.actor.position))
	assert(fox._impulse_velocity.x > 0.0 and game.journal.serial == 0 and game.events.reserved_work == 72.0)
	assert(not home.cast_wand_spell(home.actor.position))
	assert(home.select_wand_spell(1) and home.cast_wand_spell(home.actor.position + Vector2(120, 0)))
	assert(home._wand_shot.reflects and home._wand_shot.wall_reflection_only)
	var shot := home._wand_shot.snapshot()
	assert(not home.FlaskPortion.valid_snapshot(shot) and home.FlaskPortion.valid_snapshot(shot, true))
	assert(game.save_game() and game.load_game() and home._wand_shot.reflects)
	home._wand_shot.free()
	home._open_hack_impact(home.actor.entity_id, home.actor.get_instance_id())
	assert(not is_instance_valid(home._debug_editor))
	assert(home._set_wand_mode(home.AccessState.DEVELOPER))
	home._open_hack_impact(home.actor.entity_id, home.actor.get_instance_id())
	assert(is_instance_valid(home._debug_editor))
	home._toggle_debug_editor()
	fox = home.get_natural_fauna("M_QUIET_FOX_N") as Island.EntityBody
	home._place_friend(fox, home.actor.position + Vector2(130, 0), 0.0)
	home._open_hack_impact(fox.entity_id, fox.get_instance_id())
	assert(is_instance_valid(home._debug_editor))
	home._toggle_debug_editor()
	assert(home.get_wand_editor_tabs(fox.entity_id).is_empty())
	game.events.clear_pending()
	# Refill for a controlled rapid-cast test; mana is tested independently above.
	home.player_mana = home.RESOURCE_MAX
	home.wand_magic.tick(2.0)
	assert(home.select_wand_spell(0) and home.cast_wand_spell(home.actor.position))
	home.wand_magic.tick(2.0)
	game.events.advance_work(2.0)
	assert(home.cast_wand_spell(home.actor.position))
	home.wand_magic.tick(2.0)
	game.events.advance_work(2.0)
	# The third rapid cast crosses the shared budget. No fabricated events.
	assert(not home.cast_wand_spell(home.actor.position) and not game.journal.pending.is_empty())
	var safe_origin: Vector2 = home.actor.position
	game._finish_recovery()
	assert(game.journal.pending.is_empty() and game.journal.serial == 1 and game.events.reserved_work == 0.0)
	assert(home.actor.position == safe_origin and home.wand_magic.slots.has(Magic.SUPERNOVA))
	return true


func _finish_shot() -> bool:
	for frame in 145:
		await physics_frame
		if not is_instance_valid(home._wand_shot):
			return true
	return false


func _wind_on_meadow_branch() -> bool:
	var meadow := Island.Meadows.LOCATION_ID
	var branch := home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	var initial := branch.position
	var health: int = branch.get_parameter("health")
	var mass: float = branch.get_parameter("mass")
	var count: int = home.entities.list_ids().size()
	# The original branch lies on the west bank. Wind slides it away from
	# the creek, without a new prop, spell or special-case movement.
	home._move_home_travelers(initial + Vector2(70, 0), meadow)
	assert(home.select_wand_spell(3) and home.cast_wand_spell(initial))
	for frame in 12:
		await physics_frame
	assert(branch.position.x < initial.x - 3.0 and branch._impulse_velocity.x < 0.0)
	var moved := branch.position
	assert(game.save_game() and game.load_game())
	branch = home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	assert(branch.position.distance_to(moved) < 1.0 and branch._impulse_velocity.x < 0.0)
	for frame in 90:
		await physics_frame
		if branch._impulse_velocity.length() < 1.0:
			break
	assert(branch.position.x < moved.x and branch.motion.grounded and branch.location_id == meadow)
	assert(branch.get_parameter("health") == health and branch.get_parameter("mass") == mass)
	assert(branch.get_parameter("pickable") and home.entities.list_ids().size() == count)
	assert(home._plank_surface.is_empty() and home.access.wand_mode == home.AccessState.ORDINARY)
	return home.actor.recoveries == 0 and home.wand_pair.original.carried

func _phantom_great_tree() -> bool:
	assert(_equip([9]))
	# Existing meadow, original Camera, actual gap: no placed test entity
	# or modified wall. The projection is smaller than the ordinary body.
	var origin := Vector2(1770, 345)
	home._move_home_travelers(origin, Island.Meadows.LOCATION_ID)
	await physics_frame
	assert(home._great_tree.visible and not home._great_tree_camera_revealed)
	assert(home.actor.body_size == 1.0 and not home.highland.camera_owned)
	var entity_count := home.entities.count_live()
	var access_before: Dictionary = home.access.snapshot()
	assert(home.select_wand_spell(0) and home.cast_wand_spell(origin))
	home.apply_player_input(Vector2.UP)
	while home.phantom_active() and home.wand_spatial.phantom_position.y > Island.Mountain.CAMERA_POINT.y + 2.0:
		await process_frame
	assert(home.phantom_active(), "M2: scouting projection expired before reaching the pocket")
	home.apply_player_input(Vector2.ZERO)
	await physics_frame
	await process_frame
	assert(Island.Mountain.TREE_POCKET.has_point(home.wand_spatial.phantom_position))
	assert(not home._great_tree.visible and home._great_tree_camera_revealed, "M2: Camera remains hidden from the scouting view")
	assert(home.actor.position.is_equal_approx(origin) and home.actor.body_size == 1.0)
	assert(home._nearby_action().is_empty() and not home.interact() and not game.save_game())
	assert(not home.highland.camera_owned and home.entities.count_live() == entity_count)
	home.wand_spatial.end_phantom()
	assert(not home.phantom_active() and home._great_tree.visible and not home._great_tree_camera_revealed)
	assert(home.actor.position.is_equal_approx(origin) and home.actor.location_id == Island.Meadows.LOCATION_ID)
	assert(not home.highland.camera_owned and home.access.snapshot() == access_before)
	return true

func _swap_meadow_banks() -> bool:
	# Return with a legitimately configured late wand. The fox is the existing
	# M2 resident; neither its position nor its behavior is seeded by this test.
	assert(_equip([5], 0, 180))
	var meadow := Island.Meadows.LOCATION_ID
	var fox := home.entities.get_entity(Island.Meadows.FOX_ID) as Island.EntityBody
	assert(fox != null and fox.motion.grounded and Island.Meadows.M2.has_point(fox.position))
	var east := fox.position
	var west := Vector2(1510, east.y)
	assert(Island.Meadows.M1_BANK.has_point(west) and east.distance_to(west) <= 180.0)
	home._move_home_travelers(west, meadow)
	var count := home.entities.count_live()
	var fox_health: int = fox.get_parameter("health")
	var fox_size: float = fox.get_parameter("size")
	var social_before: Dictionary = home.social.snapshot()
	assert(home.ice_remaining == 0.0 and home._plank_surface.is_empty())
	assert(home.select_wand_spell(0) and home.cast_wand_spell(east), "M1: physical exchange across the original creek failed")
	assert(home.actor.position == east and fox.position == west)
	assert(home.actor.motion.grounded and fox.motion.grounded)
	assert(home.actor._current_water() == null and fox._current_water() == null)
	assert(home.actor.location_id == meadow and fox.location_id == meadow)
	assert(home.ice_remaining == 0.0 and home._plank_surface.is_empty())
	assert(home.entities.count_live() == count and home.social.snapshot() == social_before)
	assert(fox.get_parameter("health") == fox_health and fox.get_parameter("size") == fox_size)
	assert(game.save_game() and game.load_game())
	fox = home.entities.get_entity(Island.Meadows.FOX_ID) as Island.EntityBody
	assert(home.actor.position == east and fox.position == west and home.wand_magic.cooldowns[5] > 0.0)
	assert(home.entities.count_live() == count and fox.get_parameter("health") == fox_health)
	# Dry return around M3, without another exchange or a temporary bridge.
	for point in [Vector2(1900, east.y), Vector2(1900, 597), Vector2(1377, 597), Vector2(1377, 346), Vector2(1460, 346)]:
		assert(await _walk_dry_to(point), "M1 SWAP dry return failed at %s" % point)
	assert(home.actor.recoveries == 0 and home.actor.location_id == meadow)
	assert(home.ice_remaining == 0.0 and home._plank_surface.is_empty())
	return home.social.snapshot() == social_before

func _echo_and_stasis_mia() -> bool:
	# Use the existing evening walk in W2, without borrowing the flask,
	# moving Mia by a fixture, or inserting samples into position history.
	assert(_equip([6, 7], 1))
	var origin := Vector2(2020, 825)
	home._move_home_travelers(origin, home._entity_location(origin))
	assert(home.world_clock.set_time_of_day(18 * 60))
	var mia := home.entities.get_entity(Island.Life.MIA_ID) as Island.EntityBody
	assert(mia != null and mia.motion.grounded and home.flask_state == 0)
	var social_before: Dictionary = home.social.snapshot()
	var access_before: Dictionary = home.access.snapshot()
	var count := home.entities.count_live()
	var health: int = mia.get_parameter("health")
	var past := Vector3.INF
	for frame in 150:
		await physics_frame
		past = home._phase_history.past_position(mia.entity_id, mia.get_instance_id(), home._phase_scene(mia.position), 1)
		if past.is_finite() and mia.motion.grounded and mia.position.y > past.y + 12.0:
			break
	assert(past.is_finite() and mia.position.y > past.y + 12.0, "W2: evening walk did not produce a usable history")
	assert(home._entity_location(mia.position) == home._entity_location(origin))
	var moved := mia.position
	assert(game.save_game() and game.load_game())
	mia = home.entities.get_entity(Island.Life.MIA_ID) as Island.EntityBody
	assert(mia.position.is_equal_approx(moved))
	assert(home._phase_history.past_position(mia.entity_id, mia.get_instance_id(), home._phase_scene(mia.position), 1) == past)
	assert(home.select_wand_spell(0) and home.cast_wand_spell(mia.position), "W2: saved history could not be used by TIME_ECHO")
	var restored := Vector2(past.x, past.y)
	assert(mia.position.is_equal_approx(restored) and home.actor.position == origin)
	assert(mia.get_parameter("health") == health and mia.motion.grounded)
	# The real schedule remains in force, but Stasis briefly holds its body.
	assert(home.select_wand_spell(1) and home.cast_wand_spell(mia.position))
	assert(mia.magic_stasis_remaining > 0.0 and home.wand_spatial._stasis_target == mia)
	assert(game.save_game() and game.load_game())
	mia = home.entities.get_entity(Island.Life.MIA_ID) as Island.EntityBody
	assert(home.wand_spatial._stasis_target == mia and mia.magic_stasis_remaining > 0.0)
	for frame in 12:
		await physics_frame
		assert(mia.position.is_equal_approx(restored) and mia.magic_stasis_remaining > 0.0)
	for frame in 150:
		await physics_frame
		if mia.magic_stasis_remaining <= 0.0:
			break
	assert(mia.magic_stasis_remaining <= 0.0)
	for frame in 90:
		await physics_frame
		if mia.position.y > restored.y + 8.0:
			break
	assert(mia.position.y > restored.y + 8.0, "W2: Mia did not resume her evening walk")
	assert(mia.get_parameter("health") == health and home.actor.position == origin)
	assert(home.entities.count_live() == count and home.flask_state == 0)
	assert(home.social.snapshot() == social_before and home.access.snapshot() == access_before)
	return true
