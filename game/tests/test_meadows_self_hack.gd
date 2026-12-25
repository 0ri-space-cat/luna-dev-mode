extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var capture := OS.get_environment("MEADOWS_SELF_HACK_CAPTURE")


func _initialize() -> void:
	call_deferred("_test")


func _mouse(point: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = down
	root.push_input(event, true)


func _move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event, true)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _test() -> void:
	root.size = Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	for i in 8: await physics_frame
	var empty := root.get_visible_rect().size * Vector2(.61,.72)
	assert(meadow._can_hold_self_hack(empty))
	_mouse(empty, MOUSE_BUTTON_RIGHT, true)
	assert(meadow._self_hold == 0.0)
	meadow._step_self_hack(0.1)
	_mouse(empty, MOUSE_BUTTON_RIGHT, false)
	meadow._step_self_hack(5.0)
	assert(meadow._target.is_empty() and not meadow.editor.visible and meadow.fire.clock < 0.0)
	_mouse(empty, MOUSE_BUTTON_RIGHT, true)
	_move(empty + Vector2(30,0))
	meadow._step_self_hack(4.0)
	assert(meadow._self_hold < 0.0 and meadow._target.is_empty(), "Moving the pointer cancels the gesture")
	_mouse(empty, MOUSE_BUTTON_RIGHT, false)
	_mouse(empty, MOUSE_BUTTON_RIGHT, true)
	_key(KEY_M)
	_key(KEY_ESCAPE)
	meadow._step_self_hack(4.0)
	assert(meadow._self_hold < 0.0 and meadow._target.is_empty(), "Map cancels even if opened and closed between ticks")
	_mouse(empty, MOUSE_BUTTON_RIGHT, false)
	_mouse(meadow.hud.tool_center(), MOUSE_BUTTON_RIGHT, true)
	assert(meadow._self_hold < 0.0)
	_mouse(meadow.hud.tool_center(), MOUSE_BUTTON_RIGHT, false)
	var previous_mode: String = meadow.access.wand_mode
	meadow.access.wand_mode = "PLAYFUL"
	_mouse(empty, MOUSE_BUTTON_RIGHT, true)
	assert(meadow._self_hold < 0.0, "Basic wand has no self-inspection")
	_mouse(empty, MOUSE_BUTTON_RIGHT, false)
	meadow.access.wand_mode = previous_mode
	var initial_position: Vector2 = meadow.actor.position
	_mouse(empty, MOUSE_BUTTON_RIGHT, true)
	meadow._step_self_hack(meadow.SELF_HACK_HOLD - .05)
	assert(meadow._target.is_empty() and not meadow.editor.visible)
	meadow._step_self_hack(.08)
	assert(meadow._target == "LUNA" and meadow.moon.visual_state == "cast" and not meadow.editor.visible)
	assert(meadow.actor.position == initial_position and meadow.pause_world.mode == "editor")
	_mouse(empty, MOUSE_BUTTON_RIGHT, false)
	meadow._step_self_hack(meadow.SELF_HACK_WINDUP + .02)
	assert(meadow.editor.visible and meadow.editor.id == "LUNA")
	assert(not meadow.hud.surveying and meadow.fire.clock < 0.0)
	assert(not meadow.commit_target("LUNA", {"health": 10}))
	assert(not meadow.commit_target("LUNA", {"see_invisible": "yes"}))
	assert(meadow.target_schema("LUNA").tabs["Разум"].any(func(spec):return spec.id=="see_invisible"))
	assert(not meadow.target_schema("PORTRAIT").tabs["Разум"].any(func(spec):return spec.id=="see_invisible"))
	meadow.editor.show_tab("Физика")
	if not capture.is_empty():
		for i in 42: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture) == OK)
	assert(meadow.commit_target("LUNA", {"speed": 1.2,"see_invisible":true}))
	assert(is_equal_approx(float(meadow.actor.get_parameter("speed")), 1.2))
	assert(not meadow.editor.visible and meadow.pause_world.mode.is_empty())
	assert(meadow.actor.get_parameter("see_invisible"))
	# Reopen via the same hidden gesture, not a direct write.
	_mouse(empty, MOUSE_BUTTON_RIGHT, true)
	meadow._step_self_hack(meadow.SELF_HACK_HOLD + .02)
	_mouse(empty, MOUSE_BUTTON_RIGHT, false)
	meadow._step_self_hack(meadow.SELF_HACK_WINDUP + .02)
	assert(meadow.editor.visible and meadow.editor.id=="LUNA")
	assert(meadow.commit_target("LUNA", {"see_invisible":false}))
	assert(not meadow.actor.get_parameter("see_invisible"))
	print("MEADOWS SELF HACK OK: hidden RMB hold, modal/range guards, actual Luna editor and protected health")
	quit(0)
