extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const FOX := "MEADOWS_FOX"

func hack(meadow:Node,body:Node)->void:
	var aim:=InputEventMouseMotion.new()
	aim.position=meadow._hack_pick_rect(body).get_center()
	meadow._input(aim)
	for down:bool in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_Z
		event.physical_keycode=KEY_Z
		event.pressed=down
		meadow._input(event)


func _initialize() -> void:
	call_deferred("_test")


func _place(body, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)


func _test() -> void:
	var meadow = Entry.instantiate()
	meadow.qa_turtle_enabled = true
	root.add_child(meadow)
	await physics_frame
	var actor = meadow.actor
	var fox = meadow.entities.get_entity(FOX)
	var turtle = meadow.entities.get_entity("MEADOWS_TURTLE")
	# The live scene's northern edge is directly behind the fox.
	var start := Vector2(746, 149)
	_place(fox, start)
	_place(actor, start + Vector2(0, 58))
	hack(meadow,fox)
	assert(meadow._target == FOX and meadow.editor.visible)
	assert(meadow.commit_target(FOX, {"behavior_mode":"IDLE"}))
	for i: int in 70: await physics_frame
	assert(fox.position.distance_to(start) < 1.0, "IDLE must stay put")
	hack(meadow,fox)
	assert(meadow._target == FOX and meadow.editor.visible)
	assert(meadow.commit_target(FOX, {"behavior_mode":"FLEE","target_group":"LUNA"}))
	for i: int in 100: await physics_frame
	var capture := OS.get_environment("MEADOWS_FLEE_CAPTURE")
	if not capture.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture) == OK)
	print("FLEE displacement: ", fox.position - start)
	assert(absf(fox.position.x - start.x) > 30.0, "FLEE must escape sideways when the bank blocks the direct path")
	assert(fox.position.distance_to(actor.position) > start.distance_to(actor.position) + 10.0,
		"Escape must actually increase the gap")
	assert(meadow.Ground.contains(fox.position) and fox.motion.grounded, "FLEE must not leave the playable bank")
	# "По ситуации" must react to the selected kind in its relation cards,
	# not simply default to Luna even when she's closer than the turtle.
	_place(fox, start)
	_place(turtle, start + Vector2(0, 60))
	assert(turtle.set_parameter("behavior_mode", "IDLE"))
	_place(actor, start + Vector2(-48, 0))
	hack(meadow,fox)
	assert(meadow._target == FOX and meadow.editor.visible)
	assert(meadow.commit_target(FOX, {"behavior_mode":"AUTO","relationship_cards":{"turtle":"AFRAID"}}))
	for i: int in 10: await physics_frame
	assert(fox.brain.last_resolved_mode == "FLEE" and fox.brain.last_target_id == turtle.entity_id,
		"AUTO should flee from the turtle, not Luna")
	for i: int in 90: await physics_frame
	print("AUTO displacement: ", fox.position - start)
	assert(absf(fox.position.x - start.x) > 30.0 and fox.motion.grounded,
		"AUTO flight must use the same safe detour")
	print("MEADOWS BEHAVIOR MODES OK")
	meadow.queue_free()
	await process_frame
	quit(0)
