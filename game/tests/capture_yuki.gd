extends "res://tests/test_meadows_notebook.gd"
## Live F6 capture. Set YUKI_FRAMES to a writable directory, use --fixed-fps 30.
var world: Node
var book: Control
var frame := 0


func _hold(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw
		var folder := OS.get_environment("YUKI_FRAMES")
		if not folder.is_empty():
			root.get_texture().get_image().save_jpg(folder.path_join("f%04d.jpg" % frame),.95)
		frame += 1
		await process_frame


func _press(id: String) -> void:
	var button: Button = book._controls[id]
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	await _hold(4)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)
		await _hold(2)
	print(id," ",book.mode," ",frame)


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	book = world.notebook
	assert(world.hud.activate_tool("laptop"))
	await _hold(12)
	_key(world,KEY_ENTER)
	await _hold(30)
	await _press("jump")
	await _hold(16)
	await _press("target")
	var pos := _art_point(world,"LUNA")
	_aim(world,pos)
	await _hold(18)
	_click(world,pos,true)
	_click(world,pos,false)
	await _hold(17)
	await _press("then")
	await _hold(16)
	await _press("float")
	await _press("code")
	await _hold(25)
	await _press("done")
	await _press("install")
	await _hold(15)
	_key(world,KEY_ESCAPE)
	await _hold(8)
	_key(world,KEY_SPACE)
	await _hold(20)
	world._driven = true
	world._route_input = Vector2.RIGHT
	await _hold(40)
	world._route_input = Vector2.ZERO
	assert(world.actor.gravity_scale == 0)
	_key(world,KEY_ENTER)
	await _hold(20)
	await _press("toggle_BOOK")
	_key(world,KEY_ESCAPE)
	await _hold(28)
	assert(world.actor.motion.grounded)
	_key(world,KEY_ENTER)
	await _hold(12)
	await _press("cats")
	await _hold(24)
	await _press("install")
	await _hold(9)
	_key(world,KEY_ESCAPE)
	await _hold(91)
	print("CATS ",book.waves.created," FRAMES ",frame)
	assert(book.waves.created.size() == 3)
	world.queue_free()
	await process_frame
	quit()
