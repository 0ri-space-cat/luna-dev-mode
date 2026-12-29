extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var m
var t
var stamp
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
	await process_frame
func key(k: Key):
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=true
	root.push_input(e,true)
	e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	root.push_input(e,true)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
func move(b,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0)
func drag(p:Vector2,q:Vector2):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	for i in range(1,8):
		var motion:=InputEventMouseMotion.new()
		motion.position=p.lerp(q,i/7.0)
		motion.relative=(q-p)/7.0
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		await process_frame
	e=InputEventMouseButton.new()
	e.position=q
	e.button_index=MOUSE_BUTTON_LEFT
	root.push_input(e,true)
	await process_frame
func _test():
	root.size=Vector2i(1280,800)
	m=Entry.instantiate()
	m.qa_placeholder_cat = true
	root.add_child(m)
	await frames(9)
	t=m.utility_artifacts
	stamp=t.reality_stamp
	var lamp=stamp.lamp
	assert(is_instance_valid(lamp),"normal world donor exists")
	print("LAMP ",lamp.position)
	assert(stamp.current().is_empty() and stamp.rows().is_empty())
	assert(lamp.has_active_ability("GLOW") and stamp._lamp_light.enabled)
	move(m.actor,lamp.position+Vector2(70,35))
	m.cam.position_smoothing_enabled=false
	await frames(5)
	assert(m.hud.activate_tool("scanner"))
	var art:Sprite2D=m._visual_for_target(lamp.entity_id)
	var point:Vector2=art.get_global_transform_with_canvas()*Vector2.ZERO
	assert(stamp.target_at(point,true)==lamp,"real pointer and reach")
	aim_use(point)
	assert(t._scanner_open and t.scanner_panel.visible)
	var panel=t.scanner_panel
	await process_frame
	assert(panel._entries.size()==1)
	await drag(panel._entries[0].button.get_global_rect().get_center(),panel._bank_rows.get_child(0).get_global_rect().get_center())
	assert(not lamp.has_active_ability("GLOW") and stamp.rows().size()==1)
	key(KEY_ESCAPE)
	await frames(2)
	assert(not stamp._lamp_light.enabled)
	assert(m.hud.activate_tool("stamp"))
	key(KEY_ENTER)
	assert(t._stamp_open and t.stamp_panel._current.is_empty())
	await process_frame
	await drag(t.stamp_panel._grid.get_child(0).get_global_rect().get_center(),t.stamp_panel._slot.get_global_rect().get_center())
	assert(stamp.current().ability_id=="GLOW" and stamp.rows().is_empty())
	key(KEY_ESCAPE)
	move(m.actor,Vector2(610,444))
	move(m._fox,Vector2(686,463))
	m._fox.set_parameter("behavior_mode","IDLE")
	await frames(5)
	var foxart:Sprite2D=m._visual_for_target(m._fox.entity_id)
	var foxpoint:Vector2=foxart.get_global_transform_with_canvas()*Vector2.ZERO
	assert(stamp.target_at(foxpoint,false)==m._fox)
	aim_use(foxpoint)
	assert(m._fox.temporary_ability=="GLOW" and m._fox.emits_local_light())
	assert(m._fox.record.get_component("ABILITY_SET").is_empty())
	assert(not stamp.apply(m._fox) and not stamp.unload_template())
	await frames(5)
	assert(is_instance_valid(m._fox._ability_glow) and m._fox._ability_glow.get_parent()==m._fox)
	var remaining:float=stamp.marks[m._fox.entity_id].remaining
	key(KEY_ENTER)
	await frames(10)
	assert(is_equal_approx(remaining,stamp.marks[m._fox.entity_id].remaining))
	key(KEY_ESCAPE)
	stamp.tick(91.0)
	assert(m._fox.temporary_ability.is_empty() and stamp.marks.is_empty())
	key(KEY_ENTER)
	await process_frame
	await drag(t.stamp_panel._slot.get_global_rect().get_center(),t.stamp_panel._grid.get_child(0).get_global_rect().get_center())
	assert(stamp.current().is_empty() and stamp.rows().size()==1)
	key(KEY_ESCAPE)
	# Test a second implemented module through the real service with a test-only
	# donor (the playable route does not grant FLY for free).
	assert(lamp.record.set_component("ABILITY_SET",{"instances":{"TEST_WING":{"ability_id":"FLY","enabled":true,"protected":false}}}))
	assert(t.module_bank.move_instance(m.actor.entity_id,lamp.entity_id,"TEST_WING",true))
	assert(stamp.load_template("TEST_WING"))
	var cat=m.spawn_entity({"id":"STAMP_TEST_CAT","category":"cat","label":"Кот","material":"FABRIC"},Vector2(630,506),0.0)
	assert(is_instance_valid(cat))
	cat.reparent(m.layer,true)
	m._add_cat_visual(cat)
	assert(stamp.apply(m._fox) and stamp.apply(cat))
	assert(m._fox.can_fly() and cat.can_fly())
	assert(not stamp.unload_template())
	cat.set_stowed(true)
	stamp.tick(91)
	assert(not m._fox.can_fly() and cat.temporary_ability.is_empty() and stamp.marks.is_empty())
	assert(stamp.unload_template())
	assert(stamp.rows().size()==2)
	assert(stamp.load_template("TEST_WING"))
	assert(stamp.apply(m._fox))
	assert(m.commands.undo())
	stamp.tick(.016)
	assert(stamp.current().is_empty() and stamp.rows().size()==2 and not m._fox.can_fly())
	assert(m.commands.redo())
	assert(stamp.current().id=="TEST_WING" and not m._fox.can_fly())
	assert(stamp.unload_template())
	# Returning to a full bank is refused without deleting the held instance.
	assert(stamp.load_template("TEST_WING"))
	var full: Dictionary=m.actor.record.get_component("ABILITY_BANK").instances.duplicate(true)
	var old: Dictionary=full.duplicate(true)
	for i in range(full.size(),64):
		full["CAPACITY_%d"%i]={"ability_id":"GLOW","enabled":true,"protected":false}
	assert(m.actor.record.set_component("ABILITY_BANK",{"instances":full}))
	assert(not stamp.unload_template() and stamp.current().id=="TEST_WING" and stamp.rows().size()==64)
	assert(m.actor.record.set_component("ABILITY_BANK",{"instances":old}))
	assert(stamp.unload_template())
	assert(stamp.load_template("TEST_WING"))
	assert(stamp.apply(m._fox))
	assert(m._place_showcase_tool("stamp",Vector2(650,490),0.0))
	assert(stamp.current().id=="TEST_WING" and m._fox.can_fly())
	assert(m._pick_showcase_tool("stamp"))
	assert(stamp.current().id=="TEST_WING")
	m._fox.set_parameter("alive",false)
	stamp.tick(.016)
	assert(stamp.marks.is_empty() and m._fox.temporary_ability.is_empty())
	assert(stamp.unload_template())
	print("MEADOWS STAMP OK: real donor > scanner > bank > template > real temporary glow > expiry > same bank module")
	m.queue_free()
	await process_frame
	quit(0)

func aim_use(p:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=p
	root.push_input(move,true)
	key(KEY_E)
