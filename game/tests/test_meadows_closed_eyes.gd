extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var scene
var proof := OS.get_environment("MEADOWS_EYES_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _key(code: Key, echo := false, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	event.ctrl_pressed = ctrl
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _shot(name: String) -> Image:
	if proof.is_empty():
		return null
	await RenderingServer.frame_post_draw
	var still := root.get_texture().get_image()
	assert(still.save_png(proof.path_join(name + ".png")) == OK)
	return still


func _mean_chroma(frame: Image, rect: Rect2i) -> float:
	var sum := 0.0
	for y in range(rect.position.y,rect.end.y,3):
		for x in range(rect.position.x,rect.end.x,3):
			var px := frame.get_pixel(x,y)
			sum += maxf(px.r,maxf(px.g,px.b))-minf(px.r,minf(px.g,px.b))
	return sum / (ceili(rect.size.x/3.0) * ceili(rect.size.y/3.0))


func _check_bestiary() -> void:
	scene = Entry.instantiate()
	root.add_child(scene)
	var fox = scene._fox
	fox.hide()
	await _ticks(4)
	var tools = scene.utility_artifacts
	assert(not tools._encountered.has("fox"))
	_eye_key(true)
	assert(not scene.observer.luna_eyes_open)
	fox.show()
	await _ticks(22)
	assert(not tools._encountered.has("fox"), "A fox entering view while Luna's eyes are closed is not a sighting.")
	assert(scene.hud.activate_tool("bestiary"))
	_key(KEY_ENTER)
	assert(tools.field_guide.visible and not tools._encountered.has("fox"))
	_key(KEY_ESCAPE)
	_eye_key(false)
	await _ticks(22)
	assert(scene.observer.luna_eyes_open and tools._encountered.has("fox"))
	_eye_key(true)
	_key(KEY_ENTER)
	assert(tools.field_guide.visible and tools._encountered.has("fox"))
	print("MEADOWS BESTIARY SIGHT OK: closed eyes do not discover, open eyes discover, known entries persist")
	scene.queue_free()
	await process_frame


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("EYES_COMPACT") else Vector2i(1280,800)
	await _check_bestiary()
	scene = Entry.instantiate()
	root.add_child(scene)
	await _ticks(30)
	var still_open := await _shot("01-открыты")
	assert(scene.observer.luna_eyes_open and not scene._eye_filter.visible)
	_key(KEY_V,false,true)
	assert(scene.observer.luna_eyes_open, "Ctrl+V isn't the eye control")
	_key(KEY_M)
	assert(scene.hud.map_large)
	_key(KEY_V)
	assert(scene.observer.luna_eyes_open)
	_key(KEY_M)
	_eye_key(true)
	assert(not scene.observer.luna_eyes_open)
	_eye_key(true,true)
	await _ticks(4)
	assert(not scene.observer.luna_eyes_open and scene._eye_filter.visible)
	assert(scene._eye_clock > 0.0 and scene._eye_clock < 1.0)
	var focal := Transform2D(root.get_canvas_transform())
	await _ticks(24)
	assert(is_equal_approx(scene._eye_clock,1.0))
	assert(root.get_canvas_transform().is_equal_approx(focal))
	var still_closed := await _shot("02-закрыты")
	if still_closed != null:
		var view := still_closed.get_size()
		var world_rect := Rect2i(Vector2i(view.x/3,view.y/3),Vector2i(view.x/2,view.y/3))
		var k := float(view.x) / 1280.0
		var hud_rect := Rect2i(Vector2i(Vector2(255,88)*k),Vector2i(Vector2(40,4)*k))
		assert(_mean_chroma(still_open,world_rect) > .1)
		assert(_mean_chroma(still_closed,world_rect) < .012)
		assert(_mean_chroma(still_open,hud_rect) > .35)
		assert(_mean_chroma(still_closed,hud_rect) < .009)
	assert(scene.moon._sprite.texture == scene.moon.SOUTH_BLINK)
	var point: Vector2 = scene.actor.global_position
	assert(not scene.observer.evaluate(scene.actor,null,point)["luna_eyes"])
	scene.set_test_input(Vector2.LEFT)
	await _ticks(15)
	assert(scene.actor.global_position.x < point.x - 4.0)
	scene.set_test_input(Vector2.ZERO)
	await _ticks(15)
	# The physical lens remains selected; only readable marks depend on Luna's eyes.
	assert(scene.hud.activate_tool("prism"))
	await _ticks(16)
	assert(scene._prism_glass.visible)
	var sign = scene.get_node("PrismInscriptions").get_child(0)
	assert(not sign.visible)
	_eye_key(false)
	assert(scene.observer.luna_eyes_open)
	await _ticks(28)
	assert(not scene._eye_filter.visible and is_zero_approx(scene._eye_clock))
	assert(sign.visible and scene.observer.evaluate(scene.actor,null,scene.actor.global_position)["luna_eyes"])
	assert(scene.hud.activate_tool("wand"))
	_eye_key(true)
	await _ticks(16)
	scene.hud.surveying = true
	assert(scene.open_target("MANA"))
	await _ticks(12)
	assert(scene.editor.visible and not scene.observer.luna_eyes_open)
	assert(scene._eye_to_hack_buffer.visible == scene._fx.visible)
	await _shot("03-взлом")
	_eye_key(false)
	assert(scene.observer.luna_eyes_open, "Release must reopen the eyes even while the modal editor is active")
	_eye_key(true)
	assert(scene.observer.luna_eyes_open, "A modal editor must not start a hold")
	_key(KEY_ESCAPE)
	await _ticks(15)
	assert(not scene.editor.visible and not scene._eye_to_hack_buffer.visible)
	_eye_key(false)
	await _ticks(28)
	assert(not scene._eye_filter.visible)
	print("MEADOWS EYES: smooth V hold, monochrome HUD and camera, navigation, Prism, and modal editor.")
	quit()

func _eye_key(down:bool, echo:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_V
	event.pressed=down
	event.echo=echo
	root.push_input(event,true)
