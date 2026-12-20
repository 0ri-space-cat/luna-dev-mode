extends SceneTree
const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = Adventure.Island
var game: Adventure
var home: Island
var path := "user://luna_leia_capsule_check_%d.json" % OS.get_process_id()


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
	_place(Island.RIFT_SPOT-Vector2(0,44))
	assert(home.interact())
	assert(not home._open_leia_capsule())
	home._place_friend(home.entities.get_entity(Island.LEIA_ID),Island.LEIA_EXIT,0.0)
	_place(Island.LEIA_EXIT+Vector2(0,30))
	home._tick_leia()
	assert(home._interact_leia() and home.tamagotchi_owned)
	assert(not home._interact_leia())
	assert(home._open_leia_capsule() and not home._leia_capsule_panel._occupied)
	assert(not home._tamagotchi_panel.visible)
	home._leia_capsule_panel.hide()
	var pet := home.entities.get_entity(Island.QuietRegions.SONGBIRD_NEIGHBOR) as Island.EntityBody
	var id := pet.entity_id
	_place(pet.position-Vector2(30,0))
	var pointer := pet.position-Vector2(0,pet.motion.elevation+pet.body_height()*.43)
	assert(home.apply_leia_capsule(pointer))
	await create_timer(.42).timeout
	assert(home._capsule_is_full() and home._world_pet() == pet)
	assert(home._open_leia_capsule() and home._leia_capsule_panel._occupied)
	assert(home._leia_capsule_panel._middle_meter_title.text == "Энергия")
	home._leia_capsule_panel.care_requested.emit("wash")
	home._leia_capsule_panel.care_requested.emit("play")
	assert(pet.capsule_personal and is_equal_approx(home._leia_care.energy,.70) and home._leia_care.mood > .95)
	home._leia_capsule_panel.hide()
	assert(game.save_game())
	game.queue_free()
	await process_frame
	_open()
	await process_frame
	assert(game._profile_valid and home._capsule_is_full())
	pet = home.entities.get_entity(id) as Island.EntityBody
	assert(pet == home._world_pet() and pet.stowed and pet.capsule_personal)
	assert(is_equal_approx(home._leia_care.energy,.70) and home._leia_care.mood > .95)
	assert(home._open_leia_capsule())
	home._leia_capsule_panel.hide()
	var target := home._pet_spawn_point(pet)
	assert(target.is_finite() and home.apply_leia_capsule(target-Vector2(0,home.actor.motion.elevation)))
	await create_timer(.42).timeout
	assert(not home._capsule_is_full() and not home.has_tamagotchi_pet() and not pet.stowed)
	assert(home.entities.get_entity(id) == pet and pet.capsule_personal)
	assert(is_equal_approx(pet.capsule_max_stamina(),80.5))
	print("LEIA CAPSULE STORY OK: one-time Leia gift, capture, save/load, same creature released, empty slot")
	quit()


func _place(point: Vector2) -> void:
	home._place_friend(home.actor,point,0.0)
