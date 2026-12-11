extends SceneTree
const Entry = preload("res://scenes/meadows/tool_showcase.tscn")
const Tools = preload("res://scripts/meadows/meadow_tool_showcase.gd")

func _initialize() -> void:
	call_deferred("_test")


func _capture(path: String) -> void:
	if path.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path) == OK)


func _mouse(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = down
	return event


func _test() -> void:
	var qa := OS.get_environment("MEADOWS_TOOL_SHOWCASE_QA")
	if not qa.is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	assert(scene.tool_showcase_enabled and scene.hud.available_tools == Tools.IDs)
	assert(scene.hud.available_tools.size() == 16 and scene.hud.wheel_pages() == 2)
	for id: String in Tools.IDs:
		if id != "wand":
			assert(Tools.visual(id) != null, id)
	var hud = scene.hud
	assert(hud.active_tool() == "wand")
	hud.mouse_down(hud.tool_center())
	assert(hud.wheel_open and hud.wheel_page == 0)
	await _capture(qa + "/wheel-1.png" if not qa.is_empty() else "")
	scene._input(_mouse(hud.tool_center(),true,MOUSE_BUTTON_WHEEL_DOWN))
	assert(hud.wheel_page == 1 and scene.magic.selected == 0)
	await _capture(qa + "/wheel-2.png" if not qa.is_empty() else "")
	hud.mouse_up(hud.screen(hud.wheel_slot(hud.wheel_center(),4)))
	assert(not hud.wheel_open and hud.active_tool() == "luna-door")
	var before: float = scene.mana
	assert(not scene.request_cast_at(scene.luna_screen() + Vector2(70,0)))
	assert(not scene._toggle_tool_window() and is_equal_approx(before,scene.mana))
	var actor_pos: Vector2 = scene.actor.position
	var height: float = scene.actor.motion.elevation
	var point := Vector2.INF
	for ring: float in [48.0,64.0,80.0]:
		for i in 24:
			var candidate := actor_pos + Vector2.from_angle(i * TAU / 24.0) * ring
			var canvas := scene.get_viewport().get_canvas_transform() * (candidate - Vector2(0,height))
			if scene._can_drop_at(scene.actor,candidate,height) and hud.wheel_slot_at(canvas) < 0 and hud.hit(canvas).is_empty():
				point = candidate
				break
		if point.is_finite():
			break
	assert(point.is_finite(), "A visible reachable drop point is required.")
	for id: String in Tools.IDs:
		if id == "wand":
			continue
		assert(scene.tool_is_carried(id) and scene._place_showcase_tool(id,point,height),id)
		assert(not scene.tool_is_carried(id) and not scene._place_showcase_tool(id,point,height),id)
		assert(scene._pick_showcase_tool(id) and hud.active_tool() == id and scene.tool_is_carried(id),id)
	# Real mouse routing for a non-wand tool, plus ordinary wand ownership stays intact.
	hud.bag_open = true
	var dest: Vector2 = scene.get_viewport().get_canvas_transform() * (point - Vector2(0,height))
	scene._input(_mouse(hud.tool_center(),true))
	assert(hud.wheel_open)
	scene._input(_mouse(dest,false))
	assert(not scene.tool_is_carried("stamp") and scene.projection.carried)
	await create_timer(.22).timeout
	var icon: Sprite2D = scene._showcase_ground["stamp"]["icon"]
	var grab := icon.get_global_transform_with_canvas().origin
	scene._input(_mouse(grab,true))
	scene._input(_mouse(hud.tool_center(),false))
	assert(scene.tool_is_carried("stamp") and scene._showcase_ground.is_empty() and scene.projection.carried)
	if not qa.is_empty():
		hud.bag_open = false
		var examples: Array[String] = ["gravity-gun","camera","catalog","luna-door"]
		var used := 0
		for v: Vector2 in [Vector2(53,6), Vector2(59,37), Vector2(45,-28), Vector2(-63,24),Vector2(27,58),Vector2(79,5)]:
			if used >= examples.size():
				break
			if scene._place_showcase_tool(examples[used],actor_pos+v,height):
				used += 1
		hud.tool_index = hud.available_tools.find("lantern")
		await create_timer(.22).timeout
		await _capture(qa + "/ground.png")
	print("MEADOWS TOOL SHOWCASE OK — 16 approved silhouettes, two provisional pages, preview drop and pickup, no abilities granted")
	scene.queue_free()
	await process_frame
	quit()
