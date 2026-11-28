extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Access = preload("res://scripts/runtime2d/access_state_2d.gd")
const Consumable = preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Branch = preload("res://scripts/skeleton/fairy_branch_layout.gd")
const Realm = preload("res://scripts/skeleton/fairy_realm_layout.gd")
const FOX := "M_QUIET_FOX_N"

var path := "user://luna_size_potions_test_%d.json" % OS.get_process_id()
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
	home.mia_experienced = true
	home.flask_state = 1
	assert(_random_choice())
	assert(await _grow_others())
	assert(await _visit_fairy_house())
	assert(await _shrink_and_return_from_gap())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Size alchemy: both Cosmo rolls, actual thrown growth, F2 door, pending shrink after load and physical exit passed")
	quit()


func _mix(recipe: String, elements: Array[String]) -> bool:
	var panel := home._alchemy_panel
	for previous in panel.selected.duplicate():
		panel._select(false, previous)
	for element in elements:
		panel._select(true, element)
	panel._mix()
	if panel._effect != recipe or panel._fill.disabled:
		return false
	panel.fill_effect.emit(recipe)
	return home.flask_effect == recipe


func _random_choice() -> bool:
	var place := Vector2(370, 470)
	home._move_home_travelers(place, home._entity_location(place))
	assert(_mix("ALC-R11", ["Cosmo"]))
	var tested := {}
	for roll_seed in range(1, 40):
		seed(roll_seed)
		var expected := "SHRINK" if randf() < 0.5 else "GROW"
		if tested.has(expected):
			continue
		seed(roll_seed)
		assert(home.drink_flask())
		assert(home.actor.potion_size_mode == expected)
		assert(is_equal_approx(home.actor.body_size, 0.5 if expected == "SHRINK" else 1.6))
		var before: float = home.actor.potion_size_remaining
		assert(game.save_game() and game.load_game())
		assert(home.actor.potion_size_mode == expected and home.actor.potion_size_remaining == before)
		assert(home._apply_alchemy("ALC-R09") and home.actor.body_size == 1.0)
		tested[expected] = true
		if tested.size() == 2:
			break
	assert(tested.size() == 2)
	assert(not Consumable.parse("SHRINK 5\nGROW 5", false).has("profile"))
	return true


func _grow_others() -> bool:
	var place := Vector2(370, 470)
	home._move_home_travelers(place, home._entity_location(place))
	var fox := home.get_natural_fauna(FOX)
	home._place_friend(fox, Vector2(463, 470), 0.0)
	fox.set_parameter("ai_enabled", false)
	var baseline := fox.body_size
	var mass := fox._total_mass()
	var speed := fox.movement_multiplier()
	assert(_mix("ALC-R44", ["Cosmo", "Eterna"]) and home._throw_flask(fox.position))
	for frame in 125:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(is_equal_approx(fox.body_size, baseline * 1.6))
	assert(fox._total_mass() == mass and fox.movement_multiplier() == speed)
	assert(fox.get_parameter("size") == baseline)
	var narrow := Vector2(708, 388)
	home._move_home_travelers(narrow, home._entity_location(narrow))
	assert(not home.drink_flask() and home.actor.potion_size_mode.is_empty())
	return true


func _visit_fairy_house() -> bool:
	home._move_home_travelers(Branch.ENTRY, home._entity_location(Branch.ENTRY))
	assert(_mix("ALC-R43", ["Cosmo", "Limbo"]) and home.drink_flask())
	assert(home.actor.body_size == 0.5 and home._fairy_door_action().is_empty())
	assert(await _walk_to(Branch.DOOR) and home.actor.motion.elevation == Branch.HEIGHT)
	assert(home._use_fairy_door() and home.actor.location_id == Branch.ID)
	assert(home._apply_alchemy("ALC-R09") and home.actor.body_size == 1.0)
	assert(home._use_fairy_door() and await _walk_to(Branch.ENTRY))

	# M03/M04 store the base size even when a timed potion is active.
	for frame in 30:
		if home.actor.motion.grounded:
			break
		await physics_frame
	home.flute_owned = true
	assert(home.drink_flask())
	assert(home.perform_music(Island.Music.PHRASES["M03"]))
	assert(home.actor.body_size == 0.25 and home._music_original_scale == 1.0)
	assert(home.perform_music(Island.Music.PHRASES["M04"]))
	assert(home.actor.body_size == 0.5 and home.actor.get_parameter("size") == 1.0)
	assert(home._apply_alchemy("ALC-R09") and home.actor.body_size == 1.0)
	return true


func _shrink_and_return_from_gap() -> bool:
	var approach := Vector2(7238, 318)
	var gap := Vector2(7371, 318)
	home._move_home_travelers(approach, Realm.ID)
	home.apply_player_input(Vector2.RIGHT)
	for frame in 20:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(home.actor.position.x < Realm.ROOT_WALLS[0]["bounds"].position.x)
	assert(home.access.set_wand_mode(Access.DEVELOPER))
	assert(home._commit_flask_program(Consumable.parse("SHRINK 2", false)["profile"]))
	assert(home.drink_flask() and home.actor.body_size == 0.5 and await _walk_to(gap))
	assert(home.actor.potion_size_remaining > 0.0)
	for frame in 90:
		await physics_frame
		if home.actor.potion_size_remaining == 0.0:
			break
	assert(home.actor.body_size == 0.5 and home.actor.potion_size_mode == "SHRINK")
	assert(home.actor.potion_size_remaining == 0.0)
	assert(home._apply_alchemy("ALC-R09") and home.actor.body_size == 0.5)
	var saved_position: Vector2 = home.actor.position
	assert(game.save_game() and game.load_game())
	assert(home.actor.body_size == 0.5 and home.actor.potion_size_remaining == 0.0)
	assert(home.actor.position.is_equal_approx(saved_position))
	assert(await _walk_to(Vector2(7510, 318)))
	assert(home.actor.body_size == 1.0 and home.actor.potion_size_mode.is_empty() and home.actor.recoveries == 0)
	return true


func _walk_to(target: Vector2) -> bool:
	for frame in 240:
		var gap: Vector2 = target - home.actor.position
		if gap.length() <= 3.0:
			home.apply_player_input(Vector2.ZERO)
			return true
		home.apply_player_input(gap.limit_length(5.8) / 5.8)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return false
