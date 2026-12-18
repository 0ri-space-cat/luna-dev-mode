extends SceneTree
# Capture the production scene with regular input, fixed render cadence.
# LUNA_WALK_CAPTURE=/tmp/frames godot --fixed-fps 30 -s res://tools/qa_luna_walk_in_meadows.gd
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow: Node
var destination := OS.get_environment("LUNA_WALK_CAPTURE")
var frame := 0
var facings := {}

func _initialize() -> void:
	call_deferred("_capture")

func _beat(heading: Vector2, length: int, sprint := false) -> void:
	meadow.set_test_input(heading,sprint)
	for i in length:
		await process_frame
		if heading != Vector2.ZERO and meadow.moon.visual_state == "walk":
			facings[meadow.moon.direction] = true
		if not destination.is_empty():
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(destination.path_join("%04d.jpg" % frame),.94) == OK)
		frame += 1

func _capture() -> void:
	if not destination.is_empty():
		assert(DisplayServer.get_name() != "headless")
		assert(DirAccess.make_dir_recursive_absolute(destination) == OK)
	root.size = Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	meadow.actor.position = Vector2(573,453)
	meadow.actor.motion.reset_on_surface(meadow.actor.position,0.0)
	for i in range(12):
		await physics_frame
	await _beat(Vector2.ZERO,12)
	for i in range(8):
		await _beat(Vector2.from_angle(TAU * i / 8.0),24)
		if i in [1,5]:
			await _beat(Vector2.ZERO,8)
	assert(facings.size() == 8)
	await _beat(Vector2.RIGHT,24)
	await _beat(Vector2.RIGHT,24,true)
	assert(meadow.moon.visual_state == "run")
	await _beat(Vector2.LEFT,24)
	await _beat(Vector2.LEFT,18,true)
	assert(meadow.moon.visual_state == "run")
	await _beat(Vector2.ZERO,24)
	assert(meadow.moon.visual_state == "idle")
	for heading: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2(1,-1), Vector2(-1,-1)]:
		meadow.actor.position = Vector2(573,453)
		meadow.actor.motion.reset_on_surface(meadow.actor.position,0.0)
		await _beat(heading,32,true)
		assert(meadow.moon.visual_state == "run")
		assert(meadow.moon._verified_locomotion(meadow.moon.source_key).status == "playtest_f6")
		await _beat(Vector2.ZERO,10)
		assert(meadow.moon.visual_state == "idle")
	print("LUNA WALK MEADOWS OK: 8 travel directions, turns, stops, 2 unchanged profile sprints and 4 trial sprints; %d frames" % frame)
	quit()
