extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = Adventure.Island
const Guard = Island.WaterfallGuardian

var game: Adventure
var home: Island
var path := "user://luna_tamagotchi_world_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _open() -> void:
	game = Scene.instantiate()
	game.profile_path = path
	root.add_child(game)
	home = game.home


func _run() -> void:
	_open()
	await physics_frame
	_place(Island.RIFT_SPOT - Vector2(0, 44))
	assert(home.interact() and home.access.wand_mode == "PLAYFUL")
	var leia := _body(Island.LEIA_ID)
	home._place_friend(leia, Island.LEIA_EXIT, 0.0)
	_place(Island.LEIA_EXIT + Vector2(0, 30))
	home._tick_leia()
	assert(home._interact_leia() and home._interact_leia() and home.tamagotchi_owned)
	assert(home._open_tamagotchi() and home._tamagotchi_panel._pick_button.visible)
	home._tamagotchi_panel._pick_button.pressed.emit()
	assert(home._selecting_world_pet and not home._tamagotchi_panel.visible)
	_key(KEY_ESCAPE)
	assert(not home._selecting_world_pet and home._tamagotchi_panel.visible and not home.has_tamagotchi_pet())
	home._tamagotchi_panel.hide()
	assert(not home.tamagotchi_bind(Island.BRIDGE_YETI_ID) and not home.tamagotchi_bind(Island.LEIA_ID))

	var turtle := _body(Island.QuietRegions.SONGBIRD_NEIGHBOR)
	var identity := turtle.entity_id
	_place(turtle.position - Vector2(24, 0))
	assert(home._open_tamagotchi())
	home._tamagotchi_panel._pick_button.pressed.emit()
	_click(turtle)
	assert(home._world_pet() == turtle and home._tamagotchi_panel.visible)
	assert(not home.tamagotchi_bind(Guard.ID) and not home.tamagotchi_configure("cat", Color.PINK, 0.8))
	assert(home.ability_bank.move_instance(Island.ENTITY_ID, Island.ORI_GLOW_DONOR, Island.ORI_GLOW_INSTANCE, true))
	assert(home.tamagotchi_install("GLOW"))
	assert(home._apply_consumable([{"id": "RAGE", "value": 20}], turtle))
	assert(turtle.get_parameter("luna_relation") == "FRIEND" and turtle.alchemy_disposition["mode"] == "RAGE")
	assert(not turtle.can_directly_harm(Island.ENTITY_ID))
	assert(not turtle.set_parameter("luna_relation", "HOSTILE"))
	assert(home.toggle_tamagotchi() and turtle.stowed and not turtle.visible)
	assert(home._wand_target(identity) == null)
	assert(identity not in home.entities.query_ids({"category": turtle.record.category}))
	assert(not home._apply_consumable([{"id": "RAGE", "value": 20}], turtle))
	assert(not home._spawn_is_occupied(turtle.position, turtle.motion.elevation))
	assert(game.save_game())
	var malformed := home.make_snapshot()
	malformed["backpack"]["items"][0] = identity
	assert(not home.apply_snapshot(malformed) and home._world_pet() == turtle)

	game.queue_free()
	await process_frame
	_open()
	turtle = _body(identity)
	assert(game._profile_valid and home._world_pet() == turtle and turtle.stowed)
	assert(home.toggle_tamagotchi() and not turtle.stowed and turtle.has_active_ability("GLOW"))
	assert(home.ability_bank.amount(Island.ENTITY_ID, "GLOW") == 0)
	turtle = _check_natural_revival(identity)
	assert(home.tamagotchi_release() and not home.has_tamagotchi_pet())
	assert(turtle.get_parameter("luna_relation") == "NEUTRAL" and _body(identity) == turtle)
	assert(turtle.can_directly_harm(Island.ENTITY_ID))

	var giant := _body(Guard.ID)
	_place(Guard.DEN - Vector2(30, 0))
	assert(not home.tamagotchi_bind(Guard.ID))
	assert(giant.try_fall_asleep(12.0) and home.tamagotchi_bind(Guard.ID))
	giant.take_nonlethal_damage(1)
	var health: int = giant.get_parameter("health")
	var hero_health: int = home.actor.get_parameter("health")
	home.waterfall_guardian._check_attack(home.actor, giant)
	assert(not home.waterfall_guardian._is_hostile(giant) and home.actor.get_parameter("health") == hero_health)
	assert(home.toggle_tamagotchi() and giant.stowed)
	_place(Island.SPAWN)
	var original_walls := giant.walls
	giant.walls = [
		{"bounds": Rect2(Island.SPAWN - Vector2(120, 120), Vector2(240, 106)), "height": 42.0, "layer": 2},
		{"bounds": Rect2(Island.SPAWN + Vector2(-120, 14), Vector2(240, 106)), "height": 42.0, "layer": 2},
	]
	assert(not home.toggle_tamagotchi() and giant.stowed)
	assert(is_equal_approx(float(giant.get_parameter("size")), 2.0))
	assert(home.tamagotchi_resize(1.0) and home.toggle_tamagotchi())
	giant.walls = original_walls
	assert(_body(Guard.ID) == giant and giant.get_parameter("health") == health and not giant.stowed)
	assert(giant.location_id == Island.ISLAND_ID and giant.get_parameter("size") == 1.0)
	assert(home.tamagotchi_release() and giant.get_parameter("luna_relation") == "HOSTILE")
	assert(game.save_game() and game.load_game() and not home.has_tamagotchi_pet())
	assert(_body(Guard.ID).location_id == Island.ISLAND_ID and _body(identity).has_active_ability("GLOW"))

	# An older profile can contain retired Adventure fixtures and an occupied slot.
	# Loading it preserves real progress and removes only those old fixtures.
	_place(Island.Lake.SHORE)
	var legacy := home.make_snapshot()
	var retired_pet := {"id": "DEV_POOL_FISH_A", "components": {}}
	for entry: Dictionary in legacy["entities"]:
		var point := Vector2(float(entry["position"][0]), float(entry["position"][1]))
		if Island.Lake.POOL.has_point(point):
			assert(not entry["life"]["alive"])
		if entry["id"] == Island.ORI_FLY_DONOR:
			retired_pet["components"]["ABILITY_SET"] = entry["components"]["ABILITY_SET"]
			entry["components"].erase("ABILITY_SET")
		if entry["id"] == Island.ENTITY_ID:
			entry["components"]["ABILITY_BANK"] = {"instances": {
				"SWIM_DEV_POOL_FISH_B": {"ability_id": "SWIM", "enabled": true, "protected": false},
			}}
	for retired in Island.RETIRED_ADVENTURE_IDS:
		assert(_body(retired) == null and not home.tamagotchi_bind(retired))
		legacy["entities"].append(retired_pet if retired == retired_pet["id"] else {"id": retired})
	legacy["ecology_layout"] = 1
	legacy["observation_layout"] = 1
	legacy["city_tools"]["seen"].append("fish")
	legacy["backpack"]["items"][0] = "DEV_POOL_FISH_C"
	legacy["yuki"]["next_id"] = 2
	legacy["yuki"]["rules"].append({
		"id": 1, "host": "DEV_FRIDGE_A", "action": "SET_ALIVE",
		"value": true, "period": 1, "elapsed": 0.0, "enabled": true,
	})
	legacy["tamagotchi_world_pet"] = {"id": "DEV_POOL_FISH_A", "stowed": true}
	assert(home.apply_snapshot(legacy) and not home.has_tamagotchi_pet())
	assert(legacy.has("tamagotchi_world_pet"))
	assert(home.tamagotchi_owned and _body(identity).has_active_ability("GLOW"))
	assert(home.ability_bank.amount(Island.ENTITY_ID, "SWIM") == 0)
	assert(home.ability_bank.amount(Island.ENTITY_ID, "FLY") == 1)
	assert(not _body(Island.ORI_FLY_DONOR).has_active_ability("FLY"))
	assert(home.backpack.items[0].is_empty() and home.yuki.rules.is_empty())
	assert(not home.city_tools.seen.has("fish"))
	assert(_body(Island.FRIDGE_ID) != null and _body(Island.YUKI_FRIDGE) != null)
	assert(game.save_game() and game.load_game() and not home.has_tamagotchi_pet())
	for retired in Island.RETIRED_ADVENTURE_IDS:
		assert(_body(retired) == null)

	# A real city resident can be chosen from its own ordinary screen.
	var cat := _body(Island.City.CAT)
	_place(cat.position - Vector2(29, 0))
	await physics_frame
	assert(home._open_tamagotchi() and home.begin_world_pet_selection())
	_click(cat)
	assert(home._world_pet() == cat and home._tamagotchi_panel.visible)
	assert(home.toggle_tamagotchi() and cat.stowed)
	_place(Island.SPAWN)
	assert(home.toggle_tamagotchi() and home._world_pet() == cat and cat.location_id == Island.ISLAND_ID)
	assert(home.tamagotchi_release() and _body(Island.City.CAT) == cat)
	assert(game.save_game() and game.load_game() and not home.has_tamagotchi_pet())
	assert(_body(Island.City.CAT).location_id == Island.ISLAND_ID)
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("World Tamagotchi: cursor, unique slot, wildlife and giant, ownership, safe recall and release")
	quit()


func _check_natural_revival(identity: String) -> Island.Fauna:
	var companion := _body(identity) as Island.Fauna
	assert(companion != null)
	assert(home._apply_consumable([{"id": "MORI"}], companion))
	assert(companion.is_in_early_revival_window() and home.has_tamagotchi_pet())
	assert(not home.toggle_tamagotchi() and not home.tamagotchi_release() and home.tamagotchi_food() == null)
	assert(game.save_game() and game.load_game())
	companion = _body(identity) as Island.Fauna
	assert(home._world_pet() == companion and companion.is_in_early_revival_window())
	assert(home.request_wand_parameter_edit(identity, "IS_ALIVE", true) and companion.has_active_ability("GLOW"))
	assert(home._world_pet() == companion and not companion.can_directly_harm(Island.ENTITY_ID))
	assert(home._apply_consumable([{"id": "MORI"}], companion))
	companion.death_remaining = Island.Fauna.RESPAWN_SECONDS - Island.Fauna.BLINK_SECONDS
	assert(not home.request_wand_parameter_edit(identity, "IS_ALIVE", true))
	_place(companion.birth_point)
	var occupied: Vector2 = home.actor.position
	companion.death_remaining = 0.0
	var walls := companion.walls
	companion.walls = [{"bounds": Rect2(occupied - Vector2(90, 90), Vector2(180, 180)), "height": 80.0}]
	companion._physics_process(0.0)
	assert(home._world_pet() == companion and not companion.get_parameter("alive"))
	companion.walls = walls
	companion._physics_process(0.0)
	assert(home._world_pet() == companion and companion.get_parameter("alive") and companion.has_active_ability("GLOW"))
	assert(companion.position.distance_to(occupied) >= companion.foot_radius() + home.actor.foot_radius())
	assert(companion.motion.grounded and home.actor.position == occupied)
	return companion


func _place(point: Vector2) -> void:
	home._move_home_travelers(point, home._entity_location(point))
	home._camera.force_update_scroll()


func _body(identity: String) -> Island.EntityBody:
	return home.entities.get_entity(identity) as Island.EntityBody


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _click(body: Island.EntityBody) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	var center := body.position - Vector2(0, body.motion.elevation + body.body_height() * 0.35)
	event.position = home.get_global_transform_with_canvas() * center
	root.push_input(event, true)
