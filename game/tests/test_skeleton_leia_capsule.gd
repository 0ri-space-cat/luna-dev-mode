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
	assert(not home._pet_tool_available())
	home._place_friend(home.entities.get_entity(Island.LEIA_ID),Island.LEIA_EXIT,0.0)
	_place(Island.LEIA_EXIT+Vector2(0,30))
	home._tick_leia()
	assert(home._interact_leia() and home.tamagotchi_owned)
	assert(not home._interact_leia())
	await _key(KEY_ENTER)
	assert(not home._cursor_modal_open() and not home._capsule_is_full())
	var pet := home.entities.get_entity(Island.QuietRegions.SONGBIRD_NEIGHBOR) as Island.EntityBody
	var id := pet.entity_id
	var original_size: float = pet.get_parameter("size")
	var speed: float = pet.get_parameter("speed")
	var coat: Variant = pet.get_parameter("color")
	assert(pet.record.set_parameter("health",35))
	_place(pet.position-Vector2(30,0))
	var pointer := pet.position-Vector2(0,pet.motion.elevation+pet.body_height()*.43)
	assert(home.apply_leia_capsule(pointer))
	await create_timer(.42).timeout
	assert(home._capsule_is_full() and home._world_pet() == pet)
	await _key(KEY_ENTER)
	assert(not home._cursor_modal_open())
	assert(pet.companion_owner.is_empty() and pet.companion_mood == 1.0)
	var legacy := home.make_snapshot()
	legacy["leia_capsule_care"] = {"id":id,"energy":.02,"mood":.02}
	legacy["tamagotchi_care"] = home._tamagotchi_care.snapshot(id)
	assert(home.apply_snapshot(legacy))
	assert(home._capsule_is_full() and home._world_pet().entity_id == id)
	assert(home._world_pet().companion_owner.is_empty() and home._world_pet().companion_mood == 1.0)
	assert(not home.make_snapshot().has("leia_capsule_care"))
	assert(game.save_game())
	game.queue_free()
	await process_frame
	_open()
	await process_frame
	assert(game._profile_valid and home._capsule_is_full())
	pet = home.entities.get_entity(id) as Island.EntityBody
	assert(pet == home._world_pet() and pet.stowed and pet.companion_owner.is_empty())
	assert(is_equal_approx(pet.get_parameter("size"),original_size) and is_equal_approx(pet.get_parameter("speed"),speed))
	assert(pet.get_parameter("health") == 35 and pet.get_parameter("color") == coat)
	await _key(KEY_Z)
	await _key(KEY_ENTER)
	assert(home._active_city_tool == "tamagotchi" and not home._cursor_modal_open())
	var target := home._pet_spawn_point(pet)
	assert(target.is_finite() and home.apply_leia_capsule(target-Vector2(0,home.actor.motion.elevation)))
	await create_timer(.42).timeout
	assert(not home._capsule_is_full() and not home.has_tamagotchi_pet() and not pet.stowed)
	assert(home.entities.get_entity(id) == pet and pet.companion_owner.is_empty())
	assert(pet.companion_mood == 1.0)
	print("LEIA CAPSULE STORY OK: one-time Leia gift, capture, old and new saves, no upkeep, same creature released, empty slot")
	quit()


func _place(point: Vector2) -> void:
	home._place_friend(home.actor,point,0.0)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	await process_frame
