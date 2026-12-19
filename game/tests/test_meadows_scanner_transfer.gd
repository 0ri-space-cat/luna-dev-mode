extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const MODULE := {"ability_id":"FLY","enabled":true,"protected":false}


func _initialize() -> void:
	call_deferred("_test")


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
	panel._select(0,"FLY")
	panel.close()
	panel._emit_extract()
	assert(ray.can_fly() and bank.amount(holder,"FLY") == 0)
	assert(tools.preview("scanner"))
	session.present(ray,"Скат",null)
	panel._entries[0].button.pressed.emit()
	panel._take.pressed.emit()
	panel._take.pressed.emit()
	assert(not ray.can_fly() and bank.amount(holder,"FLY") == 1)
	ray.record.set_component("ABILITY_SET",{"instances":{"RAY_TWO":MODULE}})
	session.present(ray,"Скат",null)
	panel._select(0,"FLY")
	panel._emit_extract()
	assert(bank.amount(holder,"FLY") == 2 and panel._entries.size() == 1)
	panel._select(1,"FLY")
	session.present(fox,"Лисичка",tools._preview_fox_art())
	panel.embed_requested.emit(ray.entity_id,"FLY")
	panel._emit_embed()
	assert(not ray.can_fly() and not fox.can_fly() and bank.amount(holder,"FLY") == 2)
	panel._select(1,"FLY")
	panel._give.pressed.emit()
	panel._give.pressed.emit()
	assert(fox.can_fly() and bank.amount(holder,"FLY") == 1)
	panel._select(1,"FLY")
	assert(panel._give.disabled)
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
