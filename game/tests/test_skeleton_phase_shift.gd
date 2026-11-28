extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const History = preload("res://scripts/runtime2d/position_history_2d.gd")
const FOX := "M_QUIET_FOX_N"
const LUNA_START := Vector2(360, 455)
const FOX_START := Vector2(457, 455)
const CURRENT := Vector2(373, 502)
const FOX_CURRENT := Vector2(463, 502)
const DECK_POINT := Vector2(542, 460)

var path := "user://luna_phase_test_%d.json" % OS.get_process_id()
var game: Node
var home: Island


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 4.0
	_open()
	await physics_frame
	home.flask_state = 1
	home.mia_experienced = true
	var panel := home._alchemy_panel
	for element in ["Cosmo", "Limbo", "Tempo"]:
		panel._select(true, element)
	panel._mix()
	assert(panel._effect == "ALC-R36" and not panel._fill.disabled)
	panel.fill_effect.emit(panel._effect)
	assert(await _record_a_real_minute())
	assert(await _load_and_throw())
	assert(_reject_changed_geometry_and_scene())
	assert(_check_gap_and_identity())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Phase shift: real one-minute samples, conserved state, disk reload, actual throw, removed support and scene/identity boundaries passed")
	quit()


func _open() -> void:
	game = Scene.instantiate()
	game.profile_path = path
	home = game.get_node("Home") as Island
	home.keyboard = false
	root.add_child(game)


func _record_a_real_minute() -> bool:
	home._move_home_travelers(LUNA_START, Island.ISLAND_ID)
	var fox := home.get_natural_fauna(FOX)
	home._place_friend(fox, FOX_START, 0.0)
	fox.set_parameter("ai_enabled", false)
	var turtle := home.get_natural_fauna("M_QUIET_TURTLE_N")
	var raised_deck := {"bounds": Rect2(DECK_POINT - Vector2(38, 36), Vector2(76, 72)), "height": 37.0}
	home._surfaces.append(raised_deck)
	home._place_friend(turtle, DECK_POINT, 37.0)
	turtle.set_parameter("ai_enabled", false)
	assert(home.world_clock.set_mode(Island.WorldClock.FAST))
	assert(home.drink_flask() and home.actor.position == LUNA_START)
	assert(await _reach_sample(3))
	home._move_home_travelers(CURRENT, Island.ISLAND_ID)
	home._place_friend(fox, FOX_CURRENT, 0.0)
	home._place_friend(turtle, Vector2(577, 525), 0.0)
	home._surfaces.erase(raised_deck)
	# The ground motion step replaces the turtle's old recovery anchor after the temporary deck is gone.
	assert(await _reach_sample(62))
	var phase_before_pause := home._phase_history.snapshot()
	assert(game.system_pause.begin(Island.SystemPause.EDITOR, home, home.actor))
	for frame in 8:
		await physics_frame
	assert(home._phase_history.snapshot() == phase_before_pause)
	game.system_pause.finish()
	var actor := home.actor as Island.EntityBody
	assert(actor.record.set_parameter("health", 56))
	assert(actor.set_parameter("size", 1.2))
	home.has_donut = true
	var minute := home.world_clock.minute_of_day()
	assert(home.drink_flask() and actor.position.is_equal_approx(LUNA_START))
	assert(actor.get_parameter("health") == 56 and is_equal_approx(actor.body_size, 1.2) and home.has_donut)
	assert(home.world_clock.minute_of_day() == minute)
	assert(game.save_game())
	return true


func _load_and_throw() -> bool:
	game.queue_free()
	await process_frame
	_open()
	await physics_frame
	var fox := home.get_natural_fauna(FOX)
	assert(fox.position.is_equal_approx(FOX_CURRENT))
	assert(fox.record.set_parameter("health", 72))
	assert(fox.set_parameter("luna_relation", "AFRAID"))
	var aim := fox.position
	assert(home.flask_effect == "ALC-R36" and home._throw_flask(aim))
	for frame in 135:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(home.get_natural_fauna(FOX) == fox and fox.position.is_equal_approx(FOX_START))
	assert(fox.get_parameter("health") == 72 and fox.get_parameter("luna_relation") == "AFRAID")
	return true


func _reject_changed_geometry_and_scene() -> bool:
	var turtle := home.get_natural_fauna("M_QUIET_TURTLE_N")
	var before := turtle.position
	var scope := home._phase_scene(before)
	assert(home._phase_history.past_position(turtle.entity_id, turtle.get_instance_id(), scope) == Vector3(DECK_POINT.x, DECK_POINT.y, 37.0))
	assert(home._apply_consumable(Island.ConsumableProfile.RECIPES["ALC-R36"], turtle))
	assert(turtle.position == before)

	var at_home: Vector2 = home.actor.position
	var other := Vector2(1350, 370)
	home._move_home_travelers(other, home._entity_location(other))
	assert(home.drink_flask() and home.actor.position == other)
	home._move_home_travelers(at_home, Island.ISLAND_ID)
	assert(not home._phase_history.past_position(home.actor.entity_id, home.actor.get_instance_id(), home._phase_scene(at_home)).is_finite())
	return true


func _check_gap_and_identity() -> bool:
	var trail := History.new()
	for tick in range(1, 64):
		# Advance in physics-sized pieces. The missing second must stay missing.
		while not trail.advance(0.25):
			pass
		trail.observe("LUNA", 4, "ET_START_ISLAND", Vector3.INF if tick == 3 else Vector3(100, 100, 0))
	assert(not trail.past_position("LUNA", 4, "ET_START_ISLAND").is_finite())
	assert(not trail.past_position("LUNA", 5, "ET_START_ISLAND").is_finite())
	var invalid := trail.snapshot()
	invalid["tracks"]["LUNA"]["samples"][0][0] = -13
	assert(not History.new().restore(invalid, 24))
	return true


func _reach_sample(target: int) -> bool:
	for frame in 1080:
		if home._phase_history._tick >= target:
			return true
		await physics_frame
	return false
