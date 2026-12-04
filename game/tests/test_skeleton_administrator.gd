extends SceneTree

const AdventureScene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Access = preload("res://scripts/runtime2d/access_state_2d.gd")
const Journal = preload("res://scripts/runtime2d/system_incident_journal_2d.gd")
const SaveStore = preload("res://scripts/runtime2d/save_store_2d.gd")

var game: Adventure
var _profile := "user://luna_administrator_test_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_instability_contract()
	_check_intervention_timing()
	Engine.time_scale = 3.0
	_open_playable_world()
	await physics_frame
	assert(game.journal.serial == 0)

	# Start the ordinary adventure and physically open the already authored bridge.
	assert(await _walk(Vector2(320, 264)))
	assert(game.home.interact() and game.home.has_donut)
	assert(await _walk(Vector2(320, 480)))
	assert(game.home.interact() and game.home.access.wand_mode == Access.PLAYFUL)
	assert(await _walk(Vector2(320, 374)) and await _walk(Vector2(686, 374)))
	assert(game.home.request_wand_parameter_edit(game.home.BRIDGE_YETI_ID, "ASLEEP", false))
	assert(game.home.interact() and not game.home.has_donut)
	assert(await _walk(Vector2(1288, 374)))
	await _walk_to_lake()
	assert(game.home.interact() and game.home.wand_pair.duplicate != null)
	assert(game.home.tick_wand_self_hack(3.05, true))
	assert(game.home.access.wand_mode == Access.DEVELOPER)
	assert(game.home.exchange_nearby_wand())
	assert(game.home.wand_pair.held == game.home.WandPair.DUPLICATE)
	assert(game.save_game())
	var known_world := game.home.make_snapshot()
	# Simulate a pre-M3.73 rollback snapshot with the original wand on the shore.
	known_world.erase("address_schema")
	for entry in known_world["entities"]:
		if entry["location_id"] == game.home.Lake.LOCATION_ID:
			entry["location_id"] = game.home.Lake.LEGACY_LOCATION_ID
	known_world["island"]["projection"]["location_id"] = game.home.Lake.LEGACY_LOCATION_ID

	print("ADMIN checkpoint: ordinary route and duplicate wand reached")
	# An integrity fault has ordinary recovery but does not count as player overload.
	assert(game.report_system_incident("DEV_SINGLE_FAULT"))
	assert(await _wait_for_recovery())
	assert(game.journal.applied == 0 and not game.journal.history[-1]["overload"])
	assert(is_zero_approx(game.journal.instability))
	for repeat in 2:
		assert(game.demonstrate_overload())
		assert(await _wait_for_recovery())
		assert(game.journal.applied == 0)

	# Closing the game while a real overflow is pending replays the same
	# recovery once. The already solved bridge and both physical wands survive.
	assert(game.demonstrate_overload())
	assert(game.journal.pending["action"] == Journal.RESET_WAND)
	assert(not game.demonstrate_overload())
	var accepted := game.journal.serial
	# A pending incident may also contain a pre-migration home checkpoint.
	game.queue_free()
	await process_frame
	var store := SaveStore.new()
	var old_profile := store.read_snapshot(_profile)
	assert(not old_profile.is_empty() and not old_profile["interrupted"].is_empty())
	old_profile["interrupted"]["address_schema"] = 3
	assert(store.write_snapshot(old_profile, _profile))
	paused = false
	_open_playable_world()
	assert(game._profile_valid and not game._interrupted.is_empty())
	assert(game._interrupted["address_schema"] == game.home.ADDRESS_SCHEMA)
	await physics_frame
	assert(await _wait_for_recovery())
	assert(game.journal.applied == 1 and game.journal.serial == accepted)
	assert(game.journal.instability > 55.0 and game.journal.instability <= 60.0)
	assert(game.home.access.wand_mode == Access.ORDINARY)
	assert(game.home.wand_pair.held == game.home.WandPair.DUPLICATE)
	var pressure_before := game.journal.instability
	assert(game.apply_local_rollback(known_world))
	assert(is_equal_approx(game.journal.instability, pressure_before))
	assert(game.home.wand_pair.original.ground_location_id == game.home.Lake.LOCATION_ID)
	assert(known_world["island"]["projection"]["location_id"] == game.home.Lake.LEGACY_LOCATION_ID)
	assert(game.load_game() and game.journal.applied == 1)
	assert(game.home.access.wand_mode == Access.ORDINARY and game.home.retreat_step == 2)
	assert(game.home.exchange_nearby_wand() and game.home.wand_pair.held == game.home.WandPair.ORIGINAL)
	assert(not game.home.tick_wand_self_hack(4.0, true))

	print("ADMIN checkpoint: durable first recovery and legacy migration passed")
	# The forest-valley route remains physically open with an ordinary wand.
	await _walk_from_lake()
	assert(await _walk(Vector2(1290, 374)) and await _walk(Vector2(320, 374)))
	assert(await _walk(Vector2(320, 480)))
	assert(game.home.interact() and game.home.access.wand_mode == Access.PLAYFUL)
	assert(await _walk(Vector2(320, 256)))
	assert(game.home.interact() and game.home.has_donut)
	assert(await _walk(Vector2(320, 374)) and await _walk(Vector2(1288, 374)))
	await _walk_to_lake()
	assert(game.home.tick_wand_self_hack(3.05, true))
	assert(game.home.access.wand_mode == Access.DEVELOPER)

	print("ADMIN checkpoint: restored DEVELOPER through the physical route")
	# Bring a real carried prop into the second recovery. The exact recovered
	# Entity and attachment move to the authored Void scene and back.
	await _walk_from_lake()
	assert(await _walk(Vector2(1290, 374)) and await _walk(Vector2(1420, 396)))
	var plank_id := game.home.Meadows.PLANK_ID
	assert(game.home.interact_with_attachment(plank_id))
	assert(game.home.actor.has_passenger())
	assert(game.demonstrate_overload() and await _wait_for_recovery())
	assert(game.journal.applied == 1 and game.home.actor.has_passenger())
	var return_point := game.home.actor.position
	game.journal.advance(Journal.INTERVENTION_INTERVAL)
	assert(game.demonstrate_overload())
	assert(game.journal.pending["action"] == Journal.REMOVE_LUNA)
	assert(await _wait_for_recovery())
	assert(game.journal.applied == 2 and game._away)
	assert(game.outer.actor == game.home.actor)
	assert(game.outer.current_address == game.outer.BLACK_VOID)
	assert(game.outer.actor.has_passenger() and game.outer.read_local_record() == "")
	assert(not game.load_game())
	Input.action_press("ui_right")
	for tick in 92:
		if game.outer.actor.position.x > 430.0:
			break
		await physics_frame
	Input.action_release("ui_right")
	assert(game.outer.actor.position.x > 430.0 and not game.outer.actor.motion.grounded)
	var saved_void_point := game.outer.actor.position
	assert(game.save_game())
	var final_serial := game.journal.serial
	await _restart()
	assert(game.journal.serial == final_serial and game.journal.applied == 2)
	assert(game._away and game.outer.actor == game.home.actor)
	assert(game.outer.actor.position.distance_to(saved_void_point) < 12.0)
	assert(not game.outer.use_route())
	var same_traveler := game.outer.actor
	assert(game.load_game() and game.outer.actor == same_traveler)

	var traveler := game.home.actor
	var item := game.home.entities.get_entity(plank_id)
	assert(traveler.has_passenger() and traveler._rider == item)
	Input.action_press("ui_right")
	assert(await _reach_pad())
	Input.action_release("ui_right")
	assert(game.outer.use_route())
	assert(not game._away and game.home.actor == traveler)
	assert(traveler.position.is_equal_approx(return_point) and traveler._rider == item)
	assert(game.home.has_donut and game.home.retreat_step == 2)
	assert(game.home.access.wand_mode == Access.DEVELOPER)
	await _restart()
	assert(not game._away and game.journal.serial == final_serial and game.journal.applied == 2)
	assert(game.home.actor.has_passenger() and game.home.actor.position.is_equal_approx(return_point))

	# An unavailable profile cannot prevent the ordinary technical recovery.
	game.profile_path = "res://unwritable_adventure_test.json"
	for attempt in 2:
		assert(game.demonstrate_overload() and await _wait_for_recovery())
		assert(game.journal.serial == final_serial and game.journal.applied == 2)
		assert(not game._recovery_only and not game.recovery.pending)
		assert(game.system_pause.mode.is_empty() and not game._recovery_view.active)
		assert(game.home.process_mode != Node.PROCESS_MODE_DISABLED)
		assert(game.home.actor.position.is_equal_approx(return_point))

	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_profile))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_profile + ".bak"))
	print("ADMIN: playable island, W6, overload, durable reset and physical Void round trip passed")
	quit()


func _check_intervention_timing() -> void:
	var current := Journal.new()
	for index in Journal.FIRST_THRESHOLD:
		assert(current.accept("OVERLOAD", true))
		current.acknowledge()
	assert(current.applied == 1)
	# A burst is still real instability, but cannot skip the interval.
	for index in 5:
		assert(current.accept("OVERLOAD", true))
		assert(current.pending["action"] == Journal.NONE)
		current.acknowledge()
	current.advance(Journal.INTERVENTION_INTERVAL - 1.0)
	var loaded := Journal.new()
	assert(loaded.restore(current.snapshot()))
	assert(loaded.accept("OVERLOAD", true) and loaded.pending["action"] == Journal.NONE)
	loaded.acknowledge()
	loaded.advance(1.0)
	assert(loaded.applied == 1)
	assert(loaded.accept("INTEGRITY_FAULT", false) and loaded.pending["action"] == Journal.NONE)
	loaded.acknowledge()
	assert(loaded.accept("OVERLOAD", true) and loaded.pending["action"] == Journal.REMOVE_LUNA)
	loaded.acknowledge(0.0, true)
	assert(loaded.applied == 1 and loaded.history[-1]["escaped"])
	assert(loaded.accept("OVERLOAD", true) and loaded.pending["action"] == Journal.REMOVE_LUNA)
	loaded.acknowledge()
	assert(loaded.applied == 2)
	# A solitary incident after a long stable interval is not enough.
	loaded.advance(Journal.WINDOW_SECONDS + 1.0)
	assert(loaded.accept("OVERLOAD", true) and loaded.pending["action"] == Journal.NONE)
	loaded.acknowledge()
	assert(loaded.accept("OVERLOAD", true) and loaded.pending["action"] == Journal.PARLEY)
	loaded.acknowledge()
	assert(loaded.applied == 3)
	assert(loaded.accept("OVERLOAD", true) and loaded.pending["action"] == Journal.NONE)
	loaded.acknowledge()


func _check_instability_contract() -> void:
	var value := Journal.new()
	assert(value.accept("FAULT", false))
	value.acknowledge()
	assert(is_zero_approx(value.instability))
	assert(value.accept("OVERFLOW", true))
	assert(not value.accept("DUPLICATE", true))
	assert(is_zero_approx(value.instability))
	var restored := Journal.new()
	assert(restored.restore(value.snapshot()))
	restored.acknowledge()
	restored.acknowledge()
	assert(is_equal_approx(restored.instability, 20.0))
	restored.advance(300.0)
	assert(is_equal_approx(restored.instability, 18.5))
	var legacy := restored.snapshot()
	legacy.erase("instability")
	var migrated := Journal.new()
	assert(migrated.restore(legacy))
	assert(is_equal_approx(migrated.instability, restored.instability))
	var invalid := restored.snapshot()
	invalid["instability"] = 101.0
	assert(not migrated.restore(invalid))
	assert(is_equal_approx(migrated.instability, 18.5))
	for index in range(10):
		assert(restored.accept("OVERFLOW", true))
		restored.acknowledge()
	assert(is_equal_approx(restored.instability, Journal.INSTABILITY_MAX))
	restored.advance(30000.0)
	assert(is_zero_approx(restored.instability))


func _open_playable_world() -> void:
	game = AdventureScene.instantiate()
	game.profile_path = _profile
	game.get_node("Home").keyboard = false
	root.add_child(game)


func _restart() -> void:
	game.queue_free()
	await process_frame
	paused = false
	_open_playable_world()
	await physics_frame


# Follow the authored dry forest-valley connection, never the temporary
# direct meadows-to-lake deck. Exercise the same supports after a rollback.
func _lake_route() -> Array[Vector2]:
	return [Vector2(1290, 374), Vector2(1290, 605), Vector2(1885, 603),
		Vector2(1888, 246), Vector2(1909, 109), Vector2(2140, 120),
		Vector2(2140, 220), Vector2(2130, 305), Vector2(2240, 305),
		Vector2(2240, 425), Vector2(2265, 425), Vector2(2340, 425), game.home.Lake.SHORE]


func _walk_to_lake() -> void:
	var recoveries: int = game.home.actor.recoveries
	for point in _lake_route():
		assert(await _walk(point))
		assert(game.home.actor.motion.grounded and game.home.actor.recoveries == recoveries)
	assert(game.home.actor.location_id == game.home.Lake.LOCATION_ID)


func _walk_from_lake() -> void:
	var points := _lake_route()
	points.reverse()
	var recoveries: int = game.home.actor.recoveries
	for point in points:
		assert(await _walk(point))
		assert(game.home.actor.motion.grounded and game.home.actor.recoveries == recoveries)
	assert(game.home.actor.location_id == game.home.Meadows.LOCATION_ID)


func _walk(target: Vector2) -> bool:
	for tick in 320:
		var offset := target - game.home.actor.position
		if offset.length_squared() < 76.0:
			game.home.apply_player_input(Vector2.ZERO)
			await physics_frame
			# Traversing a forest tread can bring the feet to the destination
			# before gravity settles the body onto the ordinary trail.
			for settle in 24:
				if game.home.actor.motion.grounded:
					return true
				await physics_frame
			return false
		game.home.apply_player_input(offset.normalized())
		await physics_frame
	game.home.apply_player_input(Vector2.ZERO)
	push_error("Could not walk to %s, stopped at %s" % [target, game.home.actor.position])
	return false


func _wait_for_recovery() -> bool:
	var message: String = game._recovery_view.get_node("Message").text
	if not message.begins_with("Simulation suspended"):
		return false
	# Exercise the presentation deadline without waiting ten seconds per intervention.
	game._recovery_view._process(game.RecoveryView.DURATION)
	await physics_frame
	return game._interrupted.is_empty() and not game.recovery.pending \
		and game.system_pause.mode.is_empty() and not paused


func _reach_pad() -> bool:
	for tick in 180:
		if game.outer._at_action():
			return true
		await physics_frame
	return false
