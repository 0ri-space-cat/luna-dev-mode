extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const FOX := "M_QUIET_FOX_N"
const FIRST_NEIGHBOR := "M_QUIET_TURTLE_N"
const SECOND_NEIGHBOR := "M_QUIET_TURTLE_S"
const IN_MEADOW := Vector2(1640, 663)

var path := "user://luna_disposition_test_%d.json" % OS.get_process_id()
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
	var fox := home.get_natural_fauna(FOX)
	assert(fox.set_parameter("size", 1.3))
	assert(fox.set_parameter("luna_relation", "AFRAID"))
	assert(fox.set_parameter("behavior_mode", "IDLE"))
	assert(await _charm(fox))
	assert(await _rage(fox))
	assert(await _underwater_reaction())
	assert(await _angel())
	assert(await _garden())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Disposition alchemy: physical doses, source follow, changing targets, dry shove, bounded swimming, save and recovery passed")
	quit()


func _charm(fox: Island.Fauna) -> bool:
	_move_luna(IN_MEADOW)
	home._place_friend(fox, IN_MEADOW + Vector2(74, 0), 0.0)
	assert(_fill("Amora", "ALC-R14") and await _throw_to(fox))
	assert(fox.alchemy_disposition.get("mode") == "CHARM")
	assert(fox.alchemy_disposition["source"] == home.actor.entity_id)
	_move_luna(IN_MEADOW + Vector2(0, 67))
	var before := fox.position.distance_to(home.actor.position)
	for frame in 24:
		await physics_frame
	assert(fox.position.distance_to(home.actor.position) < before - 20.0)
	assert(fox.position.y > IN_MEADOW.y + 10.0)
	assert(fox.get_parameter("luna_relation") == "AFRAID")
	assert(home._apply_consumable([{"id": "CLEAR"}], fox) and fox.alchemy_disposition.is_empty())
	return true


func _rage(fox: Island.Fauna) -> bool:
	_move_luna(IN_MEADOW)
	home._place_friend(fox, IN_MEADOW + Vector2(74, 0), 0.0)
	assert(_fill("Odio", "ALC-R15") and await _throw_to(fox))
	assert(fox.alchemy_disposition.get("mode") == "RAGE")
	_move_luna(IN_MEADOW + Vector2(0, 65))
	var first := home.get_natural_fauna(FIRST_NEIGHBOR)
	var second := home.get_natural_fauna(SECOND_NEIGHBOR)
	var health: int = first.get_parameter("health")
	var first_point := fox.position + Vector2(28, 0)
	home._place_friend(first, first_point, 0.0)
	assert(first.set_parameter("behavior_mode", "IDLE"))
	var target := fox._alchemy_social_target()
	assert(target == first, "First rage target %s" % [target.entity_id if target != null else "<none>"])
	for frame in 85:
		await physics_frame
		if first.position.x > first_point.x + 3.0:
			break
	assert(first.position.x > first_point.x + 3.0 and first.get_parameter("health") == health,
		"Fox at %s aiming %s toward %s from %s, disposition %s" % [fox.position, fox.direction,
			first.position, first_point, fox.alchemy_disposition])
	assert(fox.alchemy_disposition["cooldown"] > 0.0)
	var saved: Dictionary = fox.alchemy_disposition.duplicate()
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(FOX)
	first = home.get_natural_fauna(FIRST_NEIGHBOR)
	second = home.get_natural_fauna(SECOND_NEIGHBOR)
	assert(fox.alchemy_disposition["mode"] == "RAGE")
	assert(is_equal_approx(fox.alchemy_disposition["remaining"], saved["remaining"]))
	assert(is_equal_approx(fox.alchemy_disposition["cooldown"], saved["cooldown"]))
	home._place_friend(first, Vector2(1295, 185), 0.0)
	var second_point := fox.position + Vector2(0, 27)
	home._place_friend(second, second_point, 0.0)
	assert(second.set_parameter("behavior_mode", "IDLE"))
	target = fox._alchemy_social_target()
	assert(target == second, "Second rage target %s" % [target.entity_id if target != null else "<none>"])
	for frame in 85:
		await physics_frame
		if second.position.y > second_point.y + 3.0:
			break
	assert(second.position.y > second_point.y + 3.0)
	fox.alchemy_disposition["remaining"] = 0.2
	for frame in 10:
		await physics_frame
	assert(fox.alchemy_disposition.is_empty())
	assert(fox.get_parameter("luna_relation") == "AFRAID" and fox.get_parameter("behavior_mode") == "IDLE")
	return true


func _underwater_reaction() -> bool:
	var swimmer := home.get_natural_fauna("DEV_POOL_FISH_A")
	var neighbor := home.get_natural_fauna("DEV_POOL_FISH_B")
	var point := Vector2(2550, 375)
	home._place_friend(swimmer, point, Island.Lake.BED_HEIGHT)
	home._place_friend(neighbor, point + Vector2(0, 50), Island.Lake.BED_HEIGHT)
	assert(neighbor.set_parameter("ai_enabled", false))
	assert(home._apply_consumable([{"id": "RAGE", "value": 1}], swimmer))
	for frame in 20:
		await physics_frame
	assert(swimmer.position.y > point.y + 5.0 and Island.Lake.POOL.has_point(swimmer.position))
	return true


func _angel() -> bool:
	_move_luna(IN_MEADOW)
	var fox := home.get_natural_fauna(FOX)
	home._place_friend(fox, IN_MEADOW + Vector2(74, 0), 0.0)
	assert(fox.set_parameter("behavior_mode", "IDLE"))
	assert(home.actor.record.set_parameter("health", 75))
	assert(_fill("Eterna", "ALC-R12"))
	var panel := home._alchemy_panel
	panel._select(true, "Lumo")
	panel._select(true, "Amora")
	panel._mix()
	assert(panel._effect == "ALC-R38")
	panel.fill_effect.emit("ALC-R38")
	assert(home.drink_flask())
	assert(home.actor.angel_remaining > 0.0 and home.actor.alchemy_regen_remaining > 0.0)
	assert(home._alchemy_glow.remaining > 0.0)
	var before := fox.position.distance_to(home.actor.position)
	for frame in 24:
		await physics_frame
	assert(fox.sensed_angel() == home.actor and fox.position.distance_to(home.actor.position) < before - 12.0)
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(FOX)
	for frame in 3:
		await physics_frame
	assert(fox.sensed_angel() == home.actor)
	assert(home._apply_consumable([{"id": "CLEAR"}], home.actor))
	assert(fox.sensed_angel() == null and home.actor.alchemy_regen_remaining == 0.0 and home._alchemy_glow.remaining == 0.0)
	assert(fox.get_parameter("luna_relation") == "AFRAID")
	home._place_friend(fox, IN_MEADOW + Vector2(74, 0), 0.0)
	_move_luna(IN_MEADOW)
	var neighbor := home.get_natural_fauna(FIRST_NEIGHBOR)
	home._place_friend(neighbor, IN_MEADOW + Vector2(74, 45), 0.0)
	home._fill_flask("ALC-R38")
	assert(await _throw_to(fox))
	for frame in 3:
		await physics_frame
	assert(fox.consumable_glow_remaining > 0.0 and fox.alchemy_regen_remaining > 0.0)
	assert(neighbor.sensed_angel() == fox and home.actor.angel_remaining == 0.0)
	return true


func _garden() -> bool:
	_move_luna(IN_MEADOW)
	var fox := home.get_natural_fauna(FOX)
	var outside := home.get_natural_fauna(SECOND_NEIGHBOR)
	home._place_friend(fox, IN_MEADOW + Vector2(70, 0), 0.0)
	home._place_friend(outside, Vector2(1295, 185), 0.0)
	assert(fox.record.set_parameter("health", 33) and outside.record.set_parameter("health", 44))
	assert(fox.set_parameter("luna_relation", "HOSTILE") and fox.set_parameter("behavior_mode", "CHASE"))
	assert(home.actor.record.set_parameter("health", 70))
	assert(_fill("Eterna", "ALC-R12"))
	var panel := home._alchemy_panel
	panel._select(true, "Hydro")
	panel._select(true, "Flora")
	panel._mix()
	assert(panel._effect == "ALC-R33")
	panel.fill_effect.emit("ALC-R33")
	assert(await _throw_to(fox))
	assert(fox.garden_calm and fox.alchemy_pauses_pursuit() and not outside.garden_calm)
	assert(game.save_game() and game.load_game())
	fox = home.get_natural_fauna(FOX)
	outside = home.get_natural_fauna(SECOND_NEIGHBOR)
	assert(fox.garden_calm and home.garden.time.remaining > 0.0)
	for frame in 45:
		await physics_frame
	assert(fox.get_parameter("health") > 33 and home.actor.get_parameter("health") > 70)
	assert(outside.get_parameter("health") == 44)
	assert(fox.get_parameter("luna_relation") == "HOSTILE")
	home.garden.time.restore(0.05)
	for frame in 5:
		await physics_frame
	assert(not fox.garden_calm and not fox.alchemy_pauses_pursuit() and home.garden.snapshot().is_empty())
	return true


func _fill(ingredient: String, result: String) -> bool:
	var panel := home._alchemy_panel
	for selected in panel.selected.duplicate():
		panel._select(false, selected)
	panel._select(true, ingredient)
	panel._mix()
	if panel._effect != result or panel._fill.disabled:
		return false
	panel.fill_effect.emit(result)
	return true


func _throw_to(target: Island.Fauna) -> bool:
	if not home._throw_flask(target.position):
		return false
	for frame in 100:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			return true
	return false


func _move_luna(point: Vector2) -> void:
	home._move_home_travelers(point, home._entity_location(point))
