extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Inscription = preload("res://scripts/runtime2d/prism_inscription_2d.gd")
const Runes = preload("res://scripts/runtime2d/latin_runes_2d.gd")
var scene
var hud
var proof := OS.get_environment("MEADOWS_PRISM_PROOF")
var capture := OS.get_environment("MEADOWS_PRISM_CAPTURE")
var frame := 0

func _initialize() -> void:
	call_deferred("_test")


func _screen(world: Vector2) -> Vector2:
	return scene.get_viewport().get_canvas_transform() * world


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	scene._input(event)


func _scroll(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_visible_rect().get_center()
	event.button_index = button
	event.pressed = true
	event.factor = 1.0
	scene._input(event)


func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = point
	scene._input(event)


func _drag_pane(inscription: Node2D) -> void:
	var original: Vector2 = scene._pane_motion.center
	var zoom: Vector2 = scene.cam.zoom
	var camera: Transform2D = root.get_canvas_transform()
	var anchor: Vector2 = inscription.global_position
	var ui: Vector2 = hud.tool_center()
	var empty := Vector2(1020,350)
	_mouse(empty, true)
	assert(not scene._pane_motion.dragging, "Transparent padding isn't a grab target")
	_mouse(empty, false)
	var grip := Vector2(620,425)
	var goal := Vector2(855,346)
	_mouse(grip, true)
	assert(scene._pane_motion.dragging)
	var peak := 0.0
	for i in range(1, 21):
		_motion(grip.lerp(goal, float(i) / 20.0))
		await _frames(2)
		var lean := absf(scene._pane_motion.tilt)
		peak = maxf(peak, lean)
	assert(peak > .016 and peak <= scene._pane_motion.MAX_TILT)
	assert(scene._pane_motion.center.x > original.x + .14)
	assert(scene._prism_glass.material.get_shader_parameter("lens_center") == inscription.material.get_shader_parameter("lens_center"))
	assert(is_equal_approx(float(scene._prism_glass.material.get_shader_parameter("lens_tilt")), scene._pane_motion.tilt))
	assert(is_equal_approx(float(inscription.material.get_shader_parameter("lens_tilt")), scene._pane_motion.tilt))
	await _shot("02-prism-dragged")
	_mouse(goal, false)
	assert(not scene._pane_motion.dragging and not scene._pane_motion.center.is_equal_approx(original))
	await _frames(15)
	assert(scene._pane_motion.center.x > original.x and scene._pane_motion.center.x < original.x + .10)
	await _frames(46)
	assert(scene._pane_motion.center == original and scene._pane_motion.tilt == 0.0)
	assert(scene.cam.zoom == zoom and root.get_canvas_transform().is_equal_approx(camera))
	assert(inscription.global_position == anchor and hud.tool_center() == ui)


func _choose(id: String) -> void:
	_mouse(hud.tool_center(),true)
	_mouse(hud.tool_center(),false)
	assert(hud.wheel_open)
	var slot: int = hud.favorites.find(id)
	var target: Vector2 = hud.screen(hud.wheel_slot(hud.wheel_center(),slot))
	_mouse(target,true)
	_mouse(target,false)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		if not capture.is_empty() and i % 2 == 0:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(capture.path_join("%05d.jpg" % frame), .92) == OK)
			frame += 1
	await process_frame


func _shot(name: String) -> void:
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name + ".png")) == OK)


func _test() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	scene = Entry.instantiate()
	root.add_child(scene)
	hud = scene.hud
	var group: Node2D = scene.get_node("PrismInscriptions")
	var first = group.get_node("WaterfallFace")
	var second = group.get_node("EastLedge")
	for sign in [first, second]:
		assert(sign._encoded == Runes.encode(sign.parameter_id))
		assert(sign._encoded != sign.parameter_id and not sign._encoded.is_empty())
	await _frames(8)
	assert(not scene.prism_held() and not scene._prism_glass.visible and not first.visible and not second.visible)
	await _shot("01-with-wand")

	_choose("prism")
	await _frames(4)
	assert(first._age > 0.0 and first._age < first.LENS_OPEN_SECONDS)
	await _frames(48)
	assert(first._age > first.LENS_OPEN_SECONDS)
	assert(scene._prism_glass.visible and scene._glass_strength == 1.0)
	assert(scene._prism_glass.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	# HUD may be nested in the established underside CanvasGroup.
	var hud_canvas: Node = scene.hud.get_parent()
	while hud_canvas != null and not hud_canvas is CanvasLayer:
		hud_canvas = hud_canvas.get_parent()
	assert(hud_canvas is CanvasLayer and scene._prism_glass.get_parent().layer < hud_canvas.layer)
	assert(first.INK == Color.WHITE)
	assert(scene._prism_glass.material.get_shader_parameter("pane_art") is Texture2D)
	assert(first.material.get_shader_parameter("pane_window") is Texture2D)
	assert(first.material.get_shader_parameter("pane_window") ==
		scene._prism_glass.material.get_shader_parameter("pane_window"))
	assert(scene._prism_zoom == scene.PRISM_ZOOM_MIN)
	var world_zoom: Vector2 = scene.cam.zoom
	var spell: int = scene.magic.selected
	await _shot("02-prism-normal")
	await _drag_pane(first)
	for i in 11:
		_scroll(MOUSE_BUTTON_WHEEL_UP)
		await _frames(8)
	await _frames(16)
	assert(is_equal_approx(scene._prism_zoom,scene.PRISM_ZOOM_MAX))
	assert(scene.cam.zoom == world_zoom and scene.magic.selected == spell)
	assert(is_equal_approx(float(first.material.get_shader_parameter("lens_zoom")),scene._prism_zoom))
	assert(is_equal_approx(float(scene._prism_glass.material.get_shader_parameter("lens_zoom")),scene._prism_zoom))
	assert(scene.prism_held() and first.visible and second.visible)
	assert(not scene.request_cast_at(scene.luna_screen() + Vector2(70,0)))
	assert(not scene.can_pick_advanced())
	await _shot("02-prism-waterfall")

	var added := Inscription.new()
	added.position = Vector2(330,430)
	added.parameter_id = "GRAVITY_FORCE"
	group.add_child(added)
	await _frames(3)
	assert(added.visible)
	scene._walls.append({"bounds":Rect2(280,400,16,75),"height":250.0,"layer":1})
	await _frames(3)
	assert(not added.visible, "Prism must not reveal a mark behind an opaque wall")
	scene._walls.pop_back()
	await _frames(3)
	assert(added.visible)
	added.queue_free()

	hud.bag_open = true
	var point: Vector2 = scene.actor.position + Vector2(63,24)
	var screen := _screen(point)
	assert(hud.hit(screen).is_empty() and hud.wheel_slot_at(screen) < 0)
	_mouse(hud.tool_center(),true)
	await _frames(34)
	_mouse(screen,false)
	await _frames(18)
	assert(not scene.tool_is_carried("prism") and not scene.prism_held())
	assert(not first.visible and not second.visible)
	assert(not first.is_processing() and not scene._prism_glass.visible)
	await _shot("03-prism-on-ground")
	assert(not hud.activate_tool("prism"))
	var icon: Sprite2D = scene._showcase_ground["prism"]["icon"]
	_mouse(icon.get_global_transform_with_canvas().origin,true)
	_mouse(hud.tool_center(),false)
	await _frames(4)
	assert(first._age < first.LENS_OPEN_SECONDS and first.is_processing())
	await _frames(28)
	assert(scene.tool_is_carried("prism") and scene.prism_held())
	assert(first.visible and second.visible)
	hud.bag_open = false

	scene.set_test_input(Vector2.RIGHT,true)
	for i in 150:
		if scene.actor.position.x > 997.0:
			break
		await _frames(2)
	scene.set_test_input(Vector2.ZERO)
	await _frames(26)
	assert(scene.actor.position.x > 997.0 and first.visible and second.visible)
	assert(root.get_visible_rect().has_point(_screen(second.global_position)))
	await _shot("04-prism-east-ledge")
	for i in 11:
		_scroll(MOUSE_BUTTON_WHEEL_DOWN)
		await _frames(6)
	await _frames(14)
	assert(is_equal_approx(scene._prism_zoom,scene.PRISM_ZOOM_MIN) and scene.cam.zoom == world_zoom)
	await _shot("05-prism-reduced")
	_choose("wand")
	await _frames(3)
	assert(not scene.prism_held() and not scene._prism_glass.visible and not first.visible and not second.visible)
	print("MEADOWS PRISM OK: drag/tilt and spring return, wheel, wheel aperture zoom, unchanged camera, glyphs, occlusion, drop/pickup, east ledge, unequip")
	scene.queue_free()
	await process_frame
	quit()
