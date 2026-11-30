extends SceneTree

const Scene = preload("res://scenes/skeleton/adventure.tscn")
const Adventure = preload("res://scripts/skeleton/adventure.gd")
const Island = preload("res://scripts/skeleton/start_island.gd")

var game: Adventure


func _initialize() -> void:
	call_deferred("_run")


func _place(body: Island.EntityBody, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)
	body.location_id = game.home._entity_location(point)
	body._sync_projection()


func _key(code: Key, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.shift_pressed = shift
	root.push_input(event, true)


func _select(text: String) -> bool:
	for dropdown: OptionButton in game.home._debug_editor.find_children("*", "OptionButton", true, false):
		for index in dropdown.item_count:
			if not dropdown.get_item_text(index).contains(text):
				continue
			dropdown.select(index)
			dropdown.item_selected.emit(index)
			return true
	return false


func _run() -> void:
	game = Scene.instantiate()
	game.profile_path = "user://luna_clone_%d.json" % OS.get_process_id()
	root.add_child(game)
	await physics_frame
	var home := game.home
	var original := home.actor as Island.EntityBody
	_place(original, Island.Mountain.CAMERA_POINT)
	assert(home.interact() and home.highland.camera_owned)

	_place(original, Island.Lake.SHORE)
	assert(home.access.set_wand_mode(home.AccessState.DEVELOPER))
	assert(home._spawn_lake_chibi())
	var clone_id := Island.LAKE_CHIBI_PREFIX + "1"
	var clone := home.entities.get_entity(clone_id) as Island.EntityBody
	assert(clone is Island.LunaClone and not clone.accepts_player_input())
	assert(home.request_wand_parameter_edit(clone_id, "AUTONOMY", false))
	assert(home.request_wand_parameter_edit(clone_id, "CONTROL_SOURCE", "PLAYER"))
	home._update_local_camera()
	home._camera.reset_smoothing()
	home._camera.force_update_scroll()

	_key(KEY_F4, true)
	assert(game.system_pause.mode == game.SystemPause.EDITOR and _select(clone_id))
	_key(KEY_ESCAPE)
	assert(home.active_luna_body() == clone and home.actor == original)

	_key(KEY_TAB, true)
	assert(game.system_pause.mode == game.SystemPause.EDITOR and _select("CLASSIC"))
	_key(KEY_ESCAPE)
	assert(is_equal_approx(float(clone.get_parameter("size")), 1.0))
	assert(is_equal_approx(float(original.get_parameter("size")), 1.0))
	assert(home.request_wand_parameter_edit(original.entity_id, "AUTONOMY", true))
	assert(not original.accepts_player_input() and home.active_luna_body() == clone)
	assert(home.request_wand_parameter_edit(original.entity_id, "AUTONOMY", false))
	assert(game.save_game() and game.load_game())
	original = home.actor as Island.EntityBody
	clone = home.entities.get_entity(clone_id) as Island.EntityBody
	assert(home.active_luna_body() == clone and clone.get_parameter("size") == 1.0)
	assert(home.wand_pair.held == home.WandPair.ORIGINAL and home.wand_pair.duplicate == null)

	# Both bodies receive the same input. Roots block the watched clone;
	# the real unobserved bridge becomes solid while Luna is outside the view.
	home.keyboard = false
	_place(clone, Vector2(1712, 272))
	_place(original, Vector2(2940, -2))
	home._update_local_camera()
	home._camera.reset_smoothing()
	home._sync_mountain_bridge()
	assert(home._surfaces.has(Island.Edge.BRIDGE))
	assert(home.active_luna_body() == clone)
	for tick in 240:
		if original.position.x > 3250.0:
			break
		home.apply_player_input(Vector2.RIGHT)
		await physics_frame
	home.apply_player_input(Vector2.ZERO)
	assert(original.position.x > 3250.0 and original.motion.grounded)
	assert(clone.position.x < 1722.0 and home.active_luna_body() == clone)

	# Water kills a fully submerged physical clone over time. The camera
	# returns to the surviving controlled body and keeps that corpse dead.
	clone.position = Island.Lake.POOL.get_center()
	clone.motion.elevation = Island.Lake.BED_HEIGHT
	clone.motion.grounded = false
	assert(clone.configure_water(0.0, false))
	for tick in 180:
		if not clone.get_parameter("alive"):
			break
		await physics_frame
	assert(not clone.get_parameter("alive"))
	await physics_frame
	assert(home.active_luna_body() == original and home.highland.camera_target.is_empty())
	assert(game.save_game() and game.load_game())
	assert(not home.entities.get_entity(clone_id).get_parameter("alive"))
	assert(home.active_luna_body() == home.actor and not game.white_discovered)

	assert(home.actor.set_parameter("ai_enabled", true))
	home._update_local_camera()
	assert(home.active_luna_body() == null and home._return_control.visible)
	home._return_control.pressed.emit()
	assert(home.active_luna_body() == home.actor and not home._return_control.visible)
	var profile := game.profile_path
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("Luna clone: shared input, camera subject, self-edit, bridge III, drowning and durable return")
	quit()
