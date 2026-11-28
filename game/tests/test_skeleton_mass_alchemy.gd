extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Access = preload("res://scripts/runtime2d/access_state_2d.gd")
const Consumable = preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Map = preload("res://scripts/skeleton/waterfall_guardian_2d.gd")

var path := "user://luna_mass_test_%d.json" % OS.get_process_id()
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
	assert(_stone())
	assert(await _titan())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Mass alchemy: reduced actual knockback and guardian damage, saved form, constrained growth and physical shrink passed")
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


func _stone() -> bool:
	var luna := home.actor as Island.EntityBody
	var place := Map.ARRIVAL + Vector2(70, 0)
	home._move_home_travelers(place, Map.PLACE)
	var guard := home.entities.get_entity(Map.ID) as Island.EntityBody
	home._place_friend(guard, place + Vector2(19, 0), 0.0)
	home.waterfall_guardian._begin("charge")
	home.waterfall_guardian._check_attack(luna, guard)
	assert(luna.get_parameter("health") == 75)
	assert(is_equal_approx(luna._impulse_velocity.length(), 92.0))

	home._move_home_travelers(place, Map.PLACE)
	assert(_mix("ALC-R01", ["Geo"]) and home.drink_flask())
	assert(luna.stone_remaining == 18.0 and luna.get_parameter("mass") == 1.0 and luna._total_mass() == 4.0)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	guard = home.entities.get_entity(Map.ID) as Island.EntityBody
	assert(luna.stone_remaining == 18.0 and luna._total_mass() == 4.0)
	home.waterfall_guardian._begin("charge")
	home.waterfall_guardian._check_attack(luna, guard)
	assert(luna.get_parameter("health") == 64)
	assert(is_equal_approx(luna._impulse_velocity.length(), 23.0))
	assert(home._apply_alchemy("ALC-R09"))
	assert(luna.stone_remaining == 0.0 and luna._total_mass() == 1.0)
	return true


func _titan() -> bool:
	var luna := home.actor as Island.EntityBody
	var narrow := Vector2(708, 388)
	home._move_home_travelers(narrow, home._entity_location(narrow))
	assert(_mix("ALC-R26", ["Geo", "Cosmo"]) and not home.drink_flask())
	assert(luna.body_size == 1.0 and luna.titan_remaining == 0.0)
	var clearing := Vector2(365, 475)
	home._move_home_travelers(clearing, home._entity_location(clearing))
	assert(home.drink_flask())
	assert(luna.body_size == 1.8 and luna._total_mass() == 5.0)
	assert(luna.get_parameter("size") == 1.0 and luna.get_parameter("speed") == 2.0)
	assert(luna.set_parameter("size", 1.2) and is_equal_approx(luna.body_size, 2.16))
	home.apply_player_input(Vector2.RIGHT)
	for frame in 14:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(luna.position.x > clearing.x + 30.0 and luna.position.x < clearing.x + 52.0)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(is_equal_approx(luna.body_size, 2.16) and luna._total_mass() == 5.0 and luna.titan_remaining > 14.0)
	assert(home._apply_alchemy("ALC-R09"))
	assert(is_equal_approx(luna.body_size, 1.2) and luna._total_mass() == 1.0)

	assert(home.access.set_wand_mode(Access.DEVELOPER))
	var tuned := Consumable.parse("TITAN 1", false)
	assert(home._commit_flask_program(tuned["profile"]) and home.drink_flask())
	for frame in 70:
		await physics_frame
		if luna.titan_remaining == 0.0:
			break
	assert(luna.titan_remaining == 0.0 and is_equal_approx(luna.body_size, 1.2))
	assert(luna.motion.grounded and luna.recoveries == 0)
	return true
