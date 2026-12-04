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
	# A distant tall wall must never activate the low well rim while jumping.
	var rim_walls: Array = home._walls.filter(func(wall: Dictionary): return (int(wall["layer"]) & Well.RIM_LAYER) != 0)
	assert(rim_walls.size() == Well.RIM.size(), "RE67 reserved rim bit overlaps a distant wall")
	home.actor._update_wall_mask(16.0)
	assert((home.actor.collision_mask & Well.RIM_LAYER) == 0, "RE67 rim still solid above its physical height")
	home.actor._update_wall_mask(home.actor.motion.elevation)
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
	assert(home.world_clock.set_time_of_day(720.0))
	# Save after genuine jump input, before the physical landing. A disk
	# rollback preserves the witness, without starting a second jump.
	home.apply_player_input(Vector2.DOWN, true)
	await physics_frame
	assert(home.meadow_well.state["armed"] and not home.actor.motion.grounded)
	assert(game.save_game())
	var airborne: Dictionary = _disk_state()
	var live_airborne: Dictionary = home.meadow_well.snapshot()
	assert(airborne["armed"], "The disk snapshot lost the physical jump witness")
	assert(game.load_game(), "F9 rejected the airborne snapshot")
	assert(home.meadow_well.snapshot() == live_airborne and not home.actor.motion.grounded, "F9 did not preserve the airborne state")
	game.queue_free()
	await process_frame
	_open()
	assert(game._profile_valid, "Airborne disk profile rejected")
	assert(home.meadow_well.snapshot() == airborne and not home.actor.motion.grounded, "Disk restart changed the armed jump")
	var traveler = home.actor
	var identities: Array = home.entities.list_ids()
	var wand: Dictionary = home.wand_pair.snapshot()
	var social: Dictionary = home.social.snapshot()
	var backpack: Dictionary = home.backpack.snapshot()
	# Real movement, collision and landing in the well after reload.
	assert(await _jump_inside("replay", false), "Saved jump did not complete")
	assert(home.actor == traveler and home.actor.position.distance_to(Well.APPEAR) <= 90.0)
	assert(home.actor.accepts_player_input() and home.meadow_well.state["trail"].size() >= 3)
	assert(home.entities.list_ids() == identities and home.wand_pair.snapshot() == wand)
	assert(home.backpack.snapshot() == backpack)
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
	var replay_checkpoint: Dictionary = home.make_snapshot()
	# Also walk back along the actual road while the past role is running.
	assert(await _walk(Vector2(1340, 960)))
	assert(await _walk(Well.APPROACH))
	if home.meadow_well.state["stage"] == "replay":
		home.meadow_well.tick(float(replay["elapsed"]) + 1.0)
	home.meadow_well.tick(Well.RIPPLE)
	assert(home.meadow_well.state["stage"] == "closed" and home.meadow_well.state["outcome"] == "followed")
	assert(home.actor.position.distance_to(Well.APPROACH) < 4.0)
	assert(home.apply_snapshot(replay_checkpoint))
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
	# Exercise the existing Time Button against its actual recorded history.
	# The artifact is fixture-owned here, not another new unlock path.
	assert(home.apply_snapshot(baseline))
	home.edge.time_owned = true
	home._move_home_travelers(Well.TRIGGER, Meadows.LOCATION_ID)
	home.meadow_well.tick(0.25)
	home._tick_local_time(0.1)
	for index in 8:
		home._tick_local_time(0.25)
	home._move_home_travelers(Well.APPROACH, Meadows.LOCATION_ID)
	for index in 4:
		home._tick_local_time(0.25)
	home.apply_player_input(Vector2.DOWN, true)
	assert(home.meadow_well.state["armed"])
	var preserved: Dictionary = home.meadow_well.snapshot()
	preserved["armed"] = false
	assert(home.rewind_local_time(2.0), "Time Button could not rewind its recorded meadow history")
	assert(home.actor.position == Well.TRIGGER and home.edge.time_owned)
	assert(home.meadow_well.snapshot() == preserved and home.actor.accepts_player_input())
	# RE67 appearance: record actual edits on the authoritative body, not
	# a separate echo inventory. Legacy coordinate-only samples still load.
	assert(home.apply_snapshot(baseline))
	home._move_home_travelers(Well.TRIGGER, Meadows.LOCATION_ID)
	home.meadow_well.tick(0.25)
	var original: Array = home.meadow_well.state["trail"][0].duplicate()
	assert(home.actor.set_parameter("size", 1.25))
	var changed_color := Color("87bfe8")
	assert(not home.actor.set_parameter("color", Color(0.25, 0.5, 0.75, 1.0)))
	assert(home.actor.set_parameter("color", changed_color))
	assert(home.access.set_wand_mode(home.AccessState.PLAYFUL))
	home.meadow_well.tick(0.5)
	var changed: Array = home.meadow_well.state["trail"].back()
	# SCALE uses the shared 0.1 step, so 1.25 is stored as 1.3.
	assert(is_equal_approx(float(home.actor.get_parameter("size")), 1.3))
	assert(is_equal_approx(float(changed[4]), 1.3) and changed.slice(5, 9) == [changed_color.r, changed_color.g, changed_color.b, changed_color.a] and changed[9] == home.AccessState.PLAYFUL)
	assert(home.meadow_well.state["trail"][0] == original)
	assert(game.save_game() and game.load_game())
	assert(home.meadow_well.state["trail"].back() == changed and is_equal_approx(float(home.actor.body_size), 1.3))
	var legacy: Dictionary = home.make_snapshot()
	legacy["meadow_well"]["trail"][0] = original.slice(0, 5)
	assert(home.apply_snapshot(legacy) and home.meadow_well.state["trail"][0].size() == 5)
	# A genuine guest mount freezes Home. It must close a local role before
	# the guest checkpoint is persisted, even when returning to the same XY.
	assert(home.apply_snapshot(baseline))
	home._move_home_travelers(Well.TRIGGER, Meadows.LOCATION_ID)
	home.meadow_well.tick(0.25)
	var origin: Vector2 = home.actor.position
	var active: Dictionary = home.meadow_well.snapshot()
	var active_copy: Dictionary = Well.guest_departure(active)
	assert(active["stage"] == "open" and active_copy["stage"] == "ripple" and active_copy["outcome"] == "declined")
	assert(Well.valid_snapshot(active_copy) and active_copy["trail"].is_empty())
	var old_replay: Dictionary = replay.duplicate(true)
	var finished_replay: Dictionary = Well.guest_departure(old_replay)
	assert(old_replay["stage"] == "replay" and finished_replay["outcome"] == "followed" and Well.valid_snapshot(finished_replay))
	var guest_ids: Array = home.entities.list_ids()
	var guest_backpack: Dictionary = home.backpack.snapshot()
	# Exercise the actual hosted M08 entry hook (artifact acquisition is
	# outside this regression). Failure to write must preserve the open role.
	game._profile_valid = false
	assert(not game._start_musical_buffer() and not game._away)
	game._profile_valid = true
	assert(home.meadow_well.snapshot() == active and home.actor.position == origin)
	assert(game._start_musical_buffer() and game._away)
	assert(home.meadow_well.state["stage"] == "ripple" and game._continuity["meadow_well"] == active_copy)
	assert(_disk_state()["stage"] == "ripple" and _disk_state()["outcome"] == "declined")
	assert(game.save_game() and game.load_game())
	game.queue_free()
	await process_frame
	_open()
	assert(game._profile_valid and game._away and home.meadow_well.state["stage"] == "ripple")
	assert(game._return_to_home() and home.actor.position == origin)
	home.meadow_well.tick(Well.RIPPLE)
	assert(home.meadow_well.state["stage"] == "closed" and home.meadow_well.state["outcome"] == "declined")
	assert(home.entities.list_ids() == guest_ids and home.backpack.snapshot() == guest_backpack)
	assert(game.journal.serial == 0 and not game.white_discovered)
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


func _jump_inside(expected_stage: String, start_jump: bool = true) -> bool:
	home.apply_player_input(Vector2.DOWN, start_jump)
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
