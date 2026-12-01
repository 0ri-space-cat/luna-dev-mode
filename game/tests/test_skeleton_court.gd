extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = Adventure.Island
const Cases = Adventure.CourtJournal

var game: Adventure
var profile := "user://luna_court_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _open() -> void:
	game = Scene.instantiate()
	game.profile_path = profile
	root.add_child(game)


func _restart() -> void:
	game.queue_free()
	await process_frame
	_open()


func _key(code: Key, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.shift_pressed = shift
	root.push_input(event, true)


func _check_bounded_evidence() -> void:
	var evidence := Cases.new()
	var first := ""
	for index in Cases.KILL_RECORDS_PER_VICTIM:
		var episode := evidence.begin_death_episode("SAME_FAUNA")
		if first.is_empty():
			first = episode
		assert(evidence.suspect_kill(episode) and evidence.confirm_kill(episode))
	var pending := evidence.begin_death_episode("SAME_FAUNA")
	assert(evidence.suspect_kill(pending))
	assert(evidence.count_case(Cases.CRUELTY) == Cases.KILL_RECORDS_PER_VICTIM)
	assert(evidence.kills.has(first))
	# Save during the revival window, then rescue the animal.
	var loaded := Cases.new()
	assert(loaded.restore(evidence.snapshot()))
	loaded.kills.erase(pending)
	assert(loaded.count_case(Cases.CRUELTY) == Cases.KILL_RECORDS_PER_VICTIM)
	assert(loaded.kills.has(first))
	var settled := loaded.begin_death_episode("SAME_FAUNA")
	assert(loaded.suspect_kill(settled) and loaded.confirm_kill(settled))
	assert(not loaded.kills.has(first) and loaded.kills[settled])
	assert(loaded.count_case(Cases.CRUELTY) == Cases.KILL_RECORDS_PER_VICTIM)
	assert(not loaded.confirm_kill(settled))


func _run() -> void:
	_check_bounded_evidence()
	_open()
	assert(game._profile_valid and not is_instance_valid(game._court_view))
	var home := game.home
	home._move_home_travelers(Vector2(320, 480), Island.ISLAND_ID)
	assert(home.interact())
	var fox := home.get_natural_fauna(Island.Meadows.FOX_ID)
	var identity := fox.entity_id
	fox.set_parameter("ai_enabled", false)
	home._move_home_travelers(fox.position - Vector2(43, 0), home._entity_location(fox.position))
	var checkpoint := home.make_snapshot()
	assert(home.request_wand_parameter_edit(identity, "IS_ALIVE", false))
	var canceled := fox.death_episode_id
	assert(game.court_journal.kills.has(canceled) and game.court_journal.count_case(Cases.CRUELTY) == 0)
	assert(game.apply_local_rollback(checkpoint) and not game.court_journal.kills.has(canceled))
	fox = home.get_natural_fauna(identity)
	assert(home.request_wand_parameter_edit(identity, "IS_ALIVE", false))
	assert(home.request_wand_parameter_edit(identity, "IS_ALIVE", true))
	assert(game.court_journal.death_evasions.size() == 1 and game.court_journal.kills.is_empty())
	assert(fox.set_parameter("alive", false))
	game._update_kill_records()
	assert(game.court_journal.kills.is_empty())
	assert(home.request_wand_parameter_edit(identity, "IS_ALIVE", true))
	var before_dormant := game.court_journal.death_serial
	assert(home._apply_consumable([{"id": "DORMANT", "value": 2}], fox, fox.position))
	game._update_kill_records()
	assert(game.court_journal.kills.is_empty() and game.court_journal.death_serial == before_dormant)
	fox.resume_suspended_life()
	assert(fox.get_parameter("alive"))
	# The real lethal alchemy command has its own source in the command audit.
	checkpoint = home.make_snapshot()
	assert(home._apply_consumable([{"id": "MORI"}], fox, fox.position))
	var canceled_mori := fox.death_episode_id
	assert(game.court_journal.kills.has(canceled_mori) and game.court_journal.count_case(Cases.CRUELTY) == 0)
	assert(game.apply_local_rollback(checkpoint) and not game.court_journal.kills.has(canceled_mori))
	fox = home.get_natural_fauna(identity)
	assert(home._apply_consumable([{"id": "MORI"}], fox, fox.position))
	var settled := fox.death_episode_id
	fox.death_remaining -= Island.Fauna.BLINK_SECONDS + 0.1
	game._update_kill_records()
	assert(game.court_journal.kills[settled] and game.court_journal.count_case(Cases.CRUELTY) == 1)

	# Preload a long history to exercise high thresholds without farming.
	var cases := game.court_journal
	cases.forest_interactions = Cases.FOREST_THRESHOLD - 1
	for index in range(1, Cases.CRUELTY_THRESHOLD):
		var episode := cases.begin_death_episode("PAST_FAUNA_%d" % (index % Cases.DISTINCT_VICTIMS))
		assert(cases.suspect_kill(episode))
		assert(cases.confirm_kill(episode))
	while cases.death_evasions.size() < Cases.REVIVAL_THRESHOLD:
		assert(cases.record_death_evasion(cases.begin_death_episode(identity)))
	var bank: Vector2 = home.forest_bank.INTERACTION_POINT + Vector2(0, 34)
	home._move_home_travelers(bank, home.forest_bank.LOCATION_ID)
	assert(home.interact() and home.interact() and game.save_game() and game.load_game())
	assert(not is_instance_valid(game._court_view))
	var origin: Vector2 = home.actor.position
	var wand := home.wand_pair.snapshot()
	var incident_history := game.journal.history.duplicate(true)
	var active_time := game.journal.active_seconds
	await _restart()
	assert(game._profile_valid and game.system_pause.mode == game.SystemPause.COURT)
	assert(game.court_journal.hearing == Cases.INDECENCY and game.outer == null)
	assert("%d раз" % (Cases.FOREST_THRESHOLD + 1) in game._court_view._speech.text)
	assert(not game.save_game() and not game.load_game() and not game.demonstrate_overload())
	game._process(0.1)
	assert(is_equal_approx(game.journal.active_seconds, active_time))
	await _restart()
	assert(game.court_journal.hearing == Cases.INDECENCY and is_instance_valid(game._court_view))
	game._process(game.HEARING_SECONDS)
	home = game.home
	assert(game.system_pause.mode.is_empty() and home.actor.position.is_equal_approx(origin))
	assert(home.wand_pair.snapshot() == wand and game.court_journal.forest_case_adjudicated)
	assert(game._active_court_effect() == Cases.INDECENCY)
	game._on_frost_cast(Island.Meadows.ICE_SECONDS)
	assert(not game._allow_frost() and game.court_journal.frost_ready_at > game.journal.active_seconds + Island.Meadows.ICE_SECONDS)
	await _restart()
	home = game.home
	assert(game._profile_valid and not is_instance_valid(game._court_view) and not game._allow_frost())
	_key(KEY_TAB, true)
	assert(game.system_pause.mode == game.SystemPause.EDITOR)
	var panel := home._debug_editor
	var buttons := panel.find_children("*", "Button", true, false)
	var action: Button
	for button in buttons:
		if button.text == "Снять":
			action = button
	assert(action != null and home.get_wand_editor_tabs(Island.SELF_TARGET_ID).is_empty())
	action.pressed.emit()
	assert(game._active_court_effect().is_empty() and game._allow_frost())
	_key(KEY_ESCAPE)
	assert(game.load_game() and game._active_court_effect().is_empty())
	await _restart()
	assert(game._profile_valid and not is_instance_valid(game._court_view))
	game._process(Cases.HEARING_INTERVAL + 0.1)
	assert(game.save_game())
	await _restart()
	assert(game._profile_valid and game.court_journal.hearing == Cases.CRUELTY)
	game._process(game.HEARING_SECONDS)
	assert(game._active_court_effect() == Cases.CRUELTY and game.court_journal.closed_cases == [Cases.CRUELTY])
	home = game.home
	fox = home.get_natural_fauna(identity)
	fox.death_remaining = 0.0
	fox._physics_process(0.0)
	var health: int = fox.get_parameter("health")
	assert(home._apply_consumable([{"id": "ELECTRO", "value": 8}], fox, fox.position))
	assert(fox.get_parameter("health") == health - 7)
	game._process(Cases.HEARING_INTERVAL + 0.1)
	assert(game._active_court_effect().is_empty() and game.save_game())
	await _restart()
	assert(game._profile_valid and game.court_journal.hearing == Cases.EVASION)
	game._process(game.HEARING_SECONDS)
	home = game.home
	home.player_mana = 0.0
	home._tick_player_effort(1.0)
	assert(is_equal_approx(home.player_mana, home.MANA_REGEN * 0.85))
	assert(game.journal.history == incident_history and not game.white_discovered and not game.meta.merged)
	assert(game.court_journal.closed_cases.size() == 2)

	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("Three courts: provenance, rollback, full session, interrupted hearing, effects and safe return passed")
	quit()
