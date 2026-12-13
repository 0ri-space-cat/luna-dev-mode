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
	var donut = world.entities.get_entity("DONUT")
	world.hud.bag_open = true
	_drop(world,donut,_drop_point(world,donut))
	world.hud.bag_open = false
	await _hold(12)
	_aim(world,_art_point(world,"DONUT"))
	_key(world,KEY_E)
	await _hold(42)
	var start: Vector2 = book._drag_sources.cats.get_global_rect().get_center()
	var dest: Vector2 = book._drop_zone.get_global_rect().get_center() + Vector2(0,39)
	_click(world,start,true)
	for j in 35:
		_aim(world,start.lerp(dest,smoothstep(0,34,j)))
		await _hold(1)
	await _hold(15)
	_click(world,dest,false)
	await _hold(36)
	assert(book.installed.DONUT.enabled and book.waves.created.size() == 1)
	await _press("toggle_DONUT")
	_key(world,KEY_ESCAPE)
	await _hold(30)
	_key(world,KEY_ENTER)
	await _hold(32)
	await _press("jump")
	await _hold(12)
	await _press("target")
	await _press("species_player")
	await _press("scope_one")
	var pos := _art_point(world,"LUNA")
	_aim(world,pos)
	await _hold(18)
	_click(world,pos,true)
	_click(world,pos,false)
	await _hold(15)
	await _press("then")
	await _hold(18)
	for j in 13:
		book._controls.gravity_slider.value = .1 * j
		await _hold(2)
	for j in 8:
		book._controls.gravity_slider.value = 1.2 - .1 * j
		await _hold(2)
	await _hold(20)
	await _press("float")
	await _hold(15)
	await _press("install")
	await _hold(10)
	_key(world,KEY_ESCAPE)
	await _hold(12)
	_key(world,KEY_SPACE)
	assert(world.actor.gravity_scale == .5)
	world._driven = true
	world._route_input = Vector2.RIGHT
	await _hold(54)
	world._route_input = Vector2.ZERO
	await _hold(30)
	assert(world.actor.motion.grounded)
	print("YUKI TRANSFER AND JUMP OK ",frame)
	world.queue_free()
	await process_frame
	quit()
