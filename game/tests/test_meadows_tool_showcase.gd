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
	assert(scene.hud.available_tools.size() == 18)
	for id: String in Tools.IDs:
		if id != "wand":
			assert(Tools.visual(id) != null, id)
	var hud = scene.hud
	assert(hud.active_tool() == "wand")
	for i in hud.available_tools.size():
		var tile_bounds: Rect2 = hud.catalog_tile(i)
		var lines: PackedStringArray = hud.catalog_label(hud.available_tools[i]).replace(" ","\n").split("\n")
		var width := tile_bounds.size.x-6.0
		var pts: int = hud.catalog_font_size(lines,width)
		for line in lines:
			assert(hud.PIXEL.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x <= width,line)
	assert(hud.catalog_label("wand") == "Палочка Луны")
	assert(hud.catalog_label("camera") == "Камера" and hud.catalog_label("stamp") == "Штамп")
	assert(not hud.available_tools.has("lantern") and hud.catalog_label("catalog") == "Каталог")
	assert(hud.catalog_label("laptop") == "Ноутбук" and hud.catalog_label("mia-lab") == "Лаборатория")
	assert(is_equal_approx(hud.diary_rect().get_center().x,hud.PORTRAIT_CENTER.x * hud.vital_block_scale()))
	assert(hud.diary_rect().position.y > (hud.PORTRAIT_CENTER.y + hud.PORTRAIT_RADIUS) * hud.vital_block_scale())
	assert(hud.hit(hud.diary_rect().get_center()) == "LUNA_DIARY")
	hud.zoom_steps += 1
	assert(hud._diary_art.position.is_equal_approx(hud.diary_rect().position))
	hud.zoom_steps -= 1

	assert(hud.favorites.size() == 8 and hud.favorites.count("") == 2)
	for id: String in Tools.IDs:
		if id != "wand":
			var texture := Tools.visual(id)
			# Normal play keeps the approved source. Only the comparison
			# build generates alternative downsampled copies.
			var original: Texture2D = Tools.PRISM if id == "prism" else load(Tools.ROOT + ("luna-door-compact" if id=="luna-door" else id) + ".webp")
			assert(texture == original and not texture.get_image().has_mipmaps(), id)
			if id != "prism":
				assert(maxi(texture.get_width(),texture.get_height()) > 256, id)
	# Open the existing quick wheel, then release over its independent center.
	scene._input(_mouse(hud.tool_center(),true))
	scene._input(_mouse(hud.tool_center(),false))
	assert(hud.wheel_open and hud.wheel_tool(0) == "wand")
	assert(hud.wheel_hub_opacity(hud.tool_center()) == 0.0)
	var center: Vector2 = hud.screen(hud.wheel_center())
	assert(hud.wheel_hub_opacity(center) > .99)
	assert(hud.wheel_hub_opacity(center + Vector2(32,0)) < 1.0)
	await _capture(qa + "/wheel.png" if not qa.is_empty() else "")
	if not qa.is_empty():
		Input.warp_mouse(center)
		await _capture(qa + "/wheel-center.png")
	scene._input(_mouse(hud.tool_center(),true,MOUSE_BUTTON_WHEEL_DOWN))
	assert(scene.magic.selected == 0)
	scene._input(_mouse(center,true))
	scene._input(_mouse(center,false))
	assert(not hud.wheel_open and hud.catalog_open)
	# Last two open slots accept stars; the next outline can't pin until one is removed.
	for index: int in [9,10,11]:
		var star: Vector2 = hud.catalog_star(hud.catalog_tile(index)).get_center()
		star = root.get_visible_rect().size * .5 + (star - Vector2(640,360)) * hud.vitals_scale(root.get_visible_rect().size)
		scene._input(_mouse(star,true))
		scene._input(_mouse(star,false))
	assert(hud.favorites.has("mia-lab") and hud.favorites.has("catalog") and not hud.favorites.has("luna-door"))
	assert(hud.active_tool() == "wand" and hud.catalog_open)
	if not qa.is_empty():
		await _capture(qa + "/catalog.png")
	var release_star: Vector2 = hud.catalog_star(hud.catalog_tile(10)).get_center()
	release_star = root.get_visible_rect().size * .5 + (release_star - Vector2(640,360)) * hud.vitals_scale(root.get_visible_rect().size)
	scene._input(_mouse(release_star,false))
	assert(hud.favorites.has("catalog"), "An unmatched release must not toggle a favorite")
	scene._input(_mouse(release_star,true))
	scene._input(_mouse(release_star,false))
	assert(not hud.favorites.has("catalog") and hud.catalog_open)
	var door: Vector2 = hud.catalog_tile(11).get_center()
	door = root.get_visible_rect().size * .5 + (door - Vector2(640,360)) * hud.vitals_scale(root.get_visible_rect().size)
	scene._input(_mouse(door,true))
	scene._input(_mouse(door,false))
	assert(not hud.catalog_open and hud.active_tool() == "luna-door" and not hud.favorites.has("luna-door"))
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
		if id=="luna-door":
			assert(not scene._pick_showcase_tool(id),"Door is unavailable until it materializes.")
			for i in 45: await physics_frame
		assert(scene._pick_showcase_tool(id) and hud.active_tool() == id and scene.tool_is_carried(id),id)
	# Real mouse routing for a non-wand tool, plus ordinary wand ownership stays intact.
	assert(hud.activate_tool("stamp"))
	hud.bag_open = true
	var dest: Vector2 = scene.get_viewport().get_canvas_transform() * (point - Vector2(0,height))
	scene._input(_mouse(hud.tool_center(),true))
	assert(not hud.wheel_open)
	for i in 34: await physics_frame
	scene._input(_mouse(dest,false))
	assert(not scene.tool_is_carried("stamp") and scene.projection.carried)
	for i in 70:
		await physics_frame
		if scene._showcase_ground["stamp"]["drop"].grounded:
			break
	assert(scene._showcase_ground["stamp"]["drop"].grounded)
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
		hud.tool_index = hud.available_tools.find("catalog")
		await create_timer(.22).timeout
		await _capture(qa + "/ground.png")
	print("MEADOWS TOOL SHOWCASE OK — all current full-size approved silhouettes, eight favorites, independent center and catalog, preview drop/pickup")
	scene.queue_free()
	await process_frame
	quit()
