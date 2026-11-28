extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")

var path := "user://luna_tempo_test_%d.json" % OS.get_process_id()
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
	var panel := home._alchemy_panel
	panel._select(true, "Tempo")
	panel._mix()
	assert(panel._effect == "ALC-R10" and not panel._fill.disabled)
	panel.fill_effect.emit(panel._effect)
	assert(await _movement_and_clock())
	assert(await _hosted_rules())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Tempo: both rolls, real movement, separate world clock, saved target mode, Limbo and physical device with a local rule passed")
	quit()


func _movement_and_clock() -> bool:
	var start := Vector2(371, 462)
	home._move_home_travelers(start, Island.ISLAND_ID)
	var normal := await _walk()
	assert(normal.x > 40.0 and normal.y > 0.0)

	for fast in [false, true]:
		home._move_home_travelers(start, Island.ISLAND_ID)
		assert(home._apply_alchemy("ALC-R08"))
		assert(_prepare_roll(fast) and home.drink_flask())
		var luna := home.actor as Island.EntityBody
		var factor := luna.LOCAL_FAST if fast else luna.LOCAL_SLOW
		assert(luna.tempo_fast == fast and is_equal_approx(luna.local_time_scale(), factor))
		assert(game.save_game() and game.load_game())
		luna = home.actor
		var original_speed: float = luna.get_parameter("speed")
		assert(luna.tempo_fast == fast and is_equal_approx(luna.local_time_scale(), factor))
		var before := home._alchemy_glow.remaining
		var moved := await _walk()
		assert(absf(moved.x / moved.y - normal.x / normal.y * factor) < 0.45)
		assert(home.world_clock.mode == Island.WorldClock.NORMAL)
		assert(absf(before - home._alchemy_glow.remaining - moved.y * factor) < 0.005)
		assert(luna.get_parameter("speed") == original_speed)
		assert(home._apply_alchemy("ALC-R09") and luna.local_time_scale() == 1.0)
	assert(home._apply_consumable([{"id": "TEMPO", "value": 1}], home.actor))
	for frame in 45:
		await physics_frame
		if home.actor.tempo_remaining == 0.0:
			break
	assert(home.actor.local_time_scale() == 1.0)
	return true


func _hosted_rules() -> bool:
	var fridge := home.entities.get_entity(Island.YUKI_FRIDGE) as Island.EntityBody
	var nearby := fridge.position + Vector2(0, 30)
	home._move_home_travelers(nearby, home._entity_location(nearby))
	home.yuki.ownership = 2
	assert(home.install_yuki_rule(Island.YUKI_FRIDGE, "EVERY 60 SET SELF SPEED 2"))
	assert(home.install_yuki_rule("", "EVERY 60 SPAWN CAT"))
	assert(not fridge.get_parameter("alive"))
	var origin := fridge.position - Vector2(75, 0)
	home._move_home_travelers(origin, home._entity_location(origin))
	assert(_prepare_roll(true) and home._throw_flask(fridge.position))
	for frame in 150:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(fridge.local_time_scale() == fridge.LOCAL_FAST and not fridge.get_parameter("alive"))
	for rule in home.yuki.rules:
		rule["elapsed"] = 0.0
	home._tick_yuki(1.0)
	assert(is_equal_approx(home.yuki.rules[0]["elapsed"], fridge.LOCAL_FAST))
	assert(is_equal_approx(home.yuki.rules[1]["elapsed"], 1.0))
	assert(home.actor.local_time_scale() == 1.0)
	return true


func _prepare_roll(fast: bool) -> bool:
	for roll_seed in range(5, 150):
		seed(roll_seed)
		if (randf() >= 0.5) == fast:
			seed(roll_seed)
			return true
	return false


func _walk() -> Vector2:
	var from: float = home.actor.position.x
	var start: float = home.world_clock.snapshot()["day_minute"]
	home.apply_player_input(Vector2.RIGHT)
	for frame in 12:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return Vector2(home.actor.position.x - from, float(home.world_clock.snapshot()["day_minute"]) - start)
