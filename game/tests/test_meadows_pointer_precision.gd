extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var fox
var captures := OS.get_environment("MEADOWS_PRECISION_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _move(point: Vector2, held := false, delta := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = delta
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event,true)


func _button(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event,true)


func _open(tab: String) -> void:
	var target: Rect2 = meadow._hack_pick_rect(fox)
	_move(target.get_center())
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	root.push_input(key,true)
	assert(meadow._target == fox.entity_id and meadow.editor.visible)
	key.pressed = false
	root.push_input(key,true)
	meadow.editor.show_tab(tab)
	await _frames(3)


func _shot(name: String) -> void:
	if not captures.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(captures.path_join(name+".png")) == OK)


func _knob(slider: HSlider) -> Vector2:
	var half := slider.get_theme_icon("grabber").get_width() * .5
	var x := lerpf(half,slider.size.x-half,slider.ratio)
	return slider.get_global_transform_with_canvas() * Vector2(x,slider.size.y*.5)


func _nudge(slider: HSlider, direction: float) -> void:
	var p := _knob(slider)
	var delta := Vector2(2.0 * direction,0.0)
	_move(p)
	_button(p,true)
	_move(p+delta,true,delta)
	_button(p+delta,false)
	await _frames(2)


func _apply() -> void:
	var point: Vector2 = meadow.editor.get_global_transform_with_canvas() * Vector2(226,368)
	_move(point)
	_button(point,true)
	_button(point,false)
	await _frames(2)
	assert(not meadow.editor.visible)


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("MEADOWS_PRECISION_COMPACT") else Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _frames(4)
	fox = meadow._fox
	var luna = meadow.actor
	fox.position = Vector2(525,470)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(628,506)
	luna.motion.reset_on_surface(luna.position,0.0)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	meadow.cam.position_smoothing_enabled = false
	await _frames(10)
	await _open("Физика")
	var fields := ["size","mass","gravity_scale","bounciness"]
	var saved := {}
	for key: String in fields:
		var s := meadow.editor.controls[key] as HSlider
		var initial := s.value
		saved[key] = initial
		await _nudge(s,1.0)
		print("%s %.3f -> %.3f, desired step %.3f" % [key,initial,s.value,s.step])
		var txt := s.get_parent().get_node("ValueInput") as LineEdit
		assert(txt.text == "%.2f" % s.value)
		assert(txt.get_theme_font("font").get_string_size(txt.text,HORIZONTAL_ALIGNMENT_LEFT,-1,
			txt.get_theme_font_size("font_size")).x <= txt.size.x-2,"The hundredths must be visible.")
		assert(is_equal_approx(s.value-initial,s.step),key+": tiny pointer movement should be one useful step")
		if key != "bounciness":
			await _nudge(s,-1.0)
			assert(is_equal_approx(s.value,initial))
			await _nudge(s,1.0)
	await _frames(42)
	await _shot("01-параметры")
	var mass := meadow.editor.controls["mass"] as HSlider
	var mass_box := mass.get_parent().get_node("ValueInput") as LineEdit
	var adjusted := mass.value
	mass.value = mass.max_value
	assert(mass_box.text == "1000.00")
	assert(mass_box.get_theme_font("font").get_string_size(mass_box.text,HORIZONTAL_ALIGNMENT_LEFT,-1,
		mass_box.get_theme_font_size("font_size")).x <= mass_box.size.x-2,"The max mass must fit, too.")
	mass.value = adjusted
	await _apply()
	for key: String in fields:
		assert(float(fox.get_parameter(key)) > float(saved[key]))
	await _open("Поведение")
	var speed := meadow.editor.controls["speed"] as HSlider
	var old_speed := speed.value
	var wheel := InputEventMouseButton.new()
	wheel.position = _knob(speed)
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel,true)
	assert(is_equal_approx(speed.value-old_speed,speed.step),"The mouse wheel can still move a focused handle.")
	wheel.pressed = false
	root.push_input(wheel,true)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel,true)
	assert(is_equal_approx(speed.value,old_speed))
	wheel.pressed = false
	root.push_input(wheel,true)
	await _nudge(speed,1.0)
	assert(is_equal_approx(speed.value-old_speed,speed.step))
	var edge := speed.get_global_transform_with_canvas() * Vector2(speed.size.x-1.0,speed.size.y*.5)
	_move(edge)
	_button(edge,true)
	_button(edge,false)
	assert(is_equal_approx(speed.value,speed.max_value),"The end of the rail still jumps to the limit.")
	var limit := speed.max_value
	await _apply()
	assert(is_equal_approx(float(fox.get_parameter("speed")),limit))
	print("MEADOWS POINTER PRECISION: mouse nudge, restore, extremes, real Save")
	quit(0)
