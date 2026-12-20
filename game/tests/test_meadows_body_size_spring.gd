extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Spring = preload("res://scripts/meadows/meadow_size_spring.gd")
const Rain = preload("res://scripts/meadows/pink_rain.gd")
const Thermal = preload("res://scripts/skeleton/thermal_reactions_2d.gd")
var scene
var rate := 60
var proof := OS.get_environment("MEADOWS_SIZE_PROOF")
var take := 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int, save := false) -> void:
	for i in count:
		await process_frame
		if save and not proof.is_empty():
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(proof.path_join("frame-%04d.png" % take)) == OK)
			take += 1


func _wave(fps: int, from: float, to: float) -> void:
	var spring := Spring.new(from)
	spring.goal = to
	var sign_ := signf(to - from)
	var peak := 0.0
	for i in fps:
		spring.step(1.0 / fps)
		peak = maxf(peak, sign_ * (spring.value - to) / absf(to - from))
	assert(absf(peak - .081) < .003)
	assert(is_equal_approx(spring.value,to))
	print("spring %d fps, %.2f -> %.2f, overshoot %.2f%%" % [fps,from,to,100.0*peak])


func _set_dial(value: String) -> void:
	var slider := scene.editor.controls["size"] as HSlider
	var field := slider.get_parent().get_node("ValueInput") as LineEdit
	field.text = value
	field.text_changed.emit(value)


func _open(body) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene._hack_pick_rect(body).get_center()
	scene._input(click)
	assert(scene.editor.visible and scene.editor.id == body.entity_id)
	scene.editor.show_tab("Физика")


func _tap_save() -> void:
	var point: Vector2 = scene.editor.get_global_transform_with_canvas() * Vector2(226,368)
	for pressed in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = pressed
		root.push_input(click,true)


func _snap_body(body, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)
	assert(body.set_parameter("behavior_mode","IDLE"))


func _exercise(body, art, growing: bool) -> void:
	if not growing:
		assert(body.set_parameter("size",1.85))
	await _frames(8)
	var before := float(body.get_parameter("size"))
	var radius: float = body.foot_radius()
	var foot: Vector2 = art.position
	var shadow_x: float = art.ground_contact.scale.x
	var saddle: Vector2 = art.saddle_contact()
	_open(body)
	await _frames(ceili(rate * .42), true)
	var ink: Rain = scene._wand_rain
	assert(ink.outline_only and scene._edit_size_outline.visible)
	assert(art.material.get_shader_parameter("rain_inking") != true)
	_set_dial("2.7" if growing else "0.66")
	await _frames(2, true)
	var state: Dictionary = scene._size_springs[body]
	var spring: Spring = state["spring"]
	var start_goal := spring.goal
	assert((start_goal > before) == growing)
	if proof.is_empty():
		# Retarget while it still moves and reverse. Neither position nor
		# velocity is reset by the new request.
		var old_value := spring.value
		var old_speed := spring.velocity
		assert(absf(old_speed) > .05)
		scene._retarget_wand_size(body, before)
		assert(spring.goal == before and spring.value == old_value and spring.velocity == old_speed)
		scene._size_draft = null
		if growing:
			Thermal.apply(body,"PYRO",9)
	var peak := 0.0
	for i in range(ceili(.68 * rate)):
		await _frames(1, true)
		var shown: float = state["shown"]
		var sign_ := 1.0 if growing else -1.0
		peak = maxf(peak, (shown - start_goal) * sign_)
		assert(is_equal_approx(float(body.get_parameter("size")),before) and body.foot_radius() == radius)
		assert(art.position.is_equal_approx(foot), "Standing paw anchor did not drift")
		assert(is_equal_approx(art.ground_contact.scale.x, shadow_x * shown / before))
		assert((art.saddle_contact() - foot).is_equal_approx((saddle - foot) * shown / before))
		assert(scene._edit_size_outline.get_parent() == art)
		assert(art.material.get_shader_parameter("rain_inking") != true)
	if growing and proof.is_empty():
		assert(scene.fire._cues[body].target_bounds.size.x > 0.0)
		Thermal.apply(body,"HYDRO",2)
	assert(peak / absf(start_goal - before) > .072 and peak / absf(start_goal - before) < .087)
	_tap_save()
	if scene.editor.visible:
		await _frames(1)
	assert(not scene.editor.visible, str(scene.editor.validation_error))
	assert(not scene._edit_size_outline.visible)
	assert(not ink.selecting and ink.elapsed < .1 and art.material.get_shader_parameter("rain_inking") != true)
	assert(is_equal_approx(float(body.get_parameter("size")), start_goal))
	assert(not is_equal_approx(body.foot_radius(),radius))
	await _frames(ceili(.32 * rate), true)
	assert(art.material.get_shader_parameter("rain_inking") != true, "Falling strips have not landed yet")
	await _frames(ceili(.58 * rate), true)
	assert(art.material.get_shader_parameter("rain_inking") == true, "Paint the live silhouette after contact")
	await _frames(ceili(.80 * rate), true)
	assert(not scene._size_springs.has(body))
	assert(art.material.get_shader_parameter("rain_inking") != true)
	print("%s %d fps: peak %.2f%%, paws, shadow, saddle, save and ink OK" % [body.entity_id,rate,100.0*peak/absf(start_goal-before)])


func _run() -> void:
	rate = int(OS.get_environment("MEADOWS_SIZE_FPS")) if OS.has_environment("MEADOWS_SIZE_FPS") else 60
	_wave(rate,1.0,2.4)
	_wave(rate,2.4,1.0)
	root.size = Vector2i(1280,800)
	scene = Entry.instantiate()
	scene.qa_turtle_enabled = true
	root.add_child(scene)
	var fox = scene._fox
	var turtle = scene._turtle
	var luna = scene.actor
	scene.cam.position_smoothing_enabled = false
	_snap_body(fox,Vector2(500,465))
	_snap_body(turtle,Vector2(775,540))
	luna.position = Vector2(643,465)
	luna.motion.reset_on_surface(luna.position,0.0)
	await _exercise(fox,scene._fox_cel,true)
	_snap_body(fox,Vector2(805,485))
	_snap_body(turtle,Vector2(507,469))
	await _exercise(turtle,scene._turtle_cel,false)
	var saved := float(turtle.get_parameter("size"))
	var saved_radius: float = turtle.foot_radius()
	_open(turtle)
	_set_dial("1.2")
	await _frames(ceili(rate * .10))
	scene.close_target(false)
	await _frames(ceili(rate * .85))
	assert(is_equal_approx(float(turtle.get_parameter("size")),saved))
	assert(turtle.foot_radius() == saved_radius and not scene._size_springs.has(turtle))
	print("MEADOWS SIZE SPRING OK: staged edits, cancellation and physical state")
	quit()
