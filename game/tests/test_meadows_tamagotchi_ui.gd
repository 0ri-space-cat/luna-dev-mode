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
	var studio = tools.tama_studio
	assert(not tools.has_window() and tools.preview("tamagotchi"))
	await process_frame
	assert(care.visible and not studio.visible)
	assert(care._portrait.texture is AtlasTexture)
	assert(care.get_global_rect().encloses(care._edit.get_global_rect()))
	assert(root.get_visible_rect().encloses(care.get_global_rect()))
	for action in care._care:
		assert(care._care[action].disabled and care.get_global_rect().encloses(care._care[action].get_global_rect()))
		assert(care._care[action].get_global_rect().encloses(care._care[action].get_child(1).get_global_rect()))
	assert(care._toggle.disabled and not care._edit.disabled)
	assert(is_equal_approx(care._satiety,.76) and is_equal_approx(care._mood,.66))
	await _capture("Тамагочи — уход")
	await _click(care._edit)
	assert(not care.visible and studio.visible and studio._apply.disabled)
	assert(root.get_visible_rect().encloses(studio.get_global_rect()))
	assert(studio._picture.texture is AtlasTexture)
	await _capture("Тамагочи — мастерская")
	await _click(studio._parts["ears"])
	assert(studio._active_slot == "ears" and studio._cards.get_child_count() == 0)
	await _click(studio._drawer_button)
	assert(studio._drawer.visible)
	await _click(studio._drawer_button)
	assert(not studio._drawer.visible)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	world._input(escape)
	assert(care.visible and not studio.visible and tools.has_window())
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
