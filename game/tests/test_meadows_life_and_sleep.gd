extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var capture := OS.get_environment("MEADOWS_LIFE_CAPTURE")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _move(body, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)


func _capture(name: String) -> void:
	if capture.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(capture.path_join(name + ".png")) == OK)


func _open(body) -> void:
	assert(meadow._open_ordinary_item(meadow._hack_pick_rect(body).get_center()))
	assert(meadow._target == body.entity_id)
	meadow.editor.show_tab("Общее")


func _toggle(body, id: String, enabled: bool) -> void:
	_open(body)
	assert(meadow.editor.controls.has(id), id + " for " + body.entity_id)
	meadow.editor.controls[id].button_pressed = enabled
	assert(meadow.editor.pending.get(id) == enabled)
	assert(meadow.commit_target(body.entity_id, meadow.editor.pending))
	assert(body.get_parameter(id) == enabled)


func _assert_fox_contact(body, art) -> void:
	if body.record.category != "fox" or art._rest_frame <= 0:
		return
	# Look at the opaque contour of the tucked paws, ignoring the tail.
	var image: Image = art.texture.get_image()
	var row := -1
	for y in range(image.get_height() - 1, 0, -1):
		for x in range(190, 230):
			if image.get_pixel(x, y).a > .5:
				row = y
				break
		if row >= 0:
			break
	assert(row >= 0 and body.motion.grounded)
	var art_y := float(row) + .5 - image.get_height() * .5 + float(art.offset.y)
	var relative_ground: float = art.position.y + art_y * art.scale.y
	assert(absf(relative_ground - 2.0 * body.body_size) <= .7, "Fox paws stepped off the ground in rest cel %d: %.2f" % [art._rest_frame, relative_ground])
	assert(art.ground_contact.scale.x >= art._standing_contact_scale.x)


func _sleep_check(body, file: String) -> void:
	var art = meadow._visual_for_target(body.entity_id)
	_open(body)
	assert(meadow.editor.controls.has("max_health") and not meadow.editor.controls.has("health"))
	meadow.close_target()
	var ridge: Vector2 = body.position
	var size_before: float = body.get_parameter("size")
	var hp_before: int = body.get_parameter("health")
	_toggle(body, "asleep", true)
	var settle: Array[int] = []
	for i in 45:
		await physics_frame
		var stage: int = art._rest_frame
		_assert_fox_contact(body, art)
		if stage > 0 and not settle.has(stage):
			settle.append(stage)
			if stage < art.REST_CEL:
				await _capture(file + "-settle-" + str(stage))
	assert(settle == [1,2,3,4], str(settle))
	assert(body.position.distance_to(ridge) < .02 and body.get_parameter("alive"))
	assert(body.get_parameter("size") == size_before and body.get_parameter("health") == hp_before)
	assert(art.pose == "sleep" and art.cel_index == art.REST_CEL)
	assert(art._sleep_marks.any(func(mark): return mark.visible and mark.self_modulate.a > .55))
	var rest_frame: Texture2D = art.texture
	await _capture(file)
	_toggle(body, "asleep", false)
	var wake: Array[int] = []
	for i in 26:
		await physics_frame
		var stage: int = art._rest_frame
		_assert_fox_contact(body, art)
		if stage < art.REST_CEL and not wake.has(stage):
			wake.append(stage)
	assert(wake == [3,2,1,0], str(wake))
	assert(art.pose != "sleep" and art.texture != rest_frame)
	assert(art._sleep_marks.all(func(mark): return not mark.visible))
	# Test the independent timed path: damage rouses a temporary sleeper;
	# it doesn't silently clear the permanent setting above.
	assert(body.try_fall_asleep(.25))
	await _ticks(9)
	assert(art.pose == "settle" and art._rest_frame > 0)
	body.take_nonlethal_damage(4)
	await _ticks(3)
	assert(art.pose != "sleep" and body.get_parameter("health") == hp_before - 4)
	assert(body.try_fall_asleep(.11))
	await _ticks(18)
	assert(art._rest_frame == 0)
	body.heal_body(4)
	assert(body.get_parameter("health") == hp_before)


func _test() -> void:
	root.size = Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _ticks(3)
	var fox = meadow._fox
	var luna = meadow.actor
	meadow.cam.position_smoothing_enabled = false
	_move(luna, Vector2(625,474))
	_move(fox, Vector2(698,474))
	assert(fox.set_parameter("behavior_mode","IDLE"))
	await _ticks(5)
	await _capture("01-fox-awake")
	await _sleep_check(fox, "02-fox-sleep")
	await _capture("03-fox-awake")
	assert(meadow._fox_cel.set_coat_palette(&"glacier"))
	_toggle(fox,"asleep",true)
	await _ticks(38)
	assert(meadow._fox_cel._fox_material.get_shader_parameter("coat_mask") == meadow._fox_cel._rest_mask)
	await _capture("04-fox-colored")
	_toggle(fox,"asleep",false)
	# Exercise the exact Catalog summoning path, not the debug turtle.
	var summons = meadow.utility_artifacts.summons
	assert(meadow.hud.activate_tool("catalog"))
	assert(summons.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,
		"portrait":meadow.TURTLE_CELS[0]},"original",Vector2(530,463)))
	var rain = summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH + .01)
	await _ticks(3)
	var turtle = meadow.entities.get_entity(summons.live_id)
	assert(is_instance_valid(turtle) and turtle.record.category == "turtle")
	assert(meadow.hud.activate_tool("wand"))
	assert(turtle.set_parameter("behavior_mode","IDLE"))
	await _capture("05-turtle-awake")
	await _sleep_check(turtle, "05-turtle-sleep")
	# Natural fauna can be revived during their brief blink window.
	_toggle(fox,"asleep",true)
	_toggle(fox,"alive",false)
	assert(fox.is_in_early_revival_window() and not fox._can_act())
	await _ticks(13)
	assert(meadow._fox_cel._sleep_marks.all(func(mark): return not mark.visible))
	await _capture("06-fox-life-off")
	# Let the visible phase come back before aiming the wand again.
	for i in 45:
		if fox.visible:
			break
		await physics_frame
	_toggle(fox,"alive",true)
	assert(fox._can_act() and not fox.get_parameter("asleep") and is_zero_approx(fox.death_remaining))
	await _ticks(3)
	assert(meadow._fox_cel.pose != "sleep")
	var origin: Vector2 = turtle.birth_point
	assert(origin == Vector2(530,463))
	_move(turtle, origin - Vector2(31,0))
	_toggle(turtle,"alive",false)
	turtle.death_remaining = .025 # Don't idle for three minutes in a regression test.
	await _ticks(5)
	assert(turtle._can_act() and turtle.position.distance_to(origin) < 1.0)
	# Max HP edits must change the actual denominator without healing current HP.
	fox.take_nonlethal_damage(29)
	_open(fox)
	var health := meadow.editor.controls["max_health"] as Range
	assert(is_instance_valid(health))
	health.value = 140
	assert(meadow.commit_target(fox.entity_id, meadow.editor.pending))
	assert(fox.get_parameter("health") == 71 and fox.get_parameter("max_health") == 140)
	fox.heal_body(300)
	assert(fox.get_parameter("health") == 140)
	print("MEADOWS LIFE AND SLEEP OK: real fox and Catalog turtle sleep/wake, timed recovery, brief revival, health capacity")
	quit(0)
