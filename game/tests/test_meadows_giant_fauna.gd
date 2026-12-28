extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const DIAL = preload("res://scripts/meadows/meadow_arcade_dial.gd")
const GIANT := preload("res://scripts/meadows/meadow_parameters.gd").GIANT_SIZE
var world
var fox
var captures := OS.get_environment("MEADOWS_GIANT_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _edit_size(raw: float) -> void:
	# Aim at the visible feet, not the giant's off-screen head.
	var point: Vector2 = root.get_canvas_transform() * fox.global_position
	assert(world._open_ordinary_item(point) and world._target == fox.entity_id)
	world.editor.show_tab("Физика")
	var size := world.editor.controls["size"] as HSlider
	var field := size.get_parent().get_node("ValueInput") as LineEdit
	field.text = str(int(raw))
	field.text_changed.emit(field.text)
	assert(is_equal_approx(float(world.editor.pending["size"]),raw))
	world.editor.submitted.emit(fox.entity_id, world.editor.pending.duplicate())
	assert(not world.editor.visible,str(world.editor.validation_error))


func _capture(name: String) -> void:
	if not captures.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(captures.path_join(name+".png")) == OK)


func _test() -> void:
	Engine.physics_ticks_per_second = 30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	root.size = Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	world = Entry.instantiate()
	root.add_child(world)
	await _ticks(4)
	fox = world._fox
	var luna = world.actor
	assert(fox.set_parameter("behavior_mode","IDLE"))
	fox.position = Vector2(550,390)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(764,395)
	luna.motion.reset_on_surface(luna.position,0.0)
	world.cam.position_smoothing_enabled = false
	await _ticks(5)
	var normal_zoom: Vector2 = world.cam.zoom
	var original_radius: float = fox.foot_radius()
	var original_scale: float = world._fox_cel.scale.x
	assert(fox.can_set_size(GIANT),"A giant must fit on the actual central bank.")
	var actual: Array[float] = []
	for n: float in [20.0, 100.0, 100000.0, 1000000.0]:
		_edit_size(n)
		await _ticks(25) # Compare the bodies after the colored rain has cleared.
		actual.append(fox.body_size)
		await _capture("Шкала-" + str(int(n)))
	assert(actual[0] >= 3.5 and actual[1] >= 4.5, "A few dozen or a hundred should already make a giant.")
	assert(actual[0] + .7 < actual[1] and actual[1] + .5 < actual[2] and actual[2] + .35 < actual[3])
	assert(actual[3] == GIANT)
	for id: String in ["speed", "mass", "gravity_scale", "bounciness"]:
		var policy := DIAL.rule(world.parameters.get_spec("fox",id))
		assert(DIAL.response(1.0,policy) < DIAL.response(1.2,policy))
		assert(DIAL.response(20.0,policy) < DIAL.response(100000.0,policy))
		assert(DIAL.response(100000.0,policy) < DIAL.response(1000000.0,policy))
		assert(DIAL.response(1000000.0,policy) == DIAL.response(DIAL.numeric("9".repeat(256)),policy))
	assert(DIAL.display("9".repeat(256)).replace("\u202F","").length() == 256)
	print("Open meadow scale for 20 / 100 / 100000 / 1000000: ", actual)
	await _ticks(100)
	assert(fox.get_parameter("size") == GIANT and fox.recoveries == 0 and fox.motion.grounded)
	assert(is_equal_approx(fox.foot_radius()/original_radius,GIANT),"The giant owns a real footprint.")
	assert(is_equal_approx(world._fox_cel.scale.x/original_scale,GIANT),"Its art and footprint agree.")
	var art: Sprite2D = world._fox_cel
	var painted := art.get_global_transform_with_canvas() * art.get_rect()
	var feet: Vector2 = root.get_canvas_transform() * fox.global_position
	var view_size: Vector2 = root.get_visible_rect().size
	assert(root.get_visible_rect().has_point(feet))
	assert(painted.size.x < view_size.x * .85 and painted.size.y < view_size.y * .96,
		"The largest fox must still leave visible countryside, not fill the viewport: " + str(painted.size))
	await _capture("01-гигант-на-поляне")
	# Point at the actual visible paws, not a debug indicator or the off-screen head.
	var mouse := InputEventMouseMotion.new()
	mouse.position = feet
	root.push_input(mouse, true)
	world._step_target_preview(feet, 0.0)
	assert(world._target_preview_id == fox.entity_id and world._target_preview.visible)
	var stroke: float = world._target_preview.material.get_shader_parameter("stroke_width_px")
	assert(stroke > 14.0 and stroke <= 16.0, "A giant's preview should have a thicker, bounded stroke")
	await _capture("01-гигант-выделение")


	var before: Vector2 = fox.position
	assert(fox.set_parameter("target_group","LUNA"))
	assert(fox.set_parameter("behavior_mode","CHASE"))
	var peak_shake := 0.0
	for i in 55:
		var step: Vector2 = fox.position
		await physics_frame
		assert(fox.position.distance_to(step) < 6.0 and fox.motion.grounded and fox.recoveries == 0)
		assert(world.Ground.contains(fox.position))
		peak_shake = maxf(peak_shake,absf(world.cam.offset.y) * world.cam.zoom.y)
	assert(fox.position.x > before.x + 4.0)
	assert(peak_shake > 3.0, "A real giant footfall should shake the world by more than the old maximum: %s" % peak_shake)
	assert(fox.position.distance_to(luna.position) >= fox.foot_radius()+luna.foot_radius())
	assert(fox.set_parameter("behavior_mode","IDLE"))
	await _capture("02-гигант-шаг")
	var wide: Vector2 = world.cam.zoom
	assert(wide.x < normal_zoom.x)
	assert(world.utility_artifacts.configure_camera("LOCKED",""))
	_edit_size(1.0)
	await _ticks(25)
	assert(world.cam.zoom.is_equal_approx(wide))
	assert(world.utility_artifacts.configure_camera("FOLLOW",""))
	await _ticks(100)
	assert(fox.get_parameter("size") == 1.0 and is_equal_approx(fox.foot_radius(),original_radius))
	assert(world.cam.zoom.is_equal_approx(normal_zoom))
	await _capture("03-лиса-снова-обычная")
	# A giant candidate at this closer position must keep the typed
	# million but take only the largest real footprint that can fit.
	fox.position = Vector2(550,390)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(633,390)
	luna.motion.reset_on_surface(luna.position,0.0)
	await _ticks(5)
	var before_fit: Vector2 = fox.position
	assert(not fox.can_set_size(GIANT))
	var local_actual: Array[float] = []
	for n: float in [20.0, 100.0, 100000.0, 1000000.0]:
		_edit_size(n)
		await _ticks(4)
		local_actual.append(fox.body_size)
	assert(local_actual[0] < local_actual[1] and local_actual[1] < local_actual[2] and local_actual[2] < local_actual[3],
		"Big inputs still need to differ when Luna limits the available room.")
	print("Close meadow scale for 20 / 100 / 100000 / 1000000: ", local_actual)
	var fitted: float = fox.body_size
	assert(fitted > 2.0 and fitted < GIANT and fox.position.distance_to(before_fit) < .02)
	assert(fox.position.distance_to(luna.position) >= fox.foot_radius()+luna.foot_radius())
	assert(not fox.can_set_size(fitted + .02), "The bounded response uses all available room")
	assert(world._open_ordinary_item(root.get_canvas_transform() * fox.global_position))
	world.editor.show_tab("Физика")
	var fit_slider := world.editor.controls["size"] as HSlider
	var fit_label := fit_slider.get_parent().get_node("ValueInput") as LineEdit
	assert(fit_label.text == "1\u202F000\u202F000", "The player still sees the number they entered")
	world.close_target()
	print("Camera shake peak: ", peak_shake, "; locally fitted size: ", fitted)
	print("MEADOWS GIANT FAUNA OK: maximum size has a real footprint, leaves room on screen, can walk and shrink again")
	quit(0)
