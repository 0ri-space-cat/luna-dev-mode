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
	assert(home.leia_free and home._interact_leia() and not home.tamagotchi_owned)
	assert(home.leia_free and home._interact_leia() and home.tamagotchi_owned)
	_place(home.actor, Island.SPAWN)
	assert(home.tamagotchi_configure("cat", pink, 0.8))
	var pet = home.entities.get_entity(Island.TAMAGOTCHI_PET)
	assert(pet != null and pet.get_parameter("luna_relation") == "FRIEND" and pet.get_parameter("behavior_mode") == "FOLLOW")
	assert(home.ability_bank.move_instance(home.ENTITY_ID, Island.ORI_GLOW_DONOR, Island.ORI_GLOW_INSTANCE, true))
	assert(home.tamagotchi_install("GLOW"))
	assert(pet.has_active_ability("GLOW") and home.ability_bank.amount(home.ENTITY_ID, "GLOW") == 0)
	assert(home.tamagotchi_configure("fox", pink, 0.7))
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
	assert(home._tamagotchi_panel._feed_button.disabled and home._tamagotchi_panel._install_button.disabled)
	home._tamagotchi_panel.hide()
	assert(home._wand_target(pet.entity_id) == null)
	assert(not home.entities.query_ids({"category": "fox"}, 24).has(pet.entity_id))
	assert(not home._apply_consumable([{"id": "RAGE", "value": 20}], pet))
	home.yuki.ownership = 1
	assert(not home.install_yuki_rule(pet.entity_id, "EVERY 1 SET SELF SPEED 2"))
	assert(not home._execute_yuki_rule({"host": pet.entity_id, "action": "SET_SPEED", "value": 2.0}))
	home.yuki.ownership = 0
	assert(home.tamagotchi_configure("fox", pink, 1.1))
	assert(home._created_pet() == pet and pet.stowed and is_equal_approx(float(pet.get_parameter("size")), 1.1))
	assert(home.tamagotchi_configure("fox", pink, 0.7))
	var dormant: Dictionary = home.make_snapshot()
	assert(dormant["tamagotchi_recalled"])
	assert(dormant["entities"].filter(func(entry): return entry["id"] == Island.TAMAGOTCHI_PET).size() == 1)
	dormant.erase("tamagotchi_created")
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
	assert(pet.get_parameter("color") == pink and is_equal_approx(float(pet.get_parameter("size")), 0.7))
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

	# Real food portions: the fixture places the existing cafe plate near
	# Luna. Hidden food is unavailable, and recall cannot consume portions.
	var snack = home.entities.get_entity(Island.CAFE_SNACK)
	home._place_friend(snack, home.actor.position + Vector2(0, -22), 0.0)
	var portions: int = snack.get_parameter("portions")
	assert(portions == 2 and home._open_tamagotchi() and home._tamagotchi_panel._feed_button.visible)
	var panel = home._tamagotchi_panel
	assert(not panel._feed_button.disabled and "Тарелка с пончиками (2)" in panel._feed_button.text)
	var pollen = home.entities.get_entity(Island.FAIRY_POLLEN)
	var pollen_origin: Vector2 = pollen.position
	home._place_friend(pollen, home.actor.position + Vector2(0, 29), 0.0)
	snack.set_stowed(true)
	# If the displayed portion vanishes, the click must not use another food.
	panel._feed_button.pressed.emit()
	assert(snack.get_parameter("portions") == portions and pollen.get_parameter("portions") == 2)
	home._place_friend(pollen, pollen_origin, 0.0)
	panel._refresh()
	assert(panel._feed_button.disabled and not home.tamagotchi_feed() and snack.get_parameter("portions") == portions)
	snack.set_stowed(false)
	var barrier := {"bounds": Rect2(home.actor.position + Vector2(-8, -15), Vector2(16, 5)), "height": 36.0, "layer": 2}
	home._walls.append(barrier)
	panel._refresh()
	assert(panel._feed_button.disabled and not home.tamagotchi_feed() and snack.get_parameter("portions") == portions)
	home._walls.erase(barrier)
	panel._refresh()
	panel._feed_button.pressed.emit()
	assert(snack.get_parameter("portions") == portions - 1 and "(1)" in panel._feed_button.text)
	assert(home.toggle_tamagotchi())
	assert(not home.tamagotchi_feed() and snack.get_parameter("portions") == portions - 1)
	assert(home.toggle_tamagotchi() and home.tamagotchi_feed() and snack.get_parameter("portions") == 0)
	assert(not home.tamagotchi_feed() and snack.get_parameter("portions") == 0)
	panel._refresh()
	assert(panel._feed_button.disabled)
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(home.make_snapshot()))))
	assert(home.entities.get_entity(Island.CAFE_SNACK).get_parameter("portions") == 0)
	var path: String = game.profile_path
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Tamagotchi: same live body, stowed editing, legacy save, public ride, city interior and finite modules")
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
