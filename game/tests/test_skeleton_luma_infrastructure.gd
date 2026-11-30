extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const AM = preload("res://scripts/runtime2d/antimemetic_2d.gd")
const Works = preload("res://scripts/skeleton/city_infrastructure_2d.gd")
const Entity = preload("res://scripts/skeleton/entity_body_2d.gd")

var game: Node
var home: Island


func _initialize() -> void:
	call_deferred("_run")


func _body(id: String) -> Entity:
	return home.entities.get_entity(id) as Entity


func _place(point: Vector2, height: float = 0.0) -> void:
	home._move_home_travelers(point, home.City.CITY_ID, height)


func _run() -> void:
	Engine.time_scale = 3.0
	game = Scene.instantiate()
	game.profile_path = "user://luna_works_%d.json" % OS.get_process_id()
	home = game.get_node("Home") as Island
	home.keyboard = false
	root.add_child(game)
	await physics_frame
	var works := home._city_infrastructure
	var fountain := _body(AM.CITY_FOUNTAIN)
	_place(fountain.position + Vector2(0, -32))
	assert(fountain != null and not fountain.visible)
	assert(not home.actor._is_dry(Works.BASIN.get_center(), 0.0))
	assert(home.access.set_wand_mode(home.AccessState.PLAYFUL))
	assert(not home.request_wand_parameter_edit(fountain.entity_id, "AUTONOMY", false))
	home.antimemetic.stage = 1
	assert(home.toggle_lantern() and fountain.visible)
	assert(home.request_wand_parameter_edit(fountain.entity_id, "AUTONOMY", false))
	await physics_frame
	await physics_frame
	assert(home.actor._is_dry(Works.BASIN.get_center(), 0.0))
	assert(home.request_wand_parameter_edit(fountain.entity_id, "AUTONOMY", true))

	var lighter := _body(AM.CITY_LAMPLIGHTER)
	_place(lighter.position + Vector2(0, 30))
	assert(home.request_wand_parameter_edit(lighter.entity_id, "AUTONOMY", false))
	assert(home.world_clock.set_time_of_day(home.WorldClock.NIGHT_MINUTE))
	for frame in 20:
		await physics_frame
	assert(not works._lights[0].enabled)
	assert(home.request_wand_parameter_edit(lighter.entity_id, "AUTONOMY", true))
	for frame in 260:
		if works.lit == Works.LAMPS.size():
			break
		await physics_frame
	assert(works.lit == Works.LAMPS.size() and works._lights.back().enabled)
	assert(game.save_game() and game.load_game() and works._lights.back().enabled)

	assert(await _cleaning())
	assert(await _lift())

	_place(Vector2(5110, 510))
	var legacy: Dictionary = home.make_snapshot()
	legacy["am_layout"] = 2
	legacy.erase("city_lamp_count")
	legacy.erase("city_lift_phase")
	legacy["entities"] = legacy["entities"].filter(func(state):
		return state["id"] not in AM.CITY_WORKERS and not Works.CUPS.has(state["id"]))
	assert(home.apply_snapshot(legacy) and _body(AM.CITY_FOUNTAIN) != null)
	assert(_body(home.City.RAY) != null)
	var path: String = game.profile_path
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Luma: physical fountain, night lamps, real cups, flying carrier and legacy profile")
	quit()


func _cleaning() -> bool:
	var cup := _body("C1_CLEANUP_BLUE")
	var marked: Vector2 = Works.CUPS[cup.entity_id]
	_place(marked + Vector2(0, 24))
	assert(home.interact_with_attachment(cup.entity_id))
	var displaced := Vector2(5130, 488)
	_place(displaced + Vector2(0, -21))
	assert(home.actor.try_place_carried(displaced, 0.0))
	var handled := false
	for frame in 220:
		handled = handled or cup.is_carried_by(_body(AM.CITY_CLEANER_WEST))
		if cup.position.is_equal_approx(marked) and not cup.is_attached():
			return handled
		await physics_frame
	return false


func _lift() -> bool:
	var works := home._city_infrastructure
	var carrier := _body(AM.CITY_LIFT)
	var landing := AM.CITY_LIFT_POINT
	carrier.position = landing
	carrier.motion.reset_on_surface(landing, 0.0)
	works._lift_time = 3.0
	works.sync()
	_place(landing + Vector2(0, 40))
	for frame in 30:
		if home.actor.position.y < landing.y + 13.0:
			break
		home.apply_player_input(Vector2.UP)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert((works._platform["bounds"] as Rect2).has_point(home.actor.position))
	for frame in 160:
		if home.actor.motion.elevation > 25.0:
			break
		await physics_frame
	assert(carrier.motion.elevation > 25.0 and home.actor.motion.elevation > 25.0 and home.actor.motion.grounded)
	assert(game.save_game() and game.load_game())
	assert(home.actor.motion.elevation > 25.0)
	carrier = _body(AM.CITY_LIFT)
	assert(home.request_wand_parameter_edit(carrier.entity_id, "AUTONOMY", false))
	for frame in 160:
		if home.actor.motion.elevation < 1.0:
			break
		await physics_frame
	return home.actor.motion.elevation < 1.0 and carrier.motion.elevation < 1.0 and home.actor.motion.grounded
