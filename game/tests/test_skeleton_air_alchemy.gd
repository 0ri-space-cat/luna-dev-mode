extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Access = preload("res://scripts/runtime2d/access_state_2d.gd")
const Consumable = preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const LIGHT := "M_QUIET_FOX_N"
const HEAVY := "M_QUIET_TURTLE_N"
const BEHIND := "M_QUIET_FOX_S"

var path := "user://luna_air_test_%d.json" % OS.get_process_id()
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
	assert(await _wind())
	assert(await _jet())
	assert(await _glide())
	assert(await _roots_and_magnet())
	assert(await _ghost())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Air alchemy: directional launch, mass and walls, saved jet ascent and shelf landing, passive glide, updraft, roots, magnetic attraction and safe ghost recovery passed")
	quit()


func _mix(recipe: String, elements: Array[String]) -> bool:
	var panel := home._alchemy_panel
	for previous in panel.selected.duplicate():
		panel._select(false, previous)
	for element in elements:
		panel._select(true, element)
	panel._mix()
	if panel._effect != recipe or panel._fill.disabled:
		return false
	panel.fill_effect.emit(recipe)
	return home.flask_effect == recipe


func _wind() -> bool:
	var start := Vector2(365, 470)
	home._move_home_travelers(start, home._entity_location(start))
	home.crystal_observer.facing = Vector2.RIGHT
	var light := _place_animal(LIGHT, Vector2(433, 445), 1.0)
	var heavy := _place_animal(HEAVY, Vector2(433, 496), 5.0)
	var behind := _place_animal(BEHIND, Vector2(303, 470), 1.0)
	assert(_mix("ALC-R04", ["Anemo"]) and home.drink_flask())
	assert(light._impulse_velocity.x > 80.0 and light.motion.vertical_speed == 0.0)
	assert(heavy._impulse_velocity == Vector2.ZERO and behind._impulse_velocity == Vector2.ZERO)
	for frame in 8:
		await physics_frame
	assert(light.position.x > 443.0 and heavy.position == Vector2(433, 496))
	assert(not Island.EntityBody.segment_clears_walls(Vector3(708, 375, 12), Vector3(708, 312, 12), home._walls))

	# A saved thrown dose follows the direction of its throw when it hits.
	home.crystal_observer.facing = Vector2.LEFT
	light = _place_animal(LIGHT, Vector2(467, 470), 1.0)
	assert(home._throw_flask(light.position) and game.save_game() and game.load_game())
	light = home.get_natural_fauna(LIGHT)
	for frame in 145:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(not is_instance_valid(home._flask_portion) and light._impulse_velocity.x > 80.0)
	return true


func _jet() -> bool:
	var start := Vector2(1970, 1840)
	home._move_home_travelers(start, Island.Mountain.SKY, 18.0)
	var luna := home.actor as Island.EntityBody
	assert(_mix("ALC-R24", ["Pyro", "Anemo"]) and home.drink_flask())
	assert(luna.jet_remaining == 12.0 and luna.has_potion_flight())
	assert(luna.record.get_component("ABILITY_SET").is_empty())
	luna.thrust_requested = true
	for frame in 55:
		await physics_frame
		if luna.motion.elevation > 56.0:
			break
	assert(luna.motion.elevation > 56.0)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(luna.has_potion_flight() and luna.jet_remaining > 10.0 and luna.motion.elevation > 56.0)
	home.apply_player_input(Vector2.RIGHT)
	for frame in 24:
		await physics_frame
		if luna.position.x >= 2030.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(luna.position.x >= 2018.0)
	assert(await _land_on(48.0) and luna.recoveries == 0)
	assert(_mix("ALC-R34", ["Pyro", "Anemo", "Tempo"]) and home.drink_flask())
	assert(luna.jet_remaining == 30.0)
	assert(home._apply_alchemy("ALC-R09") and not luna.can_fly())
	return true


func _glide() -> bool:
	var start := Vector2(2020, 1848)
	home._move_home_travelers(start, Island.Mountain.SKY, 48.0)
	var luna := home.actor as Island.EntityBody
	assert(_mix("ALC-R25", ["Anemo", "Cosmo"]) and home.drink_flask())
	assert(luna.glide_remaining == 14.0 and not luna.can_fly())
	assert(luna.get_parameter("gravity_scale") == 1.0)
	assert(await _land_on(48.0))

	# Parenie slows descent when walking from the real H4 shelf.
	luna.thrust_requested = true
	home.apply_player_input(Vector2.LEFT)
	for frame in 27:
		await physics_frame
		if luna.position.x < 1980.0:
			break
	home.apply_player_input(Vector2.ZERO)
	for frame in 17:
		await physics_frame
	assert(luna.position.x < 1980.0 and luna.motion.elevation < 48.0 and luna.motion.elevation > 30.0)
	assert(luna.motion.vertical_speed < 0.0 and luna.motion.vertical_speed > -45.0)
	luna.thrust_requested = false
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(luna.glide_remaining > 10.0 and not luna.can_fly())
	assert(await _land_on(18.0))

	var updraft := Vector2(1590, 1605)
	home._move_home_travelers(updraft, Island.Mountain.UPDRAFT)
	assert(home._apply_alchemy("ALC-R09"))
	assert(_mix("ALC-R35", ["Anemo", "Cosmo", "Tempo"]) and home.drink_flask())
	assert(luna.glide_remaining == 36.0 and not luna.can_fly())
	var lifted_in_wind := false
	for frame in 52:
		await physics_frame
		lifted_in_wind = lifted_in_wind or (luna.motion.elevation > 10.0 and luna.environmental_wind.z > 0.0)
	assert(lifted_in_wind and luna.motion.elevation > 6.0 and luna.position.x > Island.Mountain.WIND.end.x)
	assert(home.access.set_wand_mode(Access.DEVELOPER))
	var tuned := Consumable.parse("GLIDE 1", false)
	assert(home._commit_flask_program(tuned["profile"]))
	assert(home._apply_alchemy("ALC-R09"))
	home._move_home_travelers(start, Island.Mountain.SKY, 48.0)
	assert(home.drink_flask() and luna.glide_remaining == 1.0)
	for frame in 68:
		await physics_frame
	assert(luna.glide_remaining == 0.0 and not luna.can_fly())
	assert(await _land_on(48.0) and luna.recoveries == 0)
	return true


func _roots_and_magnet() -> bool:
	var start := Vector2(365, 470)
	home._move_home_travelers(start, home._entity_location(start))
	var light := _place_animal(LIGHT, start + Vector2(54, 0), 1.0)
	var heavy := _place_animal(HEAVY, start + Vector2(58, 30), 5.0)
	var outside := _place_animal(BEHIND, start + Vector2(110, -26), 1.0)
	assert(_mix("ALC-R06", ["Flora"]) and home.drink_flask())
	assert(home.actor.root_remaining > 0.0 and light.root_remaining > 0.0)
	assert(heavy.root_remaining == 0.0 and outside.root_remaining == 0.0)
	assert(game.save_game() and game.load_game())
	light = home.get_natural_fauna(LIGHT)
	assert(light.root_remaining > 0.0 and light.apply_impulse(Vector2(100, 0)))
	var held := light.position
	home.apply_player_input(Vector2.LEFT)
	home.actor.jump()
	for frame in 8:
		await physics_frame
	assert(light.position.is_equal_approx(held) and home.actor.position.is_equal_approx(start))
	assert(home.actor.motion.grounded and home.actor.motion.elevation == 0.0)
	home.apply_player_input(Vector2.ZERO)
	assert(home._apply_alchemy("ALC-R09") and home.actor.root_remaining == 0.0)
	assert(light.root_remaining > 0.0)

	assert(_mix("ALC-R19", ["Geo", "Electro"]) and home.drink_flask())
	assert(game.save_game() and game.load_game())
	light = home.get_natural_fauna(LIGHT)
	heavy = home.get_natural_fauna(HEAVY)
	outside = home.get_natural_fauna(BEHIND)
	assert(home.actor.magnet_remaining > 0.0)
	var before := outside.position.distance_to(start)
	for frame in 27:
		await physics_frame
	assert(outside.position.distance_to(start) < before - 12.0)
	assert(light.position.is_equal_approx(held) and heavy.position.is_equal_approx(start + Vector2(58, 30)))
	assert(home._apply_alchemy("ALC-R09") and home.actor.magnet_remaining == 0.0)
	outside._impulse_velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	assert(outside._impulse_velocity.is_zero_approx())

	# A physical dose roots on contact, and a magnetic dose makes the hit body the source.
	light = _place_animal(LIGHT, start + Vector2(100, 0), 1.0)
	home._place_friend(outside, start + Vector2(100, -54), 0.0)
	assert(_mix("ALC-R06", ["Flora"]) and home._throw_flask(light.position))
	assert(await _wait_for_portion())
	assert(light.root_remaining > 0.0 and outside.root_remaining > 0.0 and home.actor.root_remaining == 0.0)
	assert(home._apply_consumable([{"id": "CLEAR"}], outside))
	assert(_mix("ALC-R19", ["Geo", "Electro"]) and home._throw_flask(light.position))
	assert(await _wait_for_portion())
	assert(light.magnet_remaining > 0.0 and home.actor.magnet_remaining == 0.0)
	var gap := outside.position.distance_to(light.position)
	for frame in 18:
		await physics_frame
	assert(outside.position.distance_to(light.position) < gap - 8.0)
	return true


func _wait_for_portion() -> bool:
	for frame in 100:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			return true
	return false


func _ghost() -> bool:
	var west := Vector2(688, 374)
	home._move_home_travelers(west, Island.ISLAND_ID)
	var luna := home.actor as Island.EntityBody
	var yeti := home.entities.get_entity(Island.BRIDGE_YETI_ID) as Island.EntityBody
	assert(not luna._clear_step(yeti.position, 0.0))
	assert(_mix("ALC-R29", ["Limbo", "Mori"]) and home.drink_flask())
	assert(luna.ghost_phased and luna.ghost_remaining == 12.0 and luna.get_parameter("alive"))
	assert(luna._clear_step(yeti.position, 0.0))
	assert(not luna._clear_step(Vector2(688, 325), 0.0))
	home.apply_player_input(Vector2.RIGHT)
	for frame in 26:
		await physics_frame
		if luna.position.x >= 739.0:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(luna.position.x >= 739.0 and luna.motion.elevation > 0.0)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(luna.ghost_phased and luna.ghost_remaining > 0.0 and luna._marker.modulate.a < 0.5)
	assert(home._apply_alchemy("ALC-R09"))
	assert(luna.ghost_phased and luna.ghost_remaining == 0.0)
	assert(game.save_game() and game.load_game())
	luna = home.actor
	assert(luna.ghost_phased and luna.ghost_remaining == 0.0)
	home.apply_player_input(Vector2.RIGHT)
	for frame in 55:
		await physics_frame
		if not luna.ghost_phased:
			break
	home.apply_player_input(Vector2.ZERO)
	assert(luna.position.x > 760.0 and not luna.ghost_phased and luna._marker.modulate.a == 1.0)

	assert(_mix("ALC-R39", ["Eterna", "Mori", "Tempo"]) and home.drink_flask())
	assert(luna.ghost_remaining == 32.0 and luna.ghost_phased)
	luna.tick_body_potions(33.0)
	assert(not luna.ghost_phased and luna.get_parameter("alive"))

	# A thrown potion phases the hit body. Luna's own form stays ordinary.
	home._move_home_travelers(west, Island.ISLAND_ID)
	yeti = home.entities.get_entity(Island.BRIDGE_YETI_ID) as Island.EntityBody
	assert(_mix("ALC-R29", ["Eterna", "Mori"]) and home._throw_flask(yeti.position))
	assert(await _wait_for_portion())
	assert(yeti.ghost_phased and not luna.ghost_phased)
	assert(yeti.get_parameter("asleep") and luna._clear_step(yeti.position, 0.0), "sleep=%s clear=%s pos=%s→%s layer=%s" % [yeti.get_parameter("asleep"), luna._clear_step(yeti.position, 0.0), luna.position, yeti.position, yeti.collision_layer])
	yeti.tick_body_potions(13.0)
	assert(not yeti.ghost_phased and not luna._clear_step(yeti.position, 0.0))
	return true


func _land_on(height: float) -> bool:
	for frame in 170:
		if home.actor.motion.grounded:
			return is_equal_approx(home.actor.motion.elevation, height)
		await physics_frame
	return false


func _place_animal(identity: String, point: Vector2, mass: float) -> Island.EntityBody:
	var body := home.get_natural_fauna(identity)
	home._place_friend(body, point, 0.0)
	body._impulse_velocity = Vector2.ZERO
	assert(body.set_parameter("ai_enabled", false) and body.set_parameter("mass", mass))
	return body
