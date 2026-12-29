extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var proof := OS.get_environment("MEADOWS_CONTACT_REWIND_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _key_e() -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_E
		event.pressed = pressed
		root.push_input(event,true)


func _place(body: Node, at: Vector2) -> void:
	body.position = at
	body.motion.reset_on_surface(at,0.0)


func _capture(name: String) -> void:
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name+".png")) == OK)


func _test() -> void:
	root.size = Vector2i(1280,800)
	var world = Entry.instantiate()
	world.qa_legacy_rewind_motion=true
	root.add_child(world)
	await _ticks(4)
	var luna = world.actor
	var fox = world._fox
	var rewind = world.utility_artifacts.rewind_motion
	assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(world.hud.activate_tool("time-button"))
	var origin := Vector2(585,460)
	var touch := origin + Vector2(luna.foot_radius()+fox.foot_radius()-.4,0)
	_place(luna,origin)
	_place(fox,touch)
	# Reset only when setting test fixture positions, before any player input.
	rewind.discard_interval()
	await _ticks(320)
	assert(luna.position.is_equal_approx(origin) and fox.position.is_equal_approx(touch))
	assert(not rewind.history.preview(rewind.WINDOW).is_empty())
	var drop := origin+Vector2(-56,-36)
	assert(world._place_showcase_tool("time-button",drop,0.0))
	assert(rewind.history.available_samples() == 0,"Dropping the button breaks its local history.")
	await _ticks(60)
	assert(world._pick_showcase_tool("time-button"))
	assert(not rewind.rewind(world))
	assert(not is_instance_valid(rewind.last_fx) and luna.position.is_equal_approx(origin),
		"Picking the button up cannot rewind into its previous period of ownership.")
	await _ticks(325)
	world.set_test_input(Vector2.LEFT)
	await _ticks(38)
	world.set_test_input(Vector2.ZERO)
	await _ticks(9)
	assert(luna.position.distance_to(origin) > 22.0)
	var past: Dictionary = rewind.history.preview(rewind.WINDOW)["world"]
	var current: Dictionary = rewind._capture(world)
	assert(rewind._accept(world,past,current),"A valid resting contact must be accepted.")
	var bad: Dictionary = past.duplicate(true)
	bad.bodies[fox.entity_id]["position"] = origin + Vector2(5,0)
	assert(not rewind._accept(world,bad,current),"An actual intersection still cannot be restored.")
	await _capture("01-до-отката")
	assert(rewind.rewind(world))
	assert(is_instance_valid(rewind.last_fx) and luna.position.distance_to(origin) < 1.0)
	assert(fox.position.distance_to(touch) < 1.0 and fox.motion.grounded)
	assert(rewind.history.cooldown_remaining > 0.0)
	await _ticks(9)
	await _capture("02-обратный-след")
	var cooldown: float = rewind.history.cooldown_remaining
	assert(world._place_showcase_tool("time-button",drop,0.0))
	await _ticks(65)
	assert(rewind.history.cooldown_remaining < cooldown-.8 and rewind.history.available_samples() == 0)
	print("MEADOWS LEGACY CONTACT PRIMITIVE OK: resting contact restores, hard overlap rejected, no stale ownership window and cooldown keeps ticking")
	quit(0)
