extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const GIANT := preload("res://scripts/meadows/meadow_parameters.gd").GIANT_SIZE

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var fox = world._fox
	var luna = world.actor
	var tools = world.utility_artifacts
	var art = world._fox_cel
	world.cam.position_smoothing_enabled = false
	var foot := Vector2(550,390)
	fox.position = foot
	fox.motion.reset_on_surface(foot,0.0)
	luna.position = Vector2(793,395)
	luna.motion.reset_on_surface(luna.position,0.0)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(fox.set_parameter("ai_enabled",false))
	assert(fox.set_parameter("speed",1.3))
	assert(fox.set_parameter("size",GIANT))
	assert(fox.set_parameter("max_health",135))
	assert(fox.record.set_parameter("health",71))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"FOX_GLOW":{"ability_id":"GLOW","enabled":true,"protected":false}}}))
	assert(art.set_coat_palette(&"glacier"))
	world._update_camera()
	world.cam.force_update_scroll()
	for i in 4: await physics_frame
	await process_frame
	var expected_radius: float = fox.foot_radius()
	var expected_modules: Dictionary = fox.record.get_component("ABILITY_SET").duplicate(true)
	assert(luna.position.distance_to(fox.position) > tools.capsule.REACH)
	assert(fox.motion.grounded and is_equal_approx(fox.body_size,GIANT))
	assert(world.hud.activate_tool("tamagotchi"))
	var aim: Vector2 = root.get_canvas_transform() * fox.global_position
	assert(tools.capsule.aim(aim) == fox)
	await _proof("Гигант снаружи.png")
	await _click(aim)
	await _settle(tools.capsule)
	assert(tools.capsule.body == fox and fox.stowed)
	assert(world.hud.activate_tool("tamagotchi-care"))
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter,true)
	await process_frame
	var shell = tools.tama_shell
	assert(shell.visible and shell._portrait.size == Vector2(219,177))
	assert(shell._portrait.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	assert(shell._portrait.material != art.material)
	assert(shell._portrait.material.get_shader_parameter("coat_enabled"))
	assert(shell._portrait.material.get_shader_parameter("coat_mask") == art.material.get_shader_parameter("coat_mask"))
	assert(shell._portrait.material.get_shader_parameter("cream_cooling") == 1.0)
	assert(shell._pet_modules.get_child_count() == 1 and shell._pet_modules.get_child(0).tooltip_text.begins_with("Свечение"))
	assert(is_equal_approx(shell._health,71.0/135.0) and is_equal_approx(fox.body_size,GIANT))
	await _proof("Гигант в Тамагочи.png")
	root.push_input(enter,true)
	await process_frame
	assert(not shell.visible)
	assert(world.hud.activate_tool("tamagotchi"))
	assert(not tools.capsule._safe(fox,luna.position,0.0))
	assert(tools.capsule._safe(fox,foot,0.0))
	await _click(root.get_canvas_transform()*foot)
	await _settle(tools.capsule)
	assert(not tools.capsule.occupied() and not fox.stowed and fox.motion.grounded)
	assert(world.entities.get_entity(fox.entity_id) == fox)
	assert(fox.position.distance_to(foot) < 1.0 and is_equal_approx(fox.foot_radius(),expected_radius))
	assert(is_equal_approx(fox.get_parameter("speed"),1.3) and not fox.get_parameter("ai_enabled"))
	assert(fox.get_parameter("size") == GIANT and fox.get_parameter("health") == 71 and fox.get_parameter("max_health") == 135)
	assert(art.coat_palette == &"glacier" and fox.record.get_component("ABILITY_SET") == expected_modules)
	await _proof("Гигант снова в Лугах.png")
	print("MEADOWS GIANT CAPSULE OK: normal portrait, exact coat, ability, HP and original giant footprint after release")
	quit()


func _click(point: Vector2) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event,true)
	await process_frame


func _settle(capsule: Node) -> void:
	assert(capsule.busy())
	for i in 150:
		if not capsule.busy(): break
		await process_frame
	assert(not capsule.busy())


func _proof(name: String) -> void:
	var path := OS.get_environment("GIANT_CAPSULE_PROOF")
	if path.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(name)) == OK)
