extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Well = preload("res://scripts/skeleton/meadow_well_2d.gd")
const Meadows = preload("res://scripts/skeleton/meadows_layout.gd")
const Store = preload("res://scripts/runtime2d/save_store_2d.gd")
var path := "user://luna_meadow_well_%d.json" % OS.get_process_id()
var game: Node
var home: Node


func _initialize() -> void:
	call_deferred("_run")


func _open() -> void:
	game = Scene.instantiate()
	game.profile_path = path
	home = game.get_node("Home")
	home.keyboard = false
	root.add_child(game)


func _run() -> void:
	Engine.time_scale = 2.0
	_open()
	await physics_frame
	var baseline: Dictionary = home.make_snapshot()
	baseline.erase("meadow_well")
	assert(home.apply_snapshot(JSON.parse_string(JSON.stringify(baseline))))
	assert(home.meadow_well.state["stage"] == "unseen")
	assert(home._ordinary_arrival_is_safe(Meadows.LOCATION_ID, Well.CENTER, Well.BOTTOM))
	assert(not home._ordinary_arrival_is_safe(Meadows.LOCATION_ID, Well.CENTER, 0.0))
	# Only the beginning of the side walk is fixture-positioned.
	home._move_home_travelers(Vector2(1320, 650), Meadows.LOCATION_ID)
	assert(await _walk(Well.TRIGGER))
	assert(home.meadow_well.state["stage"] == "open" and home.meadow_well.state["trail"].size() >= 1)
	assert(game.journal.serial == 0 and not game.white_discovered)
	var before_pause: Dictionary = home.meadow_well.snapshot()
	paused = true
	for frame in 5:
		await physics_frame
	assert(home.meadow_well.snapshot() == before_pause)
	paused = false
	assert(game.system_pause.begin(game.SystemPause.STASIS, home, home.actor, 2.0))
	for frame in 5:
		await physics_frame
	assert(home.meadow_well.snapshot() == before_pause)
	game.system_pause.finish()
	assert(await _walk(Vector2(1340, 800)))
	assert(home.meadow_well.state["trail"].size() >= 2)
	assert(game.save_game())
	var recorded: Dictionary = _disk_state()
	assert(recorded["stage"] == "open" and recorded["trail"].size() == home.meadow_well.state["trail"].size())
	assert(is_equal_approx(float(recorded["elapsed"]), float(home.meadow_well.state["elapsed"])))
	game.queue_free()
	await process_frame
	_open()
	assert(game._profile_valid, "RE67 open profile failed to restore")
	assert(home.meadow_well.snapshot() == recorded, "RE67 open state differs: %s vs %s" % [home.meadow_well.snapshot(), recorded])
	assert(await _walk(Vector2(1340, 960)))
	assert(await _walk(Well.APPROACH))
	assert(home._nearby_action() == "Заглянуть в колодец" and home.interact())
	assert(home.meadow_well.state["stage"] == "open")
	var traveler = home.actor
	var identities: Array = home.entities.list_ids()
	var wand: Dictionary = home.wand_pair.snapshot()
	var social: Dictionary = home.social.snapshot()
	assert(home.world_clock.set_time_of_day(720.0))
	# Real jump input, movement, collision and landing in the well.
	assert(await _jump_inside("replay"))
	assert(home.actor == traveler and home.actor.position.distance_to(Well.APPEAR) <= 90.0)
	assert(home.actor.accepts_player_input() and home.meadow_well.state["trail"].size() >= 3)
	assert(home.entities.list_ids() == identities and home.wand_pair.snapshot() == wand)
	assert(home.social.snapshot() == social and home.world_clock.minute_of_day() >= 720)
	assert(game.journal.serial == 0 and not game.white_discovered and not game.meta.merged)
	var bad: Dictionary = home.make_snapshot()
	bad["meadow_well"]["trail"][0][0] = -1.0
	assert(not home.apply_snapshot(bad) and home.actor == traveler)
	assert(game.save_game())
	var replay: Dictionary = _disk_state()
	assert(replay["stage"] == "replay" and replay["trail"].size() == home.meadow_well.state["trail"].size())
	game.queue_free()
	await process_frame
	_open()
	assert(game._profile_valid, "RE67 replay profile failed to restore")
	assert(home.meadow_well.snapshot() == replay, "RE67 replay state differs")
	# Deviating from the recorded route is permitted and closes safely.
	var point: Vector2 = home.actor.position
	home.meadow_well.tick(float(replay["elapsed"]) + 1.0)
	home.meadow_well.tick(1.0)
	assert(home.meadow_well.state["stage"] == "closed" and home.meadow_well.state["outcome"] == "followed")
	assert(home.actor.position == point)
	# Afterwards the same real well is an ordinary pit with an ordinary exit.
	assert(await _walk(Vector2(1340, 960)))
	assert(await _walk(Well.APPROACH))
	assert(await _jump_inside("closed"))
	assert(home.actor.motion.grounded and is_equal_approx(home.actor.motion.elevation, Well.BOTTOM))
	assert(home._nearby_action() == "Подняться из колодца")
	assert(game.save_game() and game.load_game() and home.interact())
	assert(home.actor.motion.elevation == 0.0 and home.meadow_well.state["stage"] == "closed")
	# A fresh branch from the untouched baseline: wait instead of jumping.
	assert(home.apply_snapshot(baseline))
	home._move_home_travelers(Well.TRIGGER, Meadows.LOCATION_ID)
	home.meadow_well.tick(0.25)
	assert(home.meadow_well.state["stage"] == "open")
	var refusal: Vector2 = home.actor.position
	home.meadow_well.tick(Well.WINDOW)
	assert(home.meadow_well.state["stage"] == "ripple" and home.actor.position == refusal)
	assert(game.save_game() and game.load_game())
	home.meadow_well.tick(Well.RIPPLE)
	assert(home.meadow_well.state["stage"] == "closed" and home.meadow_well.state["outcome"] == "declined")
	home.meadow_well.tick(1.0)
	assert(home.actor.position == refusal and home.meadow_well.state["stage"] == "closed")
	assert(game.save_game() and game.load_game())
	assert(home.meadow_well.state["outcome"] == "declined" and home.actor.position == refusal)
	# Starting a jump and then using another movement mechanism cannot
	# fake the landing witness. The same well remains physically usable.
	assert(home.apply_snapshot(baseline))
	home._move_home_travelers(Well.TRIGGER, Meadows.LOCATION_ID)
	home.meadow_well.tick(0.25)
	home._move_home_travelers(Well.APPROACH, Meadows.LOCATION_ID)
	home.apply_player_input(Vector2.DOWN, true)
	assert(home.meadow_well.state["armed"])
	home._move_home_travelers(Well.CENTER, Meadows.LOCATION_ID, Well.BOTTOM)
	assert(not home.meadow_well.state["armed"])
	home.meadow_well.tick(0.25)
	assert(home.meadow_well.state["stage"] == "open" and home.actor.position == Well.CENTER)
	assert(home.interact())
	home._move_home_travelers(home.SPAWN, home.ISLAND_ID)
	assert(home.meadow_well.state["stage"] == "ripple" and home.meadow_well.state["outcome"] == "declined")
	home.meadow_well.tick(Well.RIPPLE)
	assert(home.meadow_well.state["stage"] == "closed" and home.actor.position == home.SPAWN)
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("RE67: real jump, two local time roles, both outcomes, pause, persistence and ordinary well")
	quit()


func _disk_state() -> Dictionary:
	var profile: Dictionary = Store.new().read_snapshot(path)
	return profile["state"]["meadow_well"]


func _walk(target: Vector2) -> bool:
	for frame in 280:
		var gap: Vector2 = target - home.actor.position
		if gap.length() < 4.0 and home.actor.motion.grounded:
			home.apply_player_input(Vector2.ZERO)
			return true
		home.apply_player_input((gap / 12.0).limit_length())
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	return false


func _jump_inside(expected_stage: String) -> bool:
	home.apply_player_input(Vector2.DOWN, true)
	for frame in 140:
		await physics_frame
		if expected_stage == "replay" and home.meadow_well.state["stage"] == "replay":
			home.apply_player_input(Vector2.ZERO)
			return true
		var gap: Vector2 = Well.CENTER - home.actor.position
		if gap.length() <= 5.0:
			home.apply_player_input(Vector2.ZERO)
		else:
			home.apply_player_input((gap / 12.0).limit_length())
		if expected_stage == "closed" and home.actor.motion.grounded \
				and Well.WELL.has_point(home.actor.position) and is_equal_approx(home.actor.motion.elevation, Well.BOTTOM):
			home.apply_player_input(Vector2.ZERO)
			return true
	home.apply_player_input(Vector2.ZERO)
	return false
