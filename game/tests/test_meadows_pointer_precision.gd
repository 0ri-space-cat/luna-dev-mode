extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const ArcadeDial = preload("res://scripts/meadows/meadow_arcade_dial.gd")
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
	var key := InputEventMouseButton.new()
	key.button_index = MOUSE_BUTTON_LEFT
	key.position = target.get_center()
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
	assert(not meadow.editor.visible,str(meadow.editor.validation_error)+" "+str(meadow.editor.pending))


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("MEADOWS_PRECISION_COMPACT") else Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _frames(4)
	fox = meadow._fox
	var luna = meadow.actor
	fox.position = Vector2(525,470)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(650,506)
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
		assert(txt.text == ArcadeDial.format(s.value))
		assert(txt.get_theme_font("font").get_string_size(txt.text,HORIZONTAL_ALIGNMENT_LEFT,-1,
			txt.get_theme_font_size("font_size")).x <= txt.size.x-2,"The entire number must be visible.")
		assert(is_equal_approx(s.value-initial,s.step),key+": tiny pointer movement should be one useful step")
		if key != "bounciness":
			await _nudge(s,-1.0)
			assert(is_equal_approx(s.value,initial))
			await _nudge(s,1.0)
	await _frames(42)
	await _shot("01-параметры")
	await _apply()
	for key: String in fields:
		assert(float(fox.get_parameter(key)) > float(saved[key]))
	await _open("Физика")
	await _type("size","1,2")
	await _shot("01-размер-1,2")
	await _apply()
	assert(is_equal_approx(float(fox.get_parameter("size")),1.2))
	await _open("Физика")
	await _type("size","7")
	await _apply()
	assert(is_equal_approx(float(fox.get_parameter("size")),2.0))
	await _open("Физика")
	var huge := _value("size")
	assert(huge.text == "7")
	assert(huge.get_theme_font("font").get_string_size(huge.text,HORIZONTAL_ALIGNMENT_LEFT,-1,
		huge.get_theme_font_size("font_size")).x <= huge.size.x-1.0,"Seven digits and separators must fit.")
	await _frames(42)
	await _shot("02-двойной-размер")
	await _apply()
	await _open("Физика")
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
	await _type("speed","1000000")
	await _apply()
	var top_speed: float = fox.get_parameter("speed")
	assert(is_equal_approx(top_speed,2.7))
	await _open("Физика")
	assert(_value("speed").text == "1\u202F000\u202F000")
	await _type("speed","99999999999999999999999")
	await _apply()
	assert(is_equal_approx(float(fox.get_parameter("speed")),top_speed))
	await _open("Физика")
	assert(_value("speed").text.replace("\u202F","") == "99999999999999999999999")
	await _type("speed","1")
	await _apply()
	var base_run := await _run()
	await _open("Физика")
	await _type("speed","1,2")
	await _apply()
	var modest := await _run()
	assert(modest > base_run * 1.12 and modest < base_run * 1.26,
		"The normal range must give a useful but small physical change.")
	await _open("Физика")
	await _type("speed","1000000")
	await _apply()
	var peak := await _run()
	assert(peak > modest*1.6 and peak < base_run*3.0)
	await _watch_fast_fox()
	await _open("Физика")
	await _type("size","1")
	await _apply()
	assert(is_equal_approx(float(fox.get_parameter("size")),1.0))
	print("MEADOWS ARCADE DIAL: comma input, one decimal, bounded millions, real movement %.2f / %.2f / %.2f px" % [base_run,modest,peak])
	quit(0)


func _value(field: String) -> LineEdit:
	return meadow.editor.controls[field].get_parent().get_node("ValueInput") as LineEdit


func _type(field: String, digits: String) -> void:
	var box := _value(field)
	var at := box.get_global_transform_with_canvas() * (box.size * .5)
	_move(at)
	_button(at,true)
	_button(at,false)
	assert(box.has_focus())
	var select := InputEventKey.new()
	select.keycode = KEY_A
	select.command_or_control_autoremap = true
	select.pressed = true
	root.push_input(select,true)
	select.pressed = false
	root.push_input(select,true)
	assert(box.get_selected_text() == box.text, "Select all must replace the previous value on this platform.")
	for digit in digits:
		var key := InputEventKey.new()
		key.unicode = digit.unicode_at(0)
		key.keycode = digit.unicode_at(0) as Key
		key.pressed = true
		root.push_input(key,true)
		key.pressed = false
		root.push_input(key,true)
	assert(box.text == digits, "The new value must replace the whole field.")
	await _frames(2)


func _run() -> float:
	var start := Vector2(525,470)
	var target := Vector2(688,470)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	fox.position = start
	fox.motion.reset_on_surface(start,0.0)
	meadow.actor.position = target
	meadow.actor.motion.reset_on_surface(target,0.0)
	await _frames(2)
	assert(fox.set_parameter("target_group","LUNA"))
	assert(fox.set_parameter("behavior_mode","CHASE"))
	var before: Vector2 = fox.position
	for i in 12:
		var previous: Vector2 = fox.position
		await physics_frame
		assert(fox.position.distance_to(previous) < 6.0 and fox.motion.grounded and fox.recoveries == 0)
		assert(meadow.Ground.contains(fox.position))
	var distance: float = fox.position.distance_to(before)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	return distance


func _watch_fast_fox() -> void:
	var start := Vector2(427,464)
	var destination := Vector2(661,462)
	fox.position = start
	fox.motion.reset_on_surface(start,0.0)
	meadow.actor.position = destination
	meadow.actor.motion.reset_on_surface(destination,0.0)
	await _frames(105) # The wand reveal should not hide a running pose in the proof.
	assert(fox.set_parameter("behavior_mode","CHASE"))
	var previous_phase: float = meadow._fox_cel._fox_step_phase
	var moving_poses := 0
	for i in 72:
		var before: Vector2 = fox.position
		await physics_frame
		assert(fox.motion.grounded and meadow.Ground.contains(fox.position) and fox.recoveries == 0)
		var tick: float = fox.position.distance_to(before)
		assert(tick < 6.0,"A huge dial number must not become a teleport.")
		var next_phase: float = meadow._fox_cel._fox_step_phase
		var cel_delta := fposmod(next_phase-previous_phase,4.0)
		assert(cel_delta < .39,"The gait must not skip at maximum speed.")
		if tick > 1.0 and cel_delta > 0.0:
			moving_poses += 1
		previous_phase = next_phase
		if i in [9,20,31,42]:
			await _shot("03-бег-%02d" % i)
			# Capturing a rendered frame can advance more fixed ticks at 30
			# render FPS. Resume the next single-tick measurement at its actual phase.
			previous_phase=meadow._fox_cel._fox_step_phase
	assert(moving_poses >= 20)
	assert(fox.position.distance_to(destination) >= fox.foot_radius()+meadow.actor.foot_radius())
	assert(fox.position.distance_to(start) > 125.0)
	# Leave the pursuit radius on the other side: the fox turns, it does not
	# flip its origin, skip cels or stick against Luna.
	var turn_start: Vector2 = fox.position
	var left := Vector2(477,464)
	meadow.actor.position = left
	meadow.actor.motion.reset_on_surface(left,0.0)
	for i in 22:
		var before: Vector2 = fox.position
		await physics_frame
		assert(fox.position.distance_to(before) < 6.0 and fox.motion.grounded and fox.recoveries == 0)
	assert(fox.position.x < turn_start.x-22.0 and meadow._fox_cel.flip_h)
	await _shot("04-разворот")
	assert(fox.set_parameter("behavior_mode","IDLE"))
