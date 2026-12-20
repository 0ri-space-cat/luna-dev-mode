extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _key(scene: Node, code: Key, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.shift_pressed = shift
	scene._input(event)


func _capture(path: String, file: String) -> void:
	if path.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path + "/" + file + ".png") == OK)


func _grounded(body: Node) -> void:
	for i in 100:
		if body.motion.grounded:
			break
		await physics_frame
	assert(body.motion.grounded)


func _check_idle(scene: Node, fox: Node, visual: Sprite2D) -> void:
	var path := OS.get_environment("MEADOWS_WORLD_FOX_BLINK")
	fox.set_parameter("ai_enabled",false)
	await _grounded(fox)
	# Let the pose enter idle before fixing its registration baseline.
	for i in 8:
		await physics_frame
	visual.phase = visual.blink_period - .9
	var anchor := visual.transform
	var source_offset := visual.offset
	var tail_at_start: float = visual.tail_phase
	var seen := false
	var opened := false
	var crop := Rect2i()
	if not path.is_empty():
		var feet := Vector2i(visual.get_global_transform_with_canvas().origin)
		crop = Rect2i(feet - Vector2i(120,119),Vector2i(240,155))
	for i in 78:
		await physics_frame
		assert(not scene.editor.visible and visual.pose == "idle")
		assert(visual.texture == visual.cels[0] and visual.cel_index == 0)
		assert(visual.transform.is_equal_approx(anchor) and visual.offset.is_equal_approx(source_offset))
		var eyelid: float = visual._fox_material.get_shader_parameter("eyelid")
		if eyelid > .99:
			seen = true
		if seen and eyelid == 0.0:
			opened = true
		if not path.is_empty() and i % 2 == 0:
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image().get_region(crop)
			assert(shot.save_png(path.path_join("%04d.png" % (i >> 1))) == OK)
	assert(seen and opened and visual.tail_phase > tail_at_start)
	fox.set_parameter("ai_enabled",true)


func _test() -> void:
	var qa := OS.get_environment("MEADOWS_LIVE_FOX_QA")
	if not qa.is_empty() or not OS.get_environment("MEADOWS_WORLD_FOX_BLINK").is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	assert(not is_instance_valid(scene.entities.get_entity("MEADOWS_TURTLE")))
	var fox = scene.entities.get_entity("MEADOWS_FOX")
	var visual = scene._fox_cel
	assert(fox.get_parameter("alive") and not fox.get_parameter("rideable") and not fox.get_parameter("pickable"))
	var motions := {}
	var frames := {}
	var top := 0.0
	var proof := false
	for i in 275:
		await physics_frame
		motions[visual.pose] = true
		frames[visual.cel_index] = true
		if float(visual._fox_material.get_shader_parameter("eyelid")) > .5:
			assert(visual.cel_index == 0 and visual.texture == visual.cels[0])
		top = maxf(top,fox.motion.elevation)
		if not proof and fox.motion.elevation > 13.0:
			proof = true
			await _capture(qa,"прыжок")
	assert(top > 15.0 and motions.has("sniff") and motions.has("leap") and motions.has("land"))
	assert(frames.size() == 3 and visual.tail_phase > 1.0)
	await _check_idle(scene,fox,visual)
	await _grounded(fox)
	scene.actor.position = fox.position - Vector2(26,0)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene.moon.direction = &"east"
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene._hack_pick_rect(fox).get_center()
	scene._input(click)
	assert(scene.editor.visible and scene._target == "MEADOWS_FOX")
	assert(fox.can_edit_parameter("run_up_distance") and fox.can_edit_parameter("pounce_power"))
	assert(not scene.commit_target("MEADOWS_FOX",{"pounce_power":.8}))
	assert(not scene.commit_target("MEADOWS_FOX",{"run_up_distance":18.0}))
	assert(scene.commit_target("MEADOWS_FOX",{
		"ai_enabled":false,"rideable":true,"pickable":true,
	}))
	assert(fox.get_parameter("rideable") and fox.get_parameter("pickable"))
	await physics_frame
	_key(scene,KEY_R)
	assert(scene.actor.is_riding() and fox._rider == scene.actor)
	assert(not scene.actor.try_pick_up(fox), "No carrying the mount while riding.")
	var unchanged_rider_scale: float = scene.actor.body_size
	var mount_start: Vector2 = fox.position
	scene.set_test_input(Vector2(.85,.2))
	for i in 32:
		await physics_frame
	assert(fox.position.distance_to(mount_start) > 5.0 and scene.actor.position.is_equal_approx(fox.position))
	await process_frame
	assert(scene.moon.visual_state == "fox_ride")
	assert(scene.actor.body_size == unchanged_rider_scale and is_equal_approx(scene.moon._sprite.scale.x,177.0 / 370.0 * unchanged_rider_scale))
	assert(visual._rider_foreground.visible and visual._rider_foreground.texture == visual.texture)
	var mount_knee := Vector2(267,562) if visual.flip_h else Vector2(333,562)
	var actual_knee: Vector2 = scene.moon._sprite.position + mount_knee * scene.moon._sprite.scale
	assert(actual_knee.distance_to(visual.saddle_contact()) < 1.0, "Rider's knee contact must follow the actual animated back.")
	await _capture(qa,"верхом")
	scene.set_test_input(Vector2.ZERO)
	_key(scene,KEY_F)
	assert(scene.actor.is_riding(), "F does not dismount.")
	_key(scene,KEY_R)
	assert(not scene.actor.is_attached() and not fox.has_passenger())
	await physics_frame
	await physics_frame
	assert(not visual._rider_foreground.visible and scene.actor.body_size == unchanged_rider_scale)
	await _grounded(scene.actor)
	scene.actor.position = fox.position - Vector2(26,0)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene.moon.direction = &"east"
	assert(fox.set_parameter("rideable",false))
	_key(scene,KEY_R)
	_key(scene,KEY_R,true)
	assert(not scene.actor.has_passenger() and not scene.actor.is_riding(), "R does not fall back to carrying.")
	_key(scene,KEY_F)
	assert(fox.is_carried_by(scene.actor) and not scene.actor.is_riding())
	assert(fox.set_parameter("rideable",true))
	assert(not fox.try_board(scene.actor), "No mounting the fox while it is carried.")
	var carry_start: Vector2 = fox.position
	scene.set_test_input(Vector2(.85,.2))
	for i in 30:
		await physics_frame
	assert(fox.position.distance_to(carry_start) > 8.0 and fox.position.is_equal_approx(scene.actor.position))
	assert(scene.moon.visual_state == "fox_carry" and visual.pose == "held" and not scene._fox_contact.visible)
	await _capture(qa,"на-руке")
	_key(scene,KEY_I)
	assert(scene.hud.bag_open and fox.is_carried_by(scene.actor))
	await _capture(qa,"Лисичка и рюкзак")
	_key(scene,KEY_I)
	assert(not scene.hud.bag_open and fox.is_carried_by(scene.actor))
	scene.set_test_input(Vector2.ZERO)
	_key(scene,KEY_R)
	assert(fox.is_carried_by(scene.actor), "R does not release a carried creature.")
	_key(scene,KEY_F)
	assert(not scene.actor.has_passenger() and not fox.is_attached())
	await _grounded(fox)
	assert(scene.entities.get_entity("MEADOWS_FOX") == fox and scene.map_points()["MEADOWS_FOX"]["position"] == fox.position)
	print("MEADOWS LIVE FOX OK — sniff, gait, blink, tail, physical pounce, TAB common fields, E ride/steer/release, F right-hand carry/release")
	scene.queue_free()
	await process_frame
	quit(0)
