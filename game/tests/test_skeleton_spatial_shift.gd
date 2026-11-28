extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Island = preload("res://scripts/skeleton/start_island.gd")
const Branch = preload("res://scripts/skeleton/fairy_branch_layout.gd")
const FOX := "M_QUIET_FOX_N"

var path := "user://luna_spatial_shift_test_%d.json" % OS.get_process_id()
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
	panel._select(true, "Cosmo")
	panel._select(true, "Electro")
	panel._mix()
	assert(panel._effect == "ALC-R41" and not panel._fill.disabled)
	panel.fill_effect.emit(panel._effect)
	assert(await _ordinary_throw_and_save())
	assert(await _stay_in_the_room())
	assert(await _locked_frame())
	game.queue_free()
	await process_frame
	for file in [path, path + ".bak", path + ".next"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Spatial shift: real throw, existing body at safe support, fixed-room bounds, locked game frame and no offscreen bypass passed")
	quit()


func _ordinary_throw_and_save() -> bool:
	var luna_start := Vector2(370, 470)
	home._move_home_travelers(luna_start, Island.ISLAND_ID)
	var fox := home.get_natural_fauna(FOX)
	var fox_start := Vector2(463, 470)
	home._place_friend(fox, fox_start, 0.0)
	fox.set_parameter("ai_enabled", false)
	fox.set_parameter("luna_relation", "FRIEND")
	fox.record.set_parameter("health", 83)
	assert(home._throw_flask(fox_start))
	for tick in 150:
		await physics_frame
		if not is_instance_valid(home._flask_portion):
			break
	assert(fox.position.distance_to(fox_start) >= home.SpatialShift.MIN_SHIFT)
	assert(home.actor.position == luna_start and fox.location_id == Island.ISLAND_ID)
	assert(_safe(fox) and home.spatial_shift._marks.size() == 2)
	assert(fox.get_parameter("health") == 83 and fox.get_parameter("luna_relation") == "FRIEND")
	var end := fox.position
	assert(game.save_game() and game.load_game())
	assert(home.get_natural_fauna(FOX).position.is_equal_approx(end) and home.spatial_shift._marks.is_empty())
	return true


func _stay_in_the_room() -> bool:
	home._move_home_travelers(Branch.INSIDE, Branch.ID)
	await process_frame
	assert(home._room_view.visible and home._room_view.bounds == Branch.ROOM)
	var locations := {}
	for attempt in 3:
		var before: Vector2 = home.actor.position
		assert(home.drink_flask())
		assert(Branch.ROOM.has_point(home.actor.position) and home.actor.location_id == Branch.ID and _safe(home.actor))
		assert(before.distance_to(home.actor.position) >= home.SpatialShift.MIN_SHIFT)
		locations[home.actor.position] = true
	assert(locations.size() >= 2)
	return true


func _locked_frame() -> bool:
	var point := Vector2(390, 470)
	home._move_home_travelers(point, Island.ISLAND_ID)
	home.highland.camera_owned = true
	home.highland.camera_mode = "LOCKED"
	home.highland.camera_lock = point
	home.game_mode = "WINDOWED"
	home._update_local_camera()
	home._camera.reset_smoothing()
	await process_frame
	var frame := home.spatial_shift.visible_world()
	assert(frame.has_point(point))
	assert(home.drink_flask() and home.actor.position != point and _safe(home.actor))
	var eye: Vector2 = home.actor.position - Vector2(0, home.actor.motion.elevation + home.actor.body_height() * 0.5)
	assert(frame.has_point(eye))

	# Being outside the locked screen cannot be used as an entrance or a shortcut.
	home._move_home_travelers(Vector2(1140, 440), Island.ISLAND_ID)
	await process_frame
	var before: Vector2 = home.actor.position
	assert(not home.spatial_shift.visible_world().has_point(before))
	assert(home.drink_flask() and home.actor.position == before)
	assert(home.spatial_shift._marks.size() == 1)
	return true


func _safe(body: Island.EntityBody) -> bool:
	return body.motion.grounded and body._is_dry(body.position, body.motion.elevation) \
		and body.fits_walls_at(body.position, body.motion.elevation, body.foot_radius()) \
		and body.motion._has_support(body.position, body.motion.elevation, home._surfaces, true)
