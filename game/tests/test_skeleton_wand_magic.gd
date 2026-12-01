extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Magic = preload("res://scripts/skeleton/wand_magic_2d.gd")
var path := "user://luna_wand_magic_test_%d.json" % OS.get_process_id()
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
	assert(home.access.wand_mode == home.AccessState.ORDINARY and home.flask_state == 0)
	var baseline: Dictionary = home.make_snapshot()
	baseline.erase("wand_magic")
	assert(home.apply_snapshot(baseline) and home.wand_magic.selected == 0)
	assert(not home.select_wand_spell(4))
	assert(await _fire())
	assert(home.apply_snapshot(baseline))
	assert(await _ice_and_fire())
	assert(home.apply_snapshot(baseline))
	assert(await _lightning_and_wind())
	assert(home.access.wand_mode == home.AccessState.ORDINARY and home.flask_state == 0)
	assert(game.journal.serial == 0)
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Wand magic: ordinary four slots, shared thermal/electric/wind contacts, mana, saved cooldown and flight, no flask or access upgrade passed")
	quit()


func _fire() -> bool:
	var branch := home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	var origin := branch.position - Vector2(95, 0)
	home._move_home_travelers(origin, home._entity_location(origin))
	assert(home.select_wand_spell(0))
	assert(home.cast_wand_spell(branch.position))
	assert(home.player_mana == 90.0 and home.wand_magic.cooldowns[0] == 1.0)
	assert(not home.cast_wand_spell(branch.position))
	assert(home.select_wand_spell(2) and home.select_wand_spell(0))
	assert(home.wand_magic.cooldowns[0] == 1.0)
	var before := home._wand_shot.snapshot()
	assert(game.save_game() and game.load_game())
	assert(home._wand_shot.snapshot() == before and home.wand_magic.cooldowns[0] == 1.0)
	var invalid: Dictionary = home.make_snapshot()
	invalid["wand_magic"]["cooldowns"][0] = 100.0
	assert(not home.apply_snapshot(invalid) and is_instance_valid(home._wand_shot))
	assert(await _finish_shot())
	branch = home.entities.get_entity(Island.Meadows.PLANK_ID) as Island.EntityBody
	assert(branch.thermal_state.get("mode") == "burn" and not branch.get_parameter("alive"))
	return true


func _ice_and_fire() -> bool:
	var shore := Vector2(1460, 346)
	var water := Island.Meadows.ICE_BOUNDS.get_center()
	home._move_home_travelers(shore, home._entity_location(shore))
	assert(home.select_wand_spell(1) and home.freeze_selected)
	assert(home.cast_wand_spell(water))
	assert(await _finish_shot())
	assert(home.ice_remaining > 0.0 and home._surfaces.has(Island.Meadows.ICE_SURFACE))
	assert(home.select_wand_spell(0) and not home.freeze_selected)
	assert(home.cast_wand_spell(water))
	assert(await _finish_shot())
	assert(home.ice_remaining == 0.0 and not home._surfaces.has(Island.Meadows.ICE_SURFACE))
	return true


func _lightning_and_wind() -> bool:
	var patch := Vector2(370, 470)
	var fox := home.get_natural_fauna("M_QUIET_FOX_N") as Island.EntityBody
	home._move_home_travelers(patch, home._entity_location(patch))
	home._place_friend(fox, patch + Vector2(93, 0), 0.0)
	assert(fox.set_parameter("ai_enabled", false))
	var health: int = fox.get_parameter("health")
	assert(home.select_wand_spell(2) and home.cast_wand_spell(fox.position))
	assert(await _finish_shot())
	assert(fox.get_parameter("health") == health - 8 and fox.electric_charge["armed"])
	var start := fox.position
	assert(home.select_wand_spell(3) and home.cast_wand_spell(start))
	for frame in 8:
		await physics_frame
	assert(fox.position.x > start.x + 1.0)
	var mana := home.player_mana
	assert(home.drop_held_wand())
	assert(not home.cast_wand_spell(start) and home.player_mana == mana)
	assert(home.exchange_nearby_wand())
	home.player_mana = 0.0
	assert(home.select_wand_spell(0) and not home.cast_wand_spell(start))
	return true


func _finish_shot() -> bool:
	for frame in 145:
		await physics_frame
		if not is_instance_valid(home._wand_shot):
			return true
	return false
