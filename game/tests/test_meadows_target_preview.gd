extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var capture := OS.get_environment("MEADOW_TARGET_PREVIEW_DIR")


func _initialize() -> void:
	call_deferred("_test")


func _move(point: Vector2) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = point
	root.push_input(mouse, true)
	meadow._step_target_preview(point, 0.0)


func _key_once(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func _click(point: Vector2) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = point
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	mouse.pressed = false
	root.push_input(mouse, true)


func _frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw


func _shot(name: String) -> void:
	if capture.is_empty():
		return
	await _frame()
	assert(root.get_texture().get_image().save_png(capture.path_join(name + ".png")) == OK)


func _place(body, position: Vector2) -> void:
	body.position = position
	body.motion.reset_on_surface(position, 0)


func _test() -> void:
	root.size = Vector2i(1280, 800)
	meadow = Entry.instantiate()
	meadow.qa_turtle_enabled = true
	root.add_child(meadow)
	for i in 5: await physics_frame
	# Keep the turtle, not the unrelated palette QA toolbar, in the proof.
	if is_instance_valid(meadow._turtle_palette_panel):
		meadow._turtle_palette_panel.queue_free()
	var fox = meadow._fox
	var turtle = meadow._turtle
	assert(fox.set_parameter("behavior_mode", "IDLE"))
	assert(turtle.set_parameter("behavior_mode", "IDLE"))
	meadow.cam.position_smoothing_enabled = false
	_place(meadow.actor, Vector2(700, 494))
	_place(fox, Vector2(613, 484))
	_place(turtle, Vector2(798, 481))
	for i in 10: await physics_frame
	var fox_point: Vector2 = meadow._hack_pick_rect(fox).get_center()
	var turtle_point: Vector2 = meadow._hack_pick_rect(turtle).get_center()
	_move(fox_point)
	assert(meadow._target_preview_id == fox.entity_id and meadow._target_preview.visible)
	var contour = meadow._target_preview
	assert(contour.get_parent() == meadow._fox_cel and contour.show_behind_parent)
	assert(is_equal_approx(float(contour.material.get_shader_parameter("stroke_width_px")), 4.8))
	# Check all four stops and an actual in-between hue. The solid stroke
	# uses the rain's RGB verbatim; neither neon nor white tint is allowed.
	for step in range(4):
		meadow._target_preview_clock = step * .8
		meadow._step_target_preview(fox_point, 0.0)
		var ink: Color = contour.material.get_shader_parameter("ink")
		assert(ink.is_equal_approx(meadow._wand_preview_inks[step]))
	meadow._target_preview_clock = 0.0
	meadow._step_target_preview(fox_point, .4)
	var between: Color = contour.material.get_shader_parameter("ink")
	var midpoint: Color = meadow._wand_preview_inks[0].lerp(meadow._wand_preview_inks[1], .5)
	assert(between.is_equal_approx(midpoint), "The color must interpolate, not jump")
	meadow._step_target_preview(fox_point, .4)
	await _shot("01-палочка-лиса")
	meadow._step_target_preview(fox_point, .8)
	await _shot("02-палочка-новый-цвет")
	_move(turtle_point)
	assert(meadow._target_preview_id == turtle.entity_id and meadow._target_preview == contour, "Moving the cursor moves one contour")
	await _shot("03-палочка-черепаха")
	_key_once(KEY_TAB)
	assert(meadow.hud.wheel_open and meadow._target.is_empty() and not meadow.hud.surveying)
	_key_once(KEY_TAB)
	_click(turtle_point)
	assert(meadow.editor.visible and not meadow.click_walk.active)
	assert(meadow.fire.clock < 0.0)
	assert(meadow._target == turtle.entity_id and not contour.visible and meadow._target_preview_id.is_empty())
	meadow.close_target()
	# Clicking empty grass never picks a nearby creature. Range can change
	# while the pointer remains aimed at the same creature.
	var empty: Vector2 = root.get_visible_rect().size * Vector2(.51,.68)
	assert(not meadow._hack_pick_rect(fox).has_point(empty) and not meadow._hack_pick_rect(turtle).has_point(empty))
	_move(empty)
	_click(empty)
	assert(meadow._target.is_empty() and not contour.visible and not meadow.hud.surveying)
	assert(meadow.fire.clock < 0.0, "Left click on empty grass must not cast")
	var modifier_1:=InputEventKey.new()
	modifier_1.keycode=KEY_SHIFT
	modifier_1.physical_keycode=KEY_SHIFT
	modifier_1.pressed=true
	root.push_input(modifier_1,true)
	_key_once(KEY_Q)
	modifier_1.pressed=false
	root.push_input(modifier_1,true)
	assert(meadow.fire.clock >= 0.0, "Q casts toward empty grass without an edit target")
	meadow.fire.cancel_windup()
	_place(meadow.actor, Vector2(849, 505))
	for i in 4: await physics_frame
	fox_point = meadow._hack_pick_rect(fox).get_center()
	_move(fox_point)
	assert(not contour.visible, "A fox outside click range is not highlighted")
	_key_once(KEY_H)
	assert(meadow._target.is_empty())
	meadow.fire.cancel_windup()
	_place(meadow.actor, Vector2(731, 494))
	for i in 4: await physics_frame
	_move(meadow._hack_pick_rect(fox).get_center())
	assert(meadow._target_preview_id == fox.entity_id, "The aimed fox becomes selectable when Luna approaches")
	var modifier_2:=InputEventKey.new()
	modifier_2.keycode=KEY_SHIFT
	modifier_2.physical_keycode=KEY_SHIFT
	modifier_2.pressed=true
	root.push_input(modifier_2,true)
	_key_once(KEY_Q)
	modifier_2.pressed=false
	root.push_input(modifier_2,true)
	assert(meadow._target.is_empty() and meadow.fire.clock >= 0.0, "Q casts even on a highlighted creature")
	meadow.fire.cancel_windup()
	# Point at somebody behind a known solid wall while others remain reachable.
	var barrier := {"bounds":Rect2(654,415,12,100),"height":250.0,"layer":1}
	meadow._walls.append(barrier)
	var wall = meadow._build_wall(barrier)
	await physics_frame
	fox_point = meadow._hack_pick_rect(fox).get_center()
	_move(fox_point)
	assert(not contour.visible and meadow._target_preview_id.is_empty())
	_key_once(KEY_H)
	assert(meadow._target.is_empty())
	meadow.fire.cancel_windup()
	wall.queue_free()
	meadow._walls.erase(barrier)
	_place(meadow.actor, Vector2(700, 494))
	for i in 4: await physics_frame
	assert(meadow.hud.activate_tool("remote"))
	fox_point = meadow._hack_pick_rect(fox).get_center()
	turtle_point = meadow._hack_pick_rect(turtle).get_center()
	_move(turtle_point)
	assert(contour.visible == is_instance_valid(meadow.remote.preview_target(turtle_point)))
	_move(fox_point)
	assert(meadow._target_preview_id == fox.entity_id and contour.visible)
	var remote_ink: Color = contour.material.get_shader_parameter("ink")
	assert(remote_ink.is_equal_approx(meadow.PinkRain.editor_ink(meadow._target_preview_clock, meadow.Remote.EDITOR_ROSES)))
	await _shot("04-пульт-лиса")
	_key_once(KEY_E)
	assert(meadow.remote.mode == "appearance" and not contour.visible)
	meadow.remote.cancel()
	await process_frame
	# These modal states must never show a world target under their panels.
	_key_once(KEY_M)
	_move(fox_point)
	assert(not contour.visible)
	_key_once(KEY_ESCAPE)
	_move(meadow.hud.tool_center())
	assert(not contour.visible, "Hovering HUD has no world target")
	_key_once(KEY_ESCAPE)
	_move(fox_point)
	assert(paused and not contour.visible)
	print("MEADOWS TARGET PREVIEW OK: wand/remote match click, color cycle, proximity, wall, HUD and pause")
	quit(0)
