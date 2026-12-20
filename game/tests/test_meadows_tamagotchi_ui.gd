extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var compact := "--qa-compact" in OS.get_cmdline_user_args()
	root.size = Vector2i(1024,640) if compact else Vector2i(1280,800)
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var care = tools.tama_shell
	assert(not tools.has_window() and tools.preview("tamagotchi"))
	await process_frame
	assert(care.visible and not care._create.visible and care._portrait.texture is AtlasTexture)
	assert(root.get_visible_rect().encloses(care.get_global_rect()))
	assert(care._care.size() == 4 and care._meters.get_child_count() == 6)
	var world_health: int = world._fox.get_parameter("health")
	for action in care._care:
		var tile: Button = care._care[action]
		assert(not tile.disabled and tile.size.x == tile.size.y)
		assert(care.get_global_rect().encloses(tile.get_global_rect()))
		assert(tile.get_global_rect().encloses(tile.get_child(1).get_global_rect()))
		assert(tile.get_child(0).texture != null)
	assert(care._toggle.disabled and is_equal_approx(care._health,.72))
	assert(is_equal_approx(care._satiety,.76) and is_equal_approx(care._mood,.66))
	await _capture("Тамагочи — домик в консоли")
	await _click(care._care["treat"])
	assert(is_equal_approx(care._health,.82) and is_equal_approx(care._satiety,1.0))
	var fed_mood: float = care._mood
	await _click(care._care["play"])
	assert(care._mood > fed_mood)
	for action in ["wash","sleep","treat","treat"]:
		await _click(care._care[action])
	assert(is_equal_approx(care._health,1.0) and is_equal_approx(care._mood,1.0))
	assert(world._fox.get_parameter("health") == world_health)
	await _click(care._close)
	assert(not tools.has_window() and world.pause_world.mode.is_empty())
	print("MEADOWS TAMAGOTCHI UI OK ",root.size)
	quit()


func _click(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event,true)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release,true)
	await process_frame


func _capture(name_: String) -> void:
	var folder := OS.get_environment("TAMA_PROOF")
	if folder.is_empty(): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name_+".png")) == OK)
