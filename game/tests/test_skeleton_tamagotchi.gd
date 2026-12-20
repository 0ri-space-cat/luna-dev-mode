extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")


func _initialize() -> void:
	call_deferred("_run")


func _place(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)


func _run() -> void:
	var game = Scene.instantiate()
	game.profile_path = "user://luna_tamagotchi_regression_%d.json" % OS.get_process_id()
	game.get_node("Home").keyboard = false
	root.add_child(game)
	await physics_frame
	var home = game.home
	var pink := Color("f49fc9")
	assert(not home.tamagotchi_configure("cat", pink, 0.8))
	var leia = home.entities.get_entity(Island.LEIA_ID)
	_place(leia, Island.LEIA_EXIT)
	_place(home.actor, Island.LEIA_EXIT + Vector2(0, 30))
	home._tick_leia()
	assert(home.leia_free and home._interact_leia() and home.tamagotchi_owned)
	assert(home.social.meetings.count("LEIA") == 1 and not home._interact_leia())
	_place(home.actor, Island.SPAWN)
	assert(home.tamagotchi_configure("fox", pink, 0.8))
	var pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	assert(pet != null and pet.get_parameter("luna_relation") == "FRIEND" and pet.get_parameter("behavior_mode") == "FOLLOW")
	assert(home.ability_bank.move_instance(home.ENTITY_ID, Island.ORI_GLOW_DONOR, Island.ORI_GLOW_INSTANCE, true))
	assert(home.tamagotchi_install("GLOW"))
	assert(pet.has_active_ability("GLOW") and home.ability_bank.amount(home.ENTITY_ID, "GLOW") == 0)
	assert(not home.tamagotchi_configure("cat", Color.BLUE, 0.7))
	assert(home.entities.get_entity(Island.TAMAGOTCHI_PET) == pet and pet.record.category == "fox" and pet.has_active_ability("GLOW"))
	assert(not home.tamagotchi_install("GLOW"))
	assert(home.apply_snapshot(home.make_snapshot()))
	pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	assert(pet != null and pet.record.category == "fox" and pet.has_active_ability("GLOW"))
	assert(home._apply_consumable([{"id": "RAGE", "value": 20}], pet))
	assert(pet.alchemy_disposition["mode"] == "RAGE" and not pet.can_directly_harm(home.ENTITY_ID))
	assert(pet.get_parameter("luna_relation") == "FRIEND" and not pet.set_parameter("luna_relation", "HOSTILE"))
	assert(home._apply_consumable([{"id": "DORMANT", "value": 10}], pet))
	assert(not pet.get_parameter("alive") and not pet.can_edit_parameter("alive"))
	assert(not home.toggle_tamagotchi())
	assert(home.apply_snapshot(home.make_snapshot()))
	pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	assert(not pet.get_parameter("alive") and pet.life_suspended_remaining > 0.0)
	assert(home._apply_consumable([{"id": "CLEAR"}], pet))
	assert(pet.get_parameter("alive") and pet.has_active_ability("GLOW"))
	assert(home.toggle_tamagotchi())
	assert(home._created_pet() == pet and pet.stowed and not pet.visible)
	assert(home._open_tamagotchi())
	assert(home._tamagotchi_panel._toggle_button.text == "Позвать")
	assert(not home._tamagotchi_panel._care_buttons["treat"].disabled and home._tamagotchi_panel._install_button.disabled)
	home._tamagotchi_panel.hide()
	assert(home._wand_target(pet.entity_id) == null)
	assert(not home.entities.query_ids({"category": "fox"}, 24).has(pet.entity_id))
	assert(not home._apply_consumable([{"id": "RAGE", "value": 20}], pet))
	home.yuki.ownership = 1
	assert(not home.install_yuki_rule(pet.entity_id, "EVERY 1 SET SELF SPEED 2"))
	assert(not home._execute_yuki_rule({"host": pet.entity_id, "action": "SET_SPEED", "value": 2.0}))
	home.yuki.ownership = 0
	assert(not home.tamagotchi_configure("fox", pink, 1.1))
	assert(home._created_pet() == pet and pet.stowed and is_equal_approx(float(pet.get_parameter("size")), 0.8))
	var maximum: int = pet.get_parameter("max_health")
	pet.take_nonlethal_damage(4)
	assert(pet.get_parameter("health") < maximum)
	assert(home.tamagotchi_care_action("treat") and home.tamagotchi_care_action("play"))
	assert(pet.get_parameter("health") == maximum and is_equal_approx(home.tamagotchi_care_status()["fullness"],1.0))
	var dormant: Dictionary = home.make_snapshot()
	assert(dormant["tamagotchi_recalled"])
	assert(dormant["entities"].filter(func(entry): return entry["id"] == Island.TAMAGOTCHI_PET).size() == 1)
	dormant.erase("tamagotchi_created")
	dormant.erase("tamagotchi_care")
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(dormant))))
	pet = home._created_pet()
	assert(pet != null and pet.stowed and pet.has_active_ability("GLOW"))
	assert(home.ability_bank.amount(home.ENTITY_ID, "GLOW") == 0)
	var bad: Dictionary = dormant.duplicate(true)
	bad["evening"]["tamagotchi"] = false
	assert(not home.apply_snapshot(bad))
	bad = dormant.duplicate(true)
	bad["alchemy_vortex"] = {"captured": [Island.TAMAGOTCHI_PET]}
	assert(not home.apply_snapshot(bad) and home._created_pet() == pet and pet.stowed)
	assert(await _visit_luma(game))
	pet = home._created_pet()
	assert(pet != null and pet.stowed and pet.has_active_ability("GLOW"))
	var workshop: Dictionary = Island.City.DOORS[2]
	home._move_home_travelers(workshop["outside"], Island.City.CITY_ID)
	assert(home.interact() and Island.City.WORKSHOP.has_point(home.actor.position))
	assert(home.toggle_tamagotchi())
	assert(home._created_pet() == pet and not pet.stowed and Island.City.WORKSHOP.has_point(pet.position))
	assert(pet.record.category == "fox" and pet.has_active_ability("GLOW"))
	assert(pet.get_parameter("color") == pink and is_equal_approx(float(pet.get_parameter("size")), 0.8))
	assert(game.save_game() and game.load_game())
	pet = home._created_pet()
	assert(pet != null and Island.City.WORKSHOP.has_point(pet.position) and pet.has_active_ability("GLOW"))
	home._move_home_travelers(Island.SPAWN, Island.ISLAND_ID)
	assert(home.toggle_tamagotchi() and home.toggle_tamagotchi())
	assert(home._created_pet() == pet and not pet.stowed)
	assert(home.apply_snapshot(home.make_snapshot()))
	pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	# Legacy saves infer the first created ID. New saves explicitly separate
	# slot occupancy from the animal's continuing existence in the world.
	var legacy: Dictionary = home.make_snapshot()
	legacy.erase("tamagotchi_created")
	assert(home.apply_snapshot(legacy) and home.has_tamagotchi_pet())
	pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	assert(home._open_tamagotchi() and home._tamagotchi_panel._release_button.visible)
	home._tamagotchi_panel.hide()
	assert(home.toggle_tamagotchi() and home.tamagotchi_release())
	pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	assert(pet != null and not home.has_tamagotchi_pet() and pet.has_active_ability("GLOW"))
	assert(pet.companion_owner.is_empty() and pet.can_directly_harm(home.ENTITY_ID) and pet.set_parameter("luna_relation", "NEUTRAL"))
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	assert(pet != null and not home.has_tamagotchi_pet() and pet.has_active_ability("GLOW"))
	assert(home.tamagotchi_configure("cat", pink, 0.8))
	var second = home._created_pet()
	assert(second != null and second.entity_id != pet.entity_id and not second.has_active_ability("GLOW"))
	var two: Dictionary = home.make_snapshot()
	assert(two["tamagotchi_created"]["serial"] == 2 and two["tamagotchi_created"]["id"] == second.entity_id)
	var malformed: Dictionary = two.duplicate(true)
	malformed["tamagotchi_created"]["serial"] = 1
	assert(not home.apply_snapshot(malformed) and home._created_pet() == second)
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(two))))
	assert(home._created_pet().entity_id == two["tamagotchi_created"]["id"] and home.entities.get_entity(Island.TAMAGOTCHI_PET).has_active_ability("GLOW"))
	assert(home.ability_bank.amount(home.ENTITY_ID, "GLOW") == 0)

	second = home._created_pet()
	assert(home._apply_consumable([{"id": "DORMANT", "value": 10}], second))
	assert(not second.get_parameter("alive") and not home.toggle_tamagotchi())
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	second = home._created_pet()
	assert(second.entity_id == two["tamagotchi_created"]["id"] and not second.get_parameter("alive"))
	assert(home._apply_consumable([{"id": "CLEAR"}], second) and second.get_parameter("alive"))

	# Care belongs to the device and follows the current companion across saves.
	var snack = home.entities.get_entity(Island.CAFE_SNACK)
	var portions: int = snack.get_parameter("portions")
	var normal_drive: float = second.movement_multiplier()
	var before_care: Dictionary = home.tamagotchi_care_status()
	home._tick_tamagotchi_care(Island.TamagotchiCare.FED_SECONDS)
	assert(home.tamagotchi_care_status() == before_care)
	assert(home.toggle_tamagotchi() and second.stowed)
	home._tick_tamagotchi_care(Island.TamagotchiCare.FED_SECONDS + 3600.0)
	var hunger: Dictionary = home.tamagotchi_care_status()
	assert(second.get_parameter("alive") and hunger.hungry and is_zero_approx(hunger.fullness) and is_zero_approx(hunger.mood))
	var hungry: Dictionary = JSON.parse_string(JSON.stringify(home.make_snapshot()))
	var corrupt: Dictionary = hungry.duplicate(true)
	corrupt["tamagotchi_care"]["id"] = Island.TAMAGOTCHI_PET
	assert(not home.apply_snapshot(corrupt) and home._created_pet() == second)
	assert(home.apply_snapshot(hungry))
	second = home._created_pet()
	assert(second.stowed and second.get_parameter("alive") and is_zero_approx(second.companion_mood))
	assert(home._open_tamagotchi())
	var panel = home._tamagotchi_panel
	for action: String in ["treat", "sleep", "wash", "play"]:
		var button: Button = panel._care_buttons[action]
		assert(button.is_visible_in_tree() and not button.disabled and button.text.is_empty())
		assert(button.icon != null and not button.tooltip_text.is_empty())
	assert(panel._fullness_title.text == "Голоден" and panel._fullness.value == 0.0 and panel._mood.value == 0.0)
	assert(home.toggle_tamagotchi() and not second.stowed)
	assert(second.movement_multiplier() < normal_drive and second.get_parameter("speed") == 2.0)
	var follow_start: Vector2 = home.actor.position + Vector2(90, 0)
	home._place_friend(second, follow_start, 0.0)
	for frame in 8:
		await physics_frame
	var slow_distance: float = second.position.distance_to(follow_start)
	assert(slow_distance > 0.0)
	second.heal_body(second.get_parameter("max_health"))
	var snapshot_before: Dictionary = home.make_snapshot()
	for action: String in ["sleep", "wash", "treat", "sleep"]:
		panel._care_buttons[action].pressed.emit()
	assert(panel._message.text == "Питомец вздремнул" and panel._fullness_title.text == "Сытость" and panel._fullness.value == 1.0)
	assert(second.movement_multiplier() == normal_drive and not second.get_parameter("asleep"))
	assert(home.entities.get_entity(Island.CAFE_SNACK).get_parameter("portions") == portions)
	var snapshot_after: Dictionary = home.make_snapshot()
	snapshot_before.erase("tamagotchi_care")
	snapshot_after.erase("tamagotchi_care")
	assert(snapshot_before == snapshot_after)
	home._place_friend(second, follow_start, 0.0)
	for frame in 8:
		await physics_frame
	assert(second.position.distance_to(follow_start) > slow_distance * 1.2)
	var path: String = game.profile_path
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Tamagotchi: same body, public ride, care icons, saved mood and physical movement")
	quit()


func _visit_luma(game: Node) -> bool:
	var home = game.home
	home._move_home_travelers(Island.City.MEADOWS_STATION, Island.Meadows.LOCATION_ID)
	if not home.interact() or not game._away or not game.save_game() or not game.load_game():
		return false
	for frame in 440:
		if not game._away:
			return home.actor.location_id == Island.City.CITY_ID
		await physics_frame
	return false
