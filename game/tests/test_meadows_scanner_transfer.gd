extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const MODULE := {"ability_id":"FLY","enabled":true,"protected":false}


func _initialize() -> void:
	call_deferred("_test")


func _mouse_button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event,true)


func _mouse_motion(at: Vector2, from: Vector2, down: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.relative = at-from
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event,true)


func _drag(from: Control, to: Vector2) -> void:
	await process_frame
	await process_frame
	var start := from.get_global_rect().get_center()
	_mouse_motion(start, start, false)
	_mouse_button(start,true)
	await process_frame
	var tip := start.lerp(to,.1)
	_mouse_motion(tip,start,true)
	await process_frame
	_mouse_motion(to,tip,true)
	await process_frame
	assert(root.gui_is_dragging(),"The tile starts a native mouse drag")
	_mouse_button(to,false)
	await process_frame
	assert(not root.gui_is_dragging())


func _stamp(panel: Control, side: int) -> Dictionary:
	return {"scanner":panel.get_instance_id(),"revision":panel._revision,"target":panel._target_id,"side":side,"id":"FLY"}


func _test() -> void:
	var m = Entry.instantiate()
	root.add_child(m)
	await physics_frame
	var tools = m.utility_artifacts
	var bank = tools.module_bank
	var panel = tools.scanner_panel
	var session = tools.scanner_session
	var holder = m.actor.entity_id
	var fox = m._fox
	var ray = m.spawn_entity({"id":"QA_RAY","category":"prop","label":"Скат","material":"FABRIC"},Vector2(734,440),0.)
	ray.record.set_component("ABILITY_SET",{"instances":{"RAY_ONE":MODULE}})
	assert(tools.preview("scanner"))
	session.present(ray,"Скат",null)
	var stale := _stamp(panel,0)
	panel._entries[0].button.pressed.emit()
	assert(panel._description_panel.visible and "разрывы" in panel._description.text)
	assert(ray.can_fly() and bank.amount(holder,"FLY") == 0, "A click only inspects")
	panel.close()
	panel._drop_module(Vector2.ZERO,stale,1)
	assert(ray.can_fly() and bank.amount(holder,"FLY") == 0)
	assert(tools.preview("scanner"))
	session.present(ray,"Скат",null)
	panel._drop_module(Vector2.ZERO,stale,1)
	assert(ray.can_fly() and bank.amount(holder,"FLY") == 0)
	var current := _stamp(panel,0)
	assert(not panel._can_drop_module(Vector2.ZERO,current,0), "Same-side drop is not a transfer")
	await process_frame
	await process_frame
	await _drag(panel._entries[0].button,Vector2(25,25))
	assert(ray.can_fly() and bank.amount(holder,"FLY") == 0, "Dropping outside cancels")
	await _drag(panel._entries[0].button,panel._bank_rows.get_child(0).get_global_rect().get_center())
	panel._drop_module(Vector2.ZERO,current,1)
	assert(not ray.can_fly() and bank.amount(holder,"FLY") == 1)
	ray.record.set_component("ABILITY_SET",{"instances":{"RAY_TWO":MODULE}})
	session.present(ray,"Скат",null)
	await process_frame
	await process_frame
	await _drag(panel._entries[0].button,panel._bank_rows.get_child(1).get_global_rect().get_center())
	assert(bank.amount(holder,"FLY") == 2 and panel._entries.size() == 1)
	var old_target := _stamp(panel,1)
	session.present(fox,"Лисичка",tools._preview_fox_art())
	panel._drop_module(Vector2.ZERO,old_target,0)
	assert(not ray.can_fly() and not fox.can_fly() and bank.amount(holder,"FLY") == 2)
	await process_frame
	await process_frame
	await _drag(panel._entries[0].button,panel._target_rows.get_child(0).get_global_rect().get_center())
	assert(fox.can_fly() and bank.amount(holder,"FLY") == 1)
	assert(not panel._can_drop_module(Vector2.ZERO,_stamp(panel,1),0))
	var capture := OS.get_environment("MEADOWS_SCANNER_PROOF")
	if not capture.is_empty():
		panel._select(0,"FLY")
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture) == OK)
	panel.close()
	assert(not tools.has_window() and m.pause_world.mode.is_empty())
	# An isolated break in the test floor only. Drive the existing flight input.
	fox.set_parameter("ai_enabled",false)
	fox.set_parameter("rideable",true)
	# At equal body masses the passenger halves thrust below gravity.
	assert(fox.set_parameter("mass",3.0))
	fox.position = Vector2(470,417)
	m.actor.position = Vector2(449,417)
	for body in [fox,m.actor]:
		body.motion.reset_on_surface(body.position,0.)
		body.surfaces.assign([{"bounds":Rect2(220,300,290,240),"height":0.},
			{"bounds":Rect2(556,300,340,240),"height":0.}])
	assert(fox.try_board(m.actor))
	m.set_test_input(Vector2.RIGHT)
	var crossed := false
	for tick in 300:
		m.actor.swim_intent = 1.0 if fox.position.x < 556 and fox.motion.elevation + fox.motion.vertical_speed * 0.22 < 24.0 else 0.0
		await physics_frame
		if fox.position.x > 510 and fox.position.x < 556:
			crossed = true
			assert(fox.motion.elevation > 0.0 and not fox.motion.grounded)
		if fox.position.x > 570 and fox.motion.grounded:
			break
	assert(crossed and fox.position.x>570 and fox.motion.grounded and m.actor.is_riding())
	assert(fox.recoveries==0 and m.actor.recoveries==0)
	print("MEADOWS SCANNER OK: rider crossed the gap using the transferred module")
	quit()
