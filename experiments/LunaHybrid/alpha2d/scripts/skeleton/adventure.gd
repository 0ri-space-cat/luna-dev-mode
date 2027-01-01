extends Node2D
## The normal playable island and outer routes share one profile and traveler.

signal gameplay_event(event: Dictionary)
signal intervention_applied(action: String)

const Island = preload("res://alpha2d/scripts/skeleton/start_island.gd")
const MeadowWell = preload("res://alpha2d/scripts/skeleton/meadow_well_2d.gd")
const MetaMemory = preload("res://alpha2d/scripts/skeleton/meta_memory_2d.gd")
const OuterRoutes = preload("res://alpha2d/scripts/skeleton/outer_routes_fixture.gd")
const OUTER = preload("res://alpha2d/scenes/skeleton/outer_routes.tscn")
const Recovery = preload("res://alpha2d/scripts/runtime2d/game_recovery_2d.gd")
const RecoveryView = preload("res://alpha2d/scripts/runtime2d/recovery_presentation_2d.gd")
const SystemPause = preload("res://alpha2d/scripts/runtime2d/system_pause_2d.gd")
const Observations = preload("res://alpha2d/scripts/runtime2d/administrator_observations_2d.gd")
const Ecology = preload("res://alpha2d/scripts/runtime2d/ecology_journal_2d.gd")
const Journal = preload("res://alpha2d/scripts/runtime2d/system_incident_journal_2d.gd")
const CourtJournal = preload("res://alpha2d/scripts/runtime2d/administrator_court_journal_2d.gd")
const CourtPresentation = preload("res://alpha2d/scripts/skeleton/court_presentation_2d.gd")
const RareDirector = preload("res://alpha2d/scripts/runtime2d/rare_encounter_director_2d.gd")
const EventBus = preload("res://alpha2d/scripts/core/event_bus.gd")
const Store = preload("res://alpha2d/scripts/runtime2d/save_store_2d.gd")
const VortexImpostor = preload("res://alpha2d/scripts/skeleton/vortex_impostor_2d.gd")
const PauseMenu = preload("res://alpha2d/scripts/skeleton/adventure_pause_menu_2d.gd")
const GUEST_OFFSET := Vector2(6000, 0)
const PROFILE_KIND := "luna_adventure"
const CHECKPOINT_SECONDS := 0.5
const JOURNAL_FLUSH_SECONDS := 30.0
const HEARING_SECONDS := 5.0
const SAVABLE_ROUTE_ENTRIES := [OuterRoutes.MEADOWS, OuterRoutes.LUMA, OuterRoutes.BUFFER,
	OuterRoutes.GHOST_ENTRY, OuterRoutes.BACKDROP_ENTRY, OuterRoutes.DESKTOP, OuterRoutes.VORTEX_ESCAPE_ENTRY]

@export var profile_path := "user://luna_adventure.json"
var journal := Journal.new()
var rare_encounters := RareDirector.new()
var ecology := Ecology.new()
var observations := Observations.new()
var court_journal := CourtJournal.new()
var recovery := Recovery.new()
var events := EventBus.new()
var outer: OuterRoutes

var _store := Store.new()
var _manual: Dictionary = {}
var _continuity: Dictionary = {}
var _interrupted: Dictionary = {}
var _away := false
var white_discovered := false
var meta := MetaMemory.new()
var _guest_save: Dictionary = {}
var _impostor_seen := false
var _impostor: VortexImpostor
var _recovery_only := false
var _recovery_scene := ""
var _ready_for_play := false
var _profile_valid := true
var _checkpoint_elapsed := 0.0
var _journal_elapsed := 0.0
var _pause_menu: PauseMenu
var _court_view: CourtPresentation
var _court_seconds := 0.0

@onready var home: Island = $Home
@onready var _recovery_view: RecoveryView = $Recovery
@onready var system_pause: SystemPause = $SystemPause


func _ready() -> void:
	recovery.safe_actor_limit = home._entity_limit()
	home.managed_save = true
	home.system_pause = system_pause
	system_pause.ended.connect(_on_pause_ended)
	home.vortex_visit_requested = _start_vortex_visit
	home.frost_cast_allowed = _allow_frost
	home.supernova_work_requested = _reserve_supernova_work
	home.supernova_pressure = func(): return events.reserved_work
	home.restriction_text = _restriction_label
	home.court_effect = _active_court_effect
	home.dismiss_court_effect = _dismiss_court_effect
	home.frost_cast.connect(_on_frost_cast)
	home.wand_mode_requested = _commit_wand_mode
	home.public_ride_requested = _start_public_ride
	home.musical_buffer_requested = _start_musical_buffer
	home.desktop_requested = _start_desktop_visit
	home.ghost_ride_requested = _start_ghost_ride
	home.meta_merged = func(): return meta.merged
	home.yuki_wallpaper_memory = meta
	home.yuki_wallpaper_select = _choose_meta_wallpaper
	home.commands.parameter_changed.connect(_on_parameter_changed)
	home.fauna_death_started.connect(_on_fauna_death_started)
	home.forest_bank_interacted.connect(_on_forest_bank_interacted)
	home.ancient_console.command_submitted.connect(_on_ancient_command)
	_pause_menu = PauseMenu.new()
	add_child(_pause_menu)
	_pause_menu.setup(save_game, load_game, home.set_game_mode)
	events.event_dropped.connect(_on_overflow)
	_recovery_view.finished.connect(_finish_recovery)
	var profile := _store.read_snapshot(profile_path)
	if not profile.is_empty():
		_profile_valid = _restore_profile(profile)
	elif FileAccess.file_exists(profile_path) or FileAccess.file_exists(profile_path + ".bak"):
		_profile_valid = false
	if not _profile_valid:
		_notice("Запись мира недоступна")
	_ready_for_play = true
	if not _away and _interrupted.is_empty():
		mark_safe_state()
		if profile.is_empty() or not _start_pending_hearing():
			_present_encounter()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _ready_for_play and _has_persistent_history() and _interrupted.is_empty():
		_write_profile(journal, _manual, _continuity, {}, _away, _guest_save)


func _process(delta: float) -> void:
	if is_instance_valid(_court_view):
		_court_seconds -= delta
		if _court_seconds <= 0.0:
			_finish_hearing()
		return
	if not _ready_for_play or _simulation_suspended():
		return
	journal.advance(delta)
	events.advance_work(delta)
	if not court_journal.effect.is_empty() and _active_court_effect().is_empty():
		court_journal.clear_effect()
	_tick_rare_encounters()
	if is_instance_valid(home.administrator) and not journal.encounter_is_active():
		home.hide_administrator()
	events.drain(self)
	_checkpoint_elapsed += delta
	if _checkpoint_elapsed >= CHECKPOINT_SECONDS:
		_checkpoint_elapsed = 0.0
		mark_safe_state()
		_update_kill_records()
		if not _away and journal.encounter_is_active() and not is_instance_valid(home.administrator):
			home.show_administrator(_commit_mercy)
	if _has_persistent_history() and _interrupted.is_empty():
		_journal_elapsed += delta
		if _journal_elapsed >= JOURNAL_FLUSH_SECONDS:
			_journal_elapsed = 0.0
			_write_profile(journal, _manual, _continuity, {}, _away, _guest_save)


func _physics_process(_delta: float) -> void:
	if system_pause.mode == SystemPause.RECOVERY and system_pause.freed \
			and journal.pending.get("overload", false) and not _recovery_only \
			and (_recovery_scene != home._phase_scene(home.actor.position) or home.beyond_recovery_ground()):
		_finish_recovery(true)


func _unhandled_key_input(event: InputEvent) -> void:
	if not _ready_for_play or get_tree().paused or is_instance_valid(_impostor) or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if not _away and home.phantom_active():
		if key == KEY_ESCAPE:
			home.wand_spatial.end_phantom()
		get_viewport().set_input_as_handled()
		return
	if not system_pause.mode.is_empty():
		_handle_suspended_key(key)
		return
	match key:
		KEY_ESCAPE:
			if _away and outer.current_address in [OuterRoutes.DESKTOP, OuterRoutes.WHITE_ADDRESS]:
				return
			_pause_menu.open(home.game_mode, not _away)
		KEY_F5:
			_notice("Сохранено" if save_game() else "Сохранение недоступно")
		KEY_F9:
			_notice("Загружено" if load_game() else "Загрузка недоступна")
		KEY_F7:
			if OS.has_feature("editor"):
				demonstrate_overload()
		_:
			return
	get_viewport().set_input_as_handled()


func _handle_suspended_key(key: Key) -> void:
	if key == KEY_F5 and system_pause.mode == SystemPause.STASIS:
		_notice("Сохранено" if save_game() else "Сохранение недоступно")
	elif key in [KEY_TAB, KEY_ESCAPE] and is_instance_valid(home._debug_editor):
		home._toggle_debug_editor()
	elif key == KEY_TAB and system_pause.mode == SystemPause.STASIS and system_pause.freed:
		home._toggle_debug_editor()
	else:
		return
	get_viewport().set_input_as_handled()


func _simulation_suspended(include_backpack: bool = true) -> bool:
	return get_tree().paused or is_instance_valid(_impostor) or not system_pause.mode.is_empty() \
		or (include_backpack and home.is_inside_backpack())


func queue_world_event(event: Dictionary) -> bool:
	return _interrupted.is_empty() and events.enqueue(event)


func process_event(event: Dictionary) -> void:
	gameplay_event.emit(event)


func _on_parameter_changed(change: Dictionary) -> void:
	_record_confirmable_kill(change)
	_record_death_evasion(change)
	queue_world_event({"type": "PARAMETER_CHANGED", "change": change})


func _on_forest_bank_interacted() -> void:
	if not _away and _interrupted.is_empty() and court_journal.record_forest_interaction():
		_persist_home_history()


func _on_fauna_death_started(identity: String) -> void:
	var subject := home.get_natural_fauna(identity)
	if subject == null:
		return
	var episode_id := court_journal.begin_death_episode(identity)
	if episode_id.is_empty() or not subject.set_death_episode_id(episode_id):
		return
	_persist_home_history()


func _record_death_evasion(change: Dictionary) -> void:
	if change.get("parameter_id") != "alive" or change.get("before") != false \
			or change.get("after") != true or change.get("action") != "SET" or change.get("initiator_id") != Island.ENTITY_ID \
			or change.get("source_id") != "wand:luna":
		return
	var subject := home.get_natural_fauna(str(change.get("entity_id", "")))
	if subject == null or subject.last_revived_death_episode_id.is_empty():
		return
	if court_journal.record_death_evasion(subject.last_revived_death_episode_id):
		court_journal.kills.erase(subject.last_revived_death_episode_id)
		_persist_home_history()


func _record_confirmable_kill(change: Dictionary) -> void:
	# Only explicit Luna-owned lethal commands carry proven causality.
	# ELECTRO is nonlethal, DORMANT temporary, and environmental deaths unproven.
	if change.get("parameter_id") != "alive" or change.get("before") != true \
			or change.get("after") != false or change.get("action") != "SET" \
			or change.get("initiator_id") != Island.ENTITY_ID or change.get("source_id") not in ["wand:luna", "alchemy:mori"]:
		return
	var subject := home.get_natural_fauna(str(change.get("entity_id", "")))
	if subject == null or subject.get_parameter("luna_relation") in ["HOSTILE", "ANGER"]:
		return
	if court_journal.suspect_kill(subject.death_episode_id):
		_persist_home_history()


func _update_kill_records() -> void:
	if _away or not _interrupted.is_empty():
		return
	var changed := false
	for episode: String in court_journal.kills.keys():
		if not court_journal.kills.has(episode) or court_journal.kills[episode]:
			continue
		var subject := home.get_natural_fauna(episode.get_slice(":", 1))
		if subject == null or subject.death_episode_id != episode:
			court_journal.kills.erase(episode)
			changed = true
		elif not subject.is_in_early_revival_window():
			changed = court_journal.confirm_kill(episode) or changed
	if changed:
		_persist_home_history()


func _start_pending_hearing() -> bool:
	if not _profile_valid or journal.encounter_is_active() or _continuity.is_empty() \
			or not home.actor.motion.grounded or home.actor.is_attached() \
			or not home.can_return_traveler(home.actor.position, home.actor.motion.elevation) \
			or not home.actor._is_dry(home.actor.position, home.actor.motion.elevation) \
			or home.forest_dream_active() or home.is_inside_backpack():
		return false
	_update_kill_records()
	var case_id := court_journal.next_case(journal.active_seconds)
	if case_id.is_empty() or not system_pause.begin(SystemPause.COURT, home, home.actor):
		return false
	var previous := court_journal.hearing
	court_journal.hearing = case_id
	if not _persist_home_history():
		court_journal.hearing = previous
		system_pause.finish()
		return false
	var line: String
	match case_id:
		CourtJournal.INDECENCY:
			line = "%d раз. Серьёзно?" % court_journal.count_case(case_id)
		CourtJournal.CRUELTY:
			line = "В Этернии стало заметно тише."
		CourtJournal.EVASION:
			line = "Смерть не предполагает кнопку отмены. Хотя, видимо, предполагает."
	_court_view = CourtPresentation.new(line)
	_court_seconds = HEARING_SECONDS
	add_child(_court_view)
	return true


func _finish_hearing() -> void:
	var before := court_journal.snapshot()
	court_journal.close_hearing(journal.active_seconds)
	var written := _persist_home_history()
	if not written:
		court_journal.restore(before)
	_court_view.queue_free()
	_court_view = null
	system_pause.finish()
	if not written:
		_notice("Луна вернулась. Запись слушания пока недоступна")


func _active_court_effect() -> String:
	return court_journal.active_effect(journal.active_seconds)


func _dismiss_court_effect() -> bool:
	if _active_court_effect().is_empty() or _away or system_pause.mode != SystemPause.EDITOR:
		return false
	var before := court_journal.snapshot()
	court_journal.clear_effect()
	if _persist_home_history():
		return true
	court_journal.restore(before)
	return false


func _has_confirmed_overload(source: Journal) -> bool:
	return source.history.any(func(entry): return entry["overload"])


func _clear_rare_encounter() -> void:
	rare_encounters.clear_active()
	home.clear_rare_presentation()


func _tick_rare_encounters(sample: float = -1.0) -> void:
	var now := journal.active_seconds
	var blocked := _away or not _interrupted.is_empty() or not journal.pending.is_empty() or journal.encounter_is_active() or is_instance_valid(home.administrator)
	if not rare_encounters.active.is_empty():
		if blocked or now >= rare_encounters.active_until or not home.update_rare_presentation(RareDirector.SCENE_SECONDS - (rare_encounters.active_until - now)):
			_clear_rare_encounter()
	if not rare_encounters.window_due(now):
		return
	var confirmed := _has_confirmed_overload(journal)
	var candidate: Dictionary = {} if blocked or not confirmed or now < rare_encounters.cooldown_until else home.rare_candidate()
	var identity: String = candidate.get("id", "")
	var roll := 1.0 if identity.is_empty() else (randf() if sample < 0.0 else sample)
	var appeared := rare_encounters.consider(now, confirmed, journal.instability, identity, roll)
	# Persist the spent window before displaying anything; disk failure is a
	# silent skipped event, never a reason to interrupt normal play.
	if not confirmed or blocked:
		return
	if not _persist_home_history():
		_clear_rare_encounter()
		return
	if appeared:
		home.begin_rare_presentation(identity, candidate["anchor"])


func _has_persistent_history() -> bool:
	return white_discovered or _impostor_seen or journal.serial > 0 or not ecology.episodes.is_empty() or not ecology.help.is_empty() \
		or not ecology.exposures.is_empty() or observations.wakes > 0 or observations.forest_count > 0 \
		or not observations.pending.is_empty() or not observations.delivered.is_empty() \
		or court_journal.death_serial > 0 or not court_journal.death_evasions.is_empty() \
		or court_journal.forest_interactions > 0


func _persist_home_history() -> bool:
	if _away or not _interrupted.is_empty():
		return false
	var checkpoint := home.make_snapshot()
	if not _write_profile(journal, _manual, checkpoint, {}, false):
		return false
	_continuity = checkpoint
	return true


func _reserve_supernova_work() -> bool:
	if _away or _simulation_suspended() or not _interrupted.is_empty() or not mark_safe_state():
		return false
	# Real shared simulation work, not a series of fabricated queue events.
	return events.reserve_work(72.0)


func demonstrate_overload() -> bool:
	if _away or _simulation_suspended() or not _interrupted.is_empty():
		return false
	mark_safe_state()
	for index in EventBus.MAX_QUEUE + 1:
		queue_world_event({"type": "DEV_OVERLOAD_PROBE", "index": index})
	return not _interrupted.is_empty()


func _on_overflow(reason: String) -> void:
	report_system_incident(reason, reason == "Queue capacity exceeded")


func mark_safe_state() -> bool:
	if _away or not _interrupted.is_empty() or not is_instance_valid(home.actor) or home.is_inside_backpack() or home.sky_portal_active():
		return false
	var body := home.actor
	if not body.motion.grounded or body.is_attached() \
			or not body.motion._has_support(body.position, body.motion.elevation, home._decks, true) \
			or not body.fits_walls_at(body.position, body.motion.elevation, body.foot_radius()):
		return false
	return recovery.capture(home.make_snapshot(), _is_home_snapshot)


func report_system_incident(reason: String, overload: bool = false) -> bool:
	if _away or _simulation_suspended() or not _interrupted.is_empty() \
			or not recovery.has_checkpoint() or not recovery.report(reason):
		return false
	var checkpoint := recovery.snapshot_for_recovery()
	var candidate := _copy_journal()
	_recovery_only = not candidate.accept(recovery.reason, overload) \
		or not _write_profile(candidate, _manual, _continuity, checkpoint, false)
	if not _recovery_only:
		journal = candidate
	_interrupted = checkpoint
	_begin_recovery()
	return true


func _begin_recovery() -> void:
	_clear_rare_encounter()
	events.clear_pending()
	home.ancient_console.close()
	home.hide_administrator()
	home.close_recovery_overlays()
	var local_from_screen := home.get_global_transform_with_canvas().affine_inverse()
	_recovery_scene = home._phase_scene(home.actor.position)
	system_pause.begin(SystemPause.RECOVERY, home, home.actor)
	_recovery_view.begin(home, local_from_screen * Vector2(28, 152), not _recovery_only)


func _finish_recovery(escaped: bool = false) -> void:
	# A failed incident write deliberately has no durable interrupted envelope.
	# The in-memory checkpoint still has to restore and release the world.
	if _interrupted.is_empty() and not _recovery_only:
		return
	if recovery.pending and not recovery.recover(_apply_home_snapshot):
		_abort_display("Снимок восстановления недоступен")
		return
	if _recovery_only:
		_recovery_only = false
		_interrupted = {}
		_abort_display("Симуляция восстановлена. Запись инцидента недоступна")
		mark_safe_state()
		return
	system_pause.finish()
	var action: String = Journal.NONE if escaped else journal.pending["action"]
	var candidate := _copy_journal()
	candidate.acknowledge(Time.get_unix_time_from_system(), escaped)
	var checkpoint := home.make_snapshot()
	_overlay_wand_mode(checkpoint, candidate)
	var travel := escaped or action == Journal.REMOVE_LUNA
	var entry := OuterRoutes.OVERLOAD_ENTRY if escaped else OuterRoutes.BLACK_VOID
	if travel and not _activate_guest(entry):
		_abort_display("Точка прибытия недоступна")
		return
	var guest := outer.make_snapshot() if escaped else {}
	if not _write_profile(candidate, _manual, checkpoint, {}, travel, guest):
		if travel:
			_reactivate_home(checkpoint)
		_abort_display("Восстановление не записалось")
		return
	journal = candidate
	_continuity = checkpoint
	_interrupted = {}
	_away = travel
	_guest_save = guest
	if not journal.wand_mode.is_empty():
		home.access.set_wand_mode(journal.wand_mode)
	_recovery_view.end()
	if escaped:
		return
	if not travel:
		mark_safe_state()
	match action:
		Journal.RESET_WAND:
			_notice("Администратор · Возможности палочки сброшены")
		Journal.REMOVE_LUNA:
			_notice("Администратор · Луна перемещена")
		Journal.PARLEY, Journal.STARE, Journal.STASIS:
			pass
		_:
			_notice("Симуляция восстановлена")
	_present_encounter(action in [Journal.PARLEY, Journal.STARE, Journal.STASIS])
	if not action.is_empty():
		intervention_applied.emit(action)


func _abort_display(message: String) -> void:
	_recovery_view.end()
	system_pause.finish()
	_notice(message)


func _on_ancient_command(command: String, argument: String) -> void:
	var console := home.ancient_console
	var succeeded := false
	if not _away and not _simulation_suspended() and _interrupted.is_empty() and home.at_ancient_console():
		match command:
			"TELEPORT":
				if argument == OuterRoutes.WHITE_ADDRESS:
					succeeded = white_discovered and _visit_white_void()
				else:
					succeeded = home.teleport_known_location(argument)
					if succeeded:
						mark_safe_state()
			"TIME_OF_DAY":
				var clock := home.world_clock
				var minute: int = {
					"MORNING": clock.MORNING_MINUTE, "DAY": clock.START_MINUTE,
					"EVENING": clock.EVENING_MINUTE, "NIGHT": clock.NIGHT_MINUTE,
				}.get(argument, -1)
				succeeded = clock.set_time_of_day(minute)
			"SPAWN":
				succeeded = home.spawn_console_species(argument)
			"GAME_MODE":
				succeeded = home.set_game_mode(argument)
	if succeeded:
		console.close()
	else:
		if not console.is_open():
			console.open()
		console.reject()


func _start_desktop_visit() -> bool:
	if _away or _simulation_suspended() or not _interrupted.is_empty() or home.game_mode != "WINDOWED" or home.game_frame_solid or not home._frame_crossing or not home._frame_edit_allowed():
		return false
	var checkpoint := home.make_snapshot()
	if not _activate_guest(OuterRoutes.DESKTOP):
		return false
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, checkpoint, {}, true, guest):
		_reactivate_home(checkpoint)
		return false
	_continuity = checkpoint
	_guest_save = guest
	_away = true
	return true


func _discover_white_from_desktop() -> bool:
	if not _away or _simulation_suspended() or not is_instance_valid(outer) or outer.hosted_entry != OuterRoutes.DESKTOP or outer.current_address != OuterRoutes.DESKTOP or not outer._desktop_crossing or not outer.at_desktop_exit():
		return false
	var before := outer.make_snapshot()
	var known := white_discovered
	if not outer._move_to_address(OuterRoutes.WHITE_ADDRESS):
		return false
	outer.hosted_entry = OuterRoutes.WHITE_ADDRESS
	white_discovered = true
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, _continuity, {}, true, guest):
		white_discovered = known
		outer.hosted_entry = OuterRoutes.DESKTOP
		outer.apply_snapshot(before)
		return false
	_guest_save = guest
	if not known:
		outer.begin_first_white_intro()
	return true


func _visit_white_void(saved_guest: Dictionary = {}) -> bool:
	if not white_discovered and saved_guest.is_empty():
		return false
	if not home.can_return_traveler(home.actor.position, home.actor.motion.elevation):
		return false
	var checkpoint := home.make_snapshot()
	if not _activate_guest(OuterRoutes.WHITE_ADDRESS):
		return false
	# Eligibility is captured on console arrival, never by merging during that visit.
	outer.pixel_repeat = saved_guest.is_empty() and meta.merged and not meta.pixel_seen
	if not saved_guest.is_empty() and not outer.apply_snapshot(saved_guest):
		_reactivate_home(checkpoint)
		return false
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, checkpoint, {}, true, guest):
		_reactivate_home(checkpoint)
		return false
	_continuity = checkpoint
	_guest_save = guest
	_away = true
	return true


func _start_public_ride(destination: String) -> bool:
	if _away or _simulation_suspended() or not _interrupted.is_empty() or destination != home._city_station_destination():
		return false
	var source := home.make_snapshot()
	var entry := OuterRoutes.MEADOWS if destination == Island.City.CITY_ID else OuterRoutes.LUMA
	if not _activate_guest(entry):
		return false
	if not outer.start_hosted_public_ride():
		_reactivate_home(source)
		return false
	return _commit_travel_entry(source)


func _start_musical_buffer() -> bool:
	if _away or _simulation_suspended() or not _interrupted.is_empty() 			or not home.can_return_traveler(home.actor.position, home.actor.motion.elevation):
		return false
	var source := home.make_snapshot()
	return _activate_guest(OuterRoutes.BUFFER) and _commit_travel_entry(source)


func _commit_travel_entry(source: Dictionary) -> bool:
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, source, {}, true, guest):
		_reactivate_home(source)
		return false
	_continuity = source
	_guest_save = guest
	_away = true
	return true


func _start_backdrop_void() -> bool:
	var route := home.backdrop_route
	if _away or _simulation_suspended() or not _interrupted.is_empty() or route == null or not route.ready_for_void(home.actor):
		return false
	var point: Vector2 = route.source_point
	if not home._ordinary_arrival_is_safe(route.source_address, point):
		return false
	# Preserve the current world and actor record; only the return transform
	# comes from the interior doorway, not a stale whole-world snapshot.
	var source := home.make_snapshot()
	for entry in source["entities"]:
		if entry["id"] == Island.ENTITY_ID:
			entry["position"] = [point.x, point.y]
			entry["location_id"] = route.source_address
			entry["motion"] = {"elevation": 0.0, "vertical_speed": 0.0, "grounded": true, "anchor": [point.x, point.y, 0.0]}
			break
	if not route.consume(home.actor) or not _activate_guest(OuterRoutes.BACKDROP_ENTRY):
		return false
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, source, {}, true, guest):
		_reactivate_home(source)
		return false
	_continuity = source
	_guest_save = guest
	_away = true
	return true


func _start_ghost_ride() -> bool:
	if _away or _simulation_suspended() or not _interrupted.is_empty() or not home._ghost_action():
		return false
	var source := home.make_snapshot()
	if not _activate_guest(OuterRoutes.GHOST_ENTRY):
		return false
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, source, {}, true, guest):
		_reactivate_home(source)
		return false
	_continuity = source
	_guest_save = guest
	_away = true
	home.ghost_offer = ""
	return true


func _finish_public_ride(destination: String) -> bool:
	if not _away or not is_instance_valid(outer) or outer.hosted_entry not in SAVABLE_ROUTE_ENTRIES \
			or outer.hosted_entry == OuterRoutes.DESKTOP:
		return false
	if destination not in [OuterRoutes.LUMA, OuterRoutes.MEADOWS, OuterRoutes.EDGE]:
		return false
	if outer.hosted_entry == OuterRoutes.BUFFER and destination != OuterRoutes.EDGE:
		return false
	if outer.hosted_entry in [OuterRoutes.GHOST_ENTRY, OuterRoutes.BACKDROP_ENTRY] and destination != OuterRoutes.LUMA:
		return false
	var address := Island.Edge.ID if destination == OuterRoutes.EDGE else (Island.City.CITY_ID if destination == OuterRoutes.LUMA else Island.Meadows.LOCATION_ID)
	var arrivals: Array[Vector2] = []
	if destination == OuterRoutes.EDGE:
		arrivals.append(Island.Edge.FALL_ENTRY)
		arrivals.append(Island.Edge.ENTRY)
	elif destination == OuterRoutes.LUMA:
		arrivals.append(Island.City.ARRIVAL)
		arrivals.append(Vector2(4590, 410))
	else:
		arrivals.append(Island.City.MEADOWS_STATION + Vector2(0, 28))
		arrivals.append(Vector2(1900, 600))
	var arrival := Vector2.INF
	for point in arrivals:
		if home._ordinary_arrival_is_safe(address, point):
			arrival = point
			break
	if not arrival.is_finite():
		return _return_to_home()
	var first_escape := outer.hosted_entry == OuterRoutes.VORTEX_ESCAPE_ENTRY and not _impostor_seen
	_reactivate_home(_continuity)
	var origin := home.actor.position
	var origin_height := home.actor.motion.elevation
	home._move_home_travelers(arrival, address)
	var checkpoint := home.make_snapshot()
	_continuity = checkpoint
	_away = false
	_guest_save = {}
	mark_safe_state()
	if first_escape:
		_impostor_seen = true
	if not _write_profile(journal, _manual, checkpoint, {}, false):
		if first_escape:
			_impostor_seen = false
		_notice("Луна прибыла. Запись точки пока недоступна")
	elif first_escape:
		_stage_vortex_impostor(origin, origin_height, arrival, address)
	return true


func _stage_vortex_impostor(origin: Vector2, height: float, arrival: Vector2, address: String) -> void:
	# The profile already points to the safe destination. The staged controls
	# can be interrupted at any frame without saving a duplicate traveler.
	home._move_home_travelers(origin, home._entity_location(origin), height)
	home.process_mode = Node.PROCESS_MODE_DISABLED
	_impostor = VortexImpostor.new()
	add_child(_impostor)
	_impostor.ended.connect(_finish_vortex_impostor.bind(arrival, address), CONNECT_ONE_SHOT)
	_impostor.stage(home, origin, height)


func _finish_vortex_impostor(arrival: Vector2, address: String) -> void:
	home.actor.show()
	home.process_mode = Node.PROCESS_MODE_PAUSABLE
	home._camera.make_current()
	home._move_home_travelers(arrival, address)
	_impostor.queue_free()
	_impostor = null
	mark_safe_state()


func _start_vortex_visit(seconds: float) -> bool:
	var actor := home.actor
	if _away or _simulation_suspended() or not _interrupted.is_empty() or not actor.motion.grounded \
			or actor.is_attached() or actor.has_passenger() or not actor._is_dry(actor.position, actor.motion.elevation) \
			or not home.can_return_traveler(actor.position, actor.motion.elevation):
		return false
	var checkpoint := home.make_snapshot()
	if not _activate_guest(OuterRoutes.VORTEX_ENTRY, seconds):
		return false
	# Transient vortex has no entry write. Commit its local departure now.
	_publish_guest_well(checkpoint, _guest_well_state(checkpoint))
	_continuity = checkpoint
	_away = true
	_guest_save = {}
	return true


func _retain_vortex_visit() -> bool:
	if not _away or outer.hosted_entry != OuterRoutes.VORTEX_ENTRY or not outer.on_vortex_island():
		return false
	outer.hosted_entry = OuterRoutes.VORTEX_ESCAPE_ENTRY
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, _continuity, {}, true, guest):
		outer.hosted_entry = OuterRoutes.VORTEX_ENTRY
		return false
	_guest_save = guest
	return true


func _take_vortex_door() -> bool:
	if not _away or outer.hosted_entry != OuterRoutes.VORTEX_ESCAPE_ENTRY or outer.vortex_seconds > 0.0 or not outer.at_vortex_door():
		return false
	return _finish_public_ride(OuterRoutes.LUMA)


func _activate_guest(address: String, vortex_seconds: float = 0.0) -> bool:
	var guest: OuterRoutes = OUTER.instantiate()
	guest.position = GUEST_OFFSET
	guest.process_mode = Node.PROCESS_MODE_PAUSABLE
	guest.hosted_entry = address
	guest.vortex_seconds = vortex_seconds
	guest.return_to_host = _return_to_home
	guest.meta = meta
	guest.meta_commit = _commit_meta_event
	guest.prism_on = func(): return home.social.prism_owned and home.prism_active and home.crystal_observer.luna_eyes_open
	guest.prism_toggle = home.toggle_prism
	if address == OuterRoutes.DESKTOP:
		guest.desktop_exit = _discover_white_from_desktop
	if address == OuterRoutes.VORTEX_ENTRY:
		guest.vortex_landed = _retain_vortex_visit
	if address in [OuterRoutes.VORTEX_ENTRY, OuterRoutes.VORTEX_ESCAPE_ENTRY]:
		guest.vortex_door_used = _take_vortex_door
	elif address in SAVABLE_ROUTE_ENTRIES and address != OuterRoutes.DESKTOP:
		guest.public_arrival = _finish_public_ride
	add_child(guest)
	var player := home.actor as Island.EntityBody
	if not guest.mount_host_traveler(player, home.access, home.world_clock):
		guest.free()
		return false
	player.step_obstacle = null
	player.secondary_step_obstacle = null
	_clear_rare_encounter()
	home.set_home_active(false)
	var camera := Camera2D.new()
	camera.position = Vector2(640, 400)
	guest.add_child(camera)
	camera.make_current()
	outer = guest
	return true


func _choose_meta_wallpaper(enabled: bool) -> bool:
	if _away or not _profile_valid or not meta.wallpaper_available(): return false
	var before := meta.snapshot()
	if not meta.select_wallpaper(enabled): return false
	if not _write_profile(journal, _manual, _continuity, {}, false):
		meta.restore(before)
		return false
	return true


func _commit_meta_event(event: String) -> bool:
	if not _away or not white_discovered or _simulation_suspended() or not is_instance_valid(outer) \
			or outer.current_address != OuterRoutes.WHITE_ADDRESS or not outer.at_meta_encounter():
		return false
	if not outer.can_commit_meta(event):
		return false
	var before := meta.snapshot()
	if not meta.advance(event):
		return false
	var guest := outer.make_snapshot()
	if not _write_profile(journal, _manual, _continuity, {}, true, guest):
		meta.restore(before)
		return false
	_guest_save = guest
	return true


func _return_to_home() -> bool:
	if not _away or not is_instance_valid(outer):
		return false
	_reactivate_home(_continuity)
	var checkpoint := home.make_snapshot()
	_continuity = checkpoint
	_away = false
	_guest_save = {}
	mark_safe_state()
	if not _write_profile(journal, _manual, checkpoint, {}, false):
		_notice("Луна вернулась. Запись точки пока недоступна")
	return true


func _reactivate_home(checkpoint: Dictionary) -> void:
	for entity in checkpoint["entities"]:
		if entity["id"] != Island.ENTITY_ID:
			continue
		var point := Vector2(entity["position"][0], entity["position"][1])
		var height := float(entity["motion"]["elevation"])
		if outer.hosted_entry in [OuterRoutes.WHITE_ADDRESS, OuterRoutes.DESKTOP, OuterRoutes.BACKDROP_ENTRY, OuterRoutes.BUFFER, OuterRoutes.VORTEX_ENTRY, OuterRoutes.VORTEX_ESCAPE_ENTRY, OuterRoutes.OVERLOAD_ENTRY] and not home.can_return_traveler(point, height):
			point = Island.AncientConsole.RETURN_POINT
			height = 0.0
			if not home.can_return_traveler(point, height):
				point = Island.SPAWN
		home.return_traveler(point, height)
		break
	outer.hide()
	outer.get_node("Interface").hide()
	outer.process_mode = Node.PROCESS_MODE_DISABLED
	outer.queue_free()
	outer = null


func apply_local_rollback(checkpoint: Dictionary) -> bool:
	if _away or not _interrupted.is_empty() or _simulation_suspended(false):
		return false
	var current_deaths: Array[String] = []
	for episode: String in court_journal.kills:
		var subject := home.get_natural_fauna(episode.get_slice(":", 1))
		if subject != null and subject.death_episode_id == episode:
			current_deaths.append(episode)
	if not _apply_home_snapshot(checkpoint):
		return false
	for episode in current_deaths:
		var subject := home.get_natural_fauna(episode.get_slice(":", 1))
		if subject == null or subject.death_episode_id != episode:
			court_journal.kills.erase(episode)
	if current_deaths.any(func(episode): return not court_journal.kills.has(episode)):
		_persist_home_history()
	mark_safe_state()
	if journal.encounter_is_active():
		_present_encounter()
	return true


func save_game() -> bool:
	if not _away and (home.phantom_active() or home.sky_portal_active()):
		return false
	if not _interrupted.is_empty() or is_instance_valid(_impostor) or is_instance_valid(_court_view):
		return false
	var checkpoint := _continuity.duplicate(true) if _away else home.make_snapshot()
	checkpoint["world_clock"] = home.world_clock.snapshot()
	checkpoint["prism_active"] = home.prism_active
	var guest := outer.make_snapshot() if _away else {}
	var manual := checkpoint
	if _away and outer.hosted_entry == OuterRoutes.WHITE_ADDRESS:
		manual = checkpoint.duplicate(true)
		manual["white_visit"] = guest
	elif _away and outer.hosted_entry in SAVABLE_ROUTE_ENTRIES:
		manual = checkpoint.duplicate(true)
		manual["public_visit"] = {"entry": outer.hosted_entry, "guest": guest}
	if not _write_profile(journal, manual, checkpoint, {}, _away, guest):
		return false
	_guest_save = guest
	_manual = manual
	_continuity = checkpoint
	mark_safe_state()
	return true


func load_game() -> bool:
	if not _away and home.phantom_active():
		return false
	if _simulation_suspended(false):
		return false
	if _away:
		if outer.hosted_entry == OuterRoutes.VORTEX_ENTRY:
			return _return_to_home()
		return not _guest_save.is_empty() and outer.apply_snapshot(_guest_save)
	if not _interrupted.is_empty():
		_begin_recovery()
		return true
	var checkpoint := _manual if not _manual.is_empty() else _store.read_snapshot(Island.SAVE_PATH)
	if checkpoint.has("white_visit"):
		return _load_saved_white_visit(checkpoint)
	if checkpoint.has("public_visit"):
		return _load_saved_public_visit(checkpoint)
	if not apply_local_rollback(checkpoint):
		return false
	return true


func _load_saved_public_visit(checkpoint: Dictionary) -> bool:
	var visit: Variant = checkpoint.get("public_visit")
	if not visit is Dictionary or visit.get("entry") not in SAVABLE_ROUTE_ENTRIES \
			or not visit.get("guest") is Dictionary or visit["guest"].is_empty():
		return false
	var previous := home.make_snapshot()
	if not _apply_home_snapshot(checkpoint):
		return false
	var source := home.make_snapshot()
	if not _activate_guest(visit["entry"]):
		_apply_home_snapshot(previous)
		return false
	if not outer.apply_snapshot(visit["guest"]) or not _write_profile(journal, _manual, source, {}, true, visit["guest"]):
		_reactivate_home(source)
		_apply_home_snapshot(previous)
		mark_safe_state()
		return false
	_continuity = source
	_guest_save = visit["guest"]
	_away = true
	return true


func _load_saved_white_visit(checkpoint: Dictionary) -> bool:
	var guest: Variant = checkpoint["white_visit"]
	if not guest is Dictionary or guest.is_empty():
		return false
	var previous := home.make_snapshot()
	if not _apply_home_snapshot(checkpoint):
		return false
	if not _visit_white_void(guest):
		_apply_home_snapshot(previous)
		mark_safe_state()
		return false
	return true


func _commit_wand_mode(mode: String) -> bool:
	if _away or not _interrupted.is_empty():
		return false
	if journal.wand_mode.is_empty():
		return true
	var candidate := _copy_journal()
	candidate.wand_mode = mode
	var checkpoint := home.make_snapshot()
	_overlay_wand_mode(checkpoint, candidate)
	if not _write_profile(candidate, _manual, checkpoint, {}, false):
		return false
	journal = candidate
	_continuity = checkpoint
	return true


func _apply_home_snapshot(checkpoint: Dictionary) -> bool:
	var data := checkpoint.duplicate(true)
	_overlay_wand_mode(data, journal)
	if not home.apply_snapshot(data):
		return false
	observations.clear_transient_observation()
	_clear_rare_encounter()
	return true


func _overlay_wand_mode(checkpoint: Dictionary, source: Journal) -> void:
	if not source.wand_mode.is_empty() and checkpoint.get("island") is Dictionary \
			and checkpoint["island"].get("access") is Dictionary:
		checkpoint["island"]["access"]["wand_mode"] = source.wand_mode


func _restore_profile(profile: Dictionary) -> bool:
	var candidate := Journal.new()
	var discovered: Variant = profile.get("white_discovered", false)
	var next_impostor: Variant = profile.get("vortex_impostor_seen", false)
	var next_meta := MetaMemory.new()
	if not discovered is bool or not next_impostor is bool or not next_meta.restore(profile.get("meta", {})) or (next_meta.merged and not discovered):
		return false
	if profile.get("kind") != PROFILE_KIND or not candidate.restore(profile.get("journal")) \
			or not profile.get("state") is Dictionary or not profile.get("manual") is Dictionary \
			or not profile.get("interrupted") is Dictionary or not profile.get("away") is bool:
		return false
	var candidate_rare := RareDirector.new()
	if not candidate_rare.restore(profile.get("rare_encounters", {}), candidate.active_seconds, _has_confirmed_overload(candidate)):
		return false
	var candidate_ecology := Ecology.new()
	if not candidate_ecology.restore(profile.get("ecology", {}), candidate.active_seconds):
		return false
	var candidate_observations := Observations.new()
	if not candidate_observations.restore(profile.get("observations", {})):
		return false
	var candidate_court := CourtJournal.new()
	var courts: Variant = profile.get("courts", {"death_serial": 0, "death_evasions": []})
	if not candidate_court.restore(courts):
		return false
	# Older JSON saves rounded independent clock values; accept only a
	# sub-frame tolerance at relative deadline bounds.
	if candidate_court.effect_until > candidate.active_seconds + CourtJournal.EFFECT_SECONDS + 0.01 \
			or candidate_court.next_hearing_at > candidate.active_seconds + CourtJournal.HEARING_INTERVAL + 0.01 \
			or candidate_court.frost_ready_at > candidate.active_seconds + Island.Meadows.ICE_SECONDS * 1.1 + 0.01:
		return false
	if not courts.has("forest_interactions"):
		candidate_court.forest_interactions = candidate_observations.forest_count
		candidate_court.forest_case_adjudicated = candidate_observations.delivered.has(Observations.FOREST)
	var interrupted: Dictionary = profile["interrupted"]
	var continuity: Dictionary = profile["state"]
	var away: bool = profile["away"]
	var guest_entry: Variant = profile.get("guest_entry", OuterRoutes.BLACK_VOID if away else "")
	if interrupted.is_empty() != candidate.pending.is_empty() \
			or (away and (not interrupted.is_empty() or continuity.is_empty() \
				or (guest_entry not in SAVABLE_ROUTE_ENTRIES and guest_entry not in [OuterRoutes.BLACK_VOID, OuterRoutes.WHITE_ADDRESS, OuterRoutes.OVERLOAD_ENTRY]))) \
			or (guest_entry == OuterRoutes.BLACK_VOID and candidate.applied != 2) \
			or (guest_entry == OuterRoutes.OVERLOAD_ENTRY and (candidate.history.is_empty() \
				or not candidate.history.back().get("escaped", false))) \
			or (not away and guest_entry != ""):
		return false
	var guest_save: Variant = profile.get("guest", {})
	if not guest_save is Dictionary or (not profile["away"] and not guest_save.is_empty()):
		return false
	var source := interrupted if not interrupted.is_empty() else continuity
	var checkpoint := source.duplicate(true)
	_overlay_wand_mode(checkpoint, candidate)
	if not source.is_empty() and (not _is_home_snapshot(checkpoint) or not home.apply_snapshot(checkpoint)):
		return false
	# Home has already validated and migrated the selected snapshot. Keep its
	# canonical state for hosted returns and recovery, rather than restoring
	# the stale coordinates or addresses from the pre-migration envelope.
	# The independent manual rollback remains untouched until it is loaded.
	if not source.is_empty():
		checkpoint = home.make_snapshot()
	_manual = profile["manual"]
	_continuity = checkpoint if interrupted.is_empty() and not source.is_empty() else continuity
	_interrupted = checkpoint if not interrupted.is_empty() else interrupted
	_away = profile["away"]
	white_discovered = discovered
	_impostor_seen = next_impostor
	meta = next_meta
	home.yuki_wallpaper_memory = meta
	journal = candidate
	rare_encounters = candidate_rare
	home.clear_rare_presentation()
	ecology = candidate_ecology
	observations = candidate_observations
	court_journal = candidate_court
	if _away:
		if not _activate_guest(guest_entry):
			return false
		# Older guest envelopes may still contain an active meadow role.
		_publish_guest_well(_continuity, _guest_well_state(_continuity))
		if not guest_save.is_empty():
			if outer.apply_snapshot(guest_save):
				_guest_save = guest_save
			else:
				if guest_entry in SAVABLE_ROUTE_ENTRIES:
					return _return_to_home()
				_notice("Восстановлена безопасная точка прибытия")
		elif guest_entry in SAVABLE_ROUTE_ENTRIES:
			return _return_to_home()
		return true
	if not _interrupted.is_empty():
		if not recovery.capture(checkpoint, _is_home_snapshot) or not recovery.report(journal.pending["reason"]):
			return false
		_begin_recovery()
	return true


func _present_encounter(announce: bool = true) -> void:
	if _away or not journal.encounter_is_active():
		return
	home.show_administrator(_commit_mercy)
	match journal.encounter:
		Journal.PARLEY:
			if announce:
				_notice("Администратор · Пожалуйста, не доводи систему до перезапуска.")
		Journal.STARE:
			if announce:
				_notice("")
		Journal.STASIS:
			var remaining := clampf(journal.stasis_deadline - Time.get_unix_time_from_system(), 0.0, Journal.STASIS_SECONDS)
			if remaining > 0.0:
				system_pause.begin(SystemPause.STASIS, home, home.actor, remaining)
				_notice("Стазис")
			elif journal.stasis_deadline > 0.0:
				_clear_stasis()


func _on_pause_ended(mode: String) -> void:
	if mode != SystemPause.STASIS or journal.stasis_deadline <= 0.0:
		return
	_clear_stasis()
	_notice("Стазис снят")
	if is_instance_valid(home._debug_editor):
		system_pause.begin(SystemPause.EDITOR, home, home.actor)


func _clear_stasis() -> void:
	journal.stasis_deadline = 0.0
	var checkpoint := home.make_snapshot()
	if _write_profile(journal, _manual, checkpoint, {}, _away, _guest_save):
		_continuity = checkpoint


func _commit_mercy(target: Island.Administrator) -> bool:
	if target != home.administrator or _away or not _interrupted.is_empty() \
			or (system_pause.mode == SystemPause.STASIS and not system_pause.freed) \
			or home.get_wand_editor_tabs(target.entity_id).is_empty():
		return false
	var candidate := _copy_journal()
	if not candidate.surrender():
		return false
	var checkpoint := home.make_snapshot()
	if not _write_profile(candidate, _manual, checkpoint, {}, false):
		return false
	journal = candidate
	_continuity = checkpoint
	call_deferred("_finish_mercy")
	return true


func _finish_mercy() -> void:
	if is_instance_valid(home._debug_editor):
		home._toggle_debug_editor()
	if system_pause.mode == SystemPause.STASIS:
		system_pause.finish()
	home.hide_administrator()
	_notice("Администратор · Сдаюсь. Ты победила.")


func _on_frost_cast(base_seconds: float) -> void:
	var overload_cooldown := journal.record_frost_cast(base_seconds)
	if _active_court_effect() == CourtJournal.INDECENCY:
		court_journal.frost_ready_at = journal.active_seconds + base_seconds * 1.1
		_persist_home_history()
	elif overload_cooldown:
		_persist_home_history()


func _allow_frost() -> bool:
	return journal.allow_frost() and (_active_court_effect() != CourtJournal.INDECENCY \
		or journal.active_seconds >= court_journal.frost_ready_at)


func _restriction_label() -> String:
	var seconds := ceili(journal.restriction_remaining())
	if seconds <= 0:
		return ""
	return "  ·  Ограничение магии %d:%02d" % [floori(seconds / 60.0), seconds % 60]


# Only an active local well role needs normalization. Keep the rest of the
# home checkpoint and the independent F9 checkpoint untouched.
func _guest_well_state(checkpoint: Dictionary) -> Dictionary:
	var raw: Variant = checkpoint.get("meadow_well", null)
	if home.meadow_well == null or not raw is Dictionary or raw.get("stage") not in ["open", "replay"]:
		return {}
	return MeadowWell.guest_departure(raw)


func _publish_guest_well(checkpoint: Dictionary, departure: Dictionary) -> void:
	if departure.is_empty():
		return
	checkpoint["meadow_well"] = departure
	home.meadow_well.restore(departure)


func _write_profile(current: Journal, manual: Dictionary, state: Dictionary, interrupted: Dictionary,
		away: bool, guest: Dictionary = {}) -> bool:
	var departure := _guest_well_state(state) if away else {}
	var durable_state := state
	if not departure.is_empty():
		durable_state = state.duplicate()
		durable_state["meadow_well"] = departure
	if away and is_instance_valid(outer) and outer.hosted_entry == OuterRoutes.VORTEX_ENTRY:
		away = false
		guest = {}
	var written := _profile_valid and _store.write_snapshot({"format": Store.FORMAT, "kind": PROFILE_KIND,
		"journal": current.snapshot(), "ecology": ecology.snapshot(), "observations": observations.snapshot(), "rare_encounters": rare_encounters.snapshot(),
		"courts": court_journal.snapshot(),
		"manual": manual, "state": durable_state, "white_discovered": white_discovered, "meta": meta.snapshot(),
		"away": away, "interrupted": interrupted, "guest": guest, "vortex_impostor_seen": _impostor_seen,
		"guest_entry": outer.hosted_entry if away else ""}, profile_path)
	if written:
		_publish_guest_well(state, departure)
	return written


func _copy_journal() -> Journal:
	var candidate := Journal.new()
	candidate.restore(journal.snapshot())
	return candidate


func _is_home_snapshot(data: Dictionary) -> bool:
	return data.get("fixture") == Island.ISLAND_ID and data.get("island") is Dictionary \
		and data.get("entities") is Array and not data["entities"].is_empty()


func _notice(message: String) -> void:
	if is_instance_valid(outer):
		outer.get_node("Interface/Feedback").text = message
	else:
		home.get_node("Interface/SaveNotice").text = message
