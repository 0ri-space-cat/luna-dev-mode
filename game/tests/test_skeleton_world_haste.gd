extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const FOX := "M_QUIET_FOX_N"
const HOME := Vector2(371, 458)
const FOX_POINT := Vector2(400, 518)

var path := "user://luna_world_haste_test_%d.json" % OS.get_process_id()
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
	panel._select(true, "Electro")
	panel._select(true, "Tempo")
	panel._mix()
	assert(panel._effect == "ALC-R27" and not panel._fill.disabled)
	panel.fill_effect.emit(panel._effect)
	assert(await _different_paces())
	assert(await _city_schedule_and_persistence())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("World haste: independent Luna and world speeds, Yuki clock, live city schedule, pause, saved dose and expiry passed")
	quit()


func _different_paces() -> bool:
	home.yuki.ownership = 2
	assert(home.install_yuki_rule("", "EVERY 60 SPAWN CAT"))
	assert(home._apply_alchemy("ALC-R08"))
	var normal := await _run_lanes()
	assert(normal["luna"] > 25.0 and normal["fox"] > 10.0)
	assert(home.drink_flask() and home._world_haste.remaining == 60.0)
	var fast := await _run_lanes()
	# At either rendering cadence, the two bodies use different clocks.
	var fast_luna_rate: float = fast["luna"] / fast["glow"]
	var normal_luna_rate: float = normal["luna"] / normal["glow"]
	assert(absf(fast_luna_rate - normal_luna_rate) < 0.1)
	assert(absf(fast["fox"] / fast["glow"] - 2.0 * normal["fox"] / normal["glow"]) < 0.2)
	assert(is_equal_approx(fast["world"], fast["glow"] * 2.0))
	assert(is_equal_approx(fast["rule"], fast["world"]))
	assert(is_equal_approx(home._world_haste.remaining, 60.0 - fast["glow"]))
	var before := home._world_haste.remaining
	assert(game.system_pause.begin(Island.SystemPause.EDITOR, home, home.actor))
	for frame in 8:
		await physics_frame
	assert(home._world_haste.remaining == before)
	game.system_pause.finish()
	assert(game.save_game() and game.load_game())
	assert(home._world_haste.remaining == before and home.world_clock.mode == Island.WorldClock.NORMAL)
	return true


func _run_lanes() -> Dictionary:
	home._move_home_travelers(HOME, Island.ISLAND_ID)
	var fox := home.get_natural_fauna(FOX)
	home._place_friend(fox, FOX_POINT, 0.0)
	fox.autonomous_destination = FOX_POINT + Vector2(140, 0)
	var minute: float = home.world_clock.snapshot()["day_minute"]
	var timer: float = home.yuki.rules[0]["elapsed"]
	var glow := home._alchemy_glow.remaining
	home.apply_player_input(Vector2.RIGHT)
	for frame in 12:
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	fox.autonomous_destination = Vector2.INF
	return {"luna": home.actor.position.x - HOME.x, "fox": fox.position.x - FOX_POINT.x,
		"world": float(home.world_clock.snapshot()["day_minute"]) - minute,
		"rule": float(home.yuki.rules[0]["elapsed"]) - timer, "glow": glow - home._alchemy_glow.remaining}


func _city_schedule_and_persistence() -> bool:
	assert(home._apply_alchemy("ALC-R09") and home._world_haste.remaining == 0.0)
	var yuki := home.entities.get_entity(Island.City.YUKI) as Island.EntityBody
	var threshold: Vector2 = Island.FriendRoutes.YUKI_INSIDE[-1]
	home._place_friend(yuki, threshold, 0.0)
	var just_before_evening := Island.WorldClock.EVENING_MINUTE - 0.05
	assert(home.world_clock.set_time_of_day(just_before_evening))
	await physics_frame
	assert(Island.City.WORKSHOP.has_point(yuki.position) and home.world_clock.phase() == Island.WorldClock.Phase.DAY)
	home._place_friend(yuki, threshold, 0.0)
	assert(home.world_clock.set_time_of_day(just_before_evening))
	assert(home._apply_consumable([{"id": "WORLD_HASTE", "value": 1}], home.actor))
	await physics_frame
	assert(home.world_clock.phase() == Island.WorldClock.Phase.EVENING)
	assert(not Island.City.WORKSHOP.has_point(yuki.position) and yuki.location_id == Island.City.CITY_ID)
	for frame in 42:
		await physics_frame
		if home._world_haste.remaining == 0.0:
			break
	assert(home._world_haste.remaining == 0.0 and yuki.world_motion_scale == 1.0 and home.actor.world_motion_scale == 1.0)
	return true
