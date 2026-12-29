extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const FOX := &"MEADOWS_FOX"
const NAMES := ["fire","ice","lightning","wind"]
var frame_id := 0

func _initialize() -> void:
	call_deferred("_test")


func _shot(qa: String, slot: int, local_frame: int) -> void:
	if qa.is_empty() or local_frame % 2 != 0:
		return
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	assert(picture.save_jpg(qa + "/%s-%04d.jpg" % [NAMES[slot],frame_id],.93) == OK)
	frame_id += 1


func _trial(slot: int, qa: String, wall_enabled: bool = false) -> Dictionary:
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var fox = scene.entities.get_entity(FOX)
	assert(is_instance_valid(fox) and scene.fire.bodies.has(fox))
	fox.set_parameter("ai_enabled",false)
	# Same actor, foe and world depth for all four release measurements.
	scene.actor.position = Vector2(510,450)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene.moon.direction = &"east"
	fox.position = Vector2(708,453)
	fox.motion.reset_on_surface(fox.position,0.0)
	scene.cam.position_smoothing_enabled = false
	scene.cam.zoom = Vector2.ONE * (1.45 if not qa.is_empty() else 1.24)
	if wall_enabled:
		var record := {"bounds":Rect2(662,416,5,80),"height":250.0,"layer":1}
		scene._walls.append(record)
		scene._build_wall(record)
	for i in 3:
		await physics_frame
	var aim: Vector2 = fox.position + Vector2(0,-45)
	var point: Vector2 = scene.get_viewport().get_canvas_transform() * aim
	var start: Vector2 = fox.position
	var health: int = fox.get_parameter("health")
	assert(scene.magic.select(slot))
	var motion := InputEventMouseMotion.new()
	motion.position = point
	scene._input(motion)
	var cast := InputEventKey.new()
	cast.keycode = KEY_Q
	cast.pressed = true
	var click_plane: Vector3 = scene.fire.point_for_click(aim)
	assert(is_equal_approx(click_plane.x,fox.position.x) and click_plane.z > 3.0)
	var modifier:=InputEventKey.new()
	modifier.keycode=KEY_SHIFT
	modifier.physical_keycode=KEY_SHIFT
	modifier.pressed=true
	scene._input(modifier)
	scene._input(cast)
	cast.pressed=false
	scene._input(cast)
	modifier.pressed=false
	scene._input(modifier)
	assert(scene.fire.clock >= 0.0 and scene.fire.releases == 0)
	var release_at := -1
	var contact_at := -1
	frame_id = 0
	var saw_hold := false
	var saw_release := false
	var phase_order: Array = []
	for i in (84 if not qa.is_empty() else 53):
		await physics_frame
		var cel_index: int = scene.moon.cast_pose_frame
		if cel_index >= 0 and (phase_order.is_empty() or phase_order.back() != cel_index):
			phase_order.append(cel_index)
		if scene.fire.releases == 1 and release_at < 0:
			release_at = i
			assert(scene.mana < 100.0)
		if contact_at < 0 and not scene.fire.terminal.is_empty():
			contact_at = i
		if scene.fire._hold_wand() and scene.fire.releases == 1 and (slot != 3 or scene.fire.impact_clock < .37):
			assert(scene.moon.cast_pose_frame == scene.moon.CAST_LEVEL, "One authored aim cel stays through the visible cast.")
			assert(scene.moon.source_key == "wand/east-master")
			assert(scene.moon._sprite.texture == scene.moon._east_cast_cels[scene.moon.CAST_LEVEL])
			assert(scene.moon._sprite.material == scene.moon.palette.pose_material)
			var clip: Dictionary = scene.moon._catalog[scene.moon.CAST_BANK]
			var cel: Dictionary = clip["frames"][scene.moon.CAST_LEVEL]
			var sole: Array = cel["foot"]
			var tip: Array = cel["tip"]
			var grip: Array = cel["grip"]
			assert(is_equal_approx(scene.moon._sprite.scale.y * float(clip["drawn_height"]),scene.moon.IDLE_HEIGHT_WORLD))
			assert(absf(scene.moon._sprite.position.y + float(sole[1])*scene.moon._sprite.scale.y) < .001)
			assert(Vector2(float(tip[0])-float(grip[0]),float(tip[1])-float(grip[1])).length() / float(clip["drawn_height"]) > .115)
			saw_hold = true
		if scene.moon.cast_pose_frame == scene.moon.CAST_LOWER:
			assert(not scene.fire._hold_wand())
			saw_release = true
		if not wall_enabled:
			await _shot(qa,slot,i)
	assert(scene.fire.releases == 1 and release_at in range(10,17) and contact_at >= release_at)
	if wall_enabled:
		assert(scene.fire.terminal == &"wall" and scene.fire.last_receiver.is_empty() and fox.get_parameter("health") == health)
	else:
		assert(saw_hold and saw_release)
		assert(phase_order == [0,3,1,3,2], "Raise, aim, hold and lower each use the authored frames.")
		match slot:
			0:
				assert(scene.fire.last_receiver == FOX and fox.thermal_state.get("mode") == "burn")
				assert(fox.get_parameter("health") < health,"Fire changes the tracked entity's real HP.")
				assert(scene._fox_cel._fox_material.get_shader_parameter("heat") > .9)
				var flame: Node2D = scene.fire._cues[fox]
				assert(flame.z_index < scene._fox_cel.z_index and flame.get_parent() == fox)
				assert(flame.target_bounds.has_area() and flame.strength > .9)
				var burned_hp: int = fox.get_parameter("health")
				for tick in 78:
					await physics_frame
				assert(fox.get_parameter("health") < burned_hp,"Burn keeps reducing HP over active time.")
			1:
				assert(scene.fire.last_receiver == FOX and fox.thermal_state.get("mode") == "frozen")
				assert(scene.fire._frozen_cues[fox].drawable and fox.position.is_equal_approx(start))
				assert(fox.get_parameter("health") == health and not fox._can_act())
				# Advance the actual timer and verify both control and visual thaw.
				for tick in 445:
					if fox.thermal_state.is_empty():
						break
					await physics_frame
				await physics_frame
				assert(fox._can_act() and not scene.fire._frozen_cues[fox].drawable and fox.get_parameter("health") == health)
			2:
				assert(scene.fire.last_receiver == FOX and fox.get_parameter("health") < health and not fox.electric_charge.is_empty())
				assert(absf(scene.fire.impact_pos.x - fox.position.x) < 14.0,"Fast swept VFX contact should not appear beyond the fox.")
			3:
				assert(scene.fire.terminal == &"gust" and fox.position.x > start.x + 30.0)
				assert(fox.get_parameter("health") == health)
				assert(is_equal_approx(scene.fire._gust_origin.distance_to(scene.fire._gust_end),scene.fire.MEADOW_GUST_REACH))
	assert(not scene.magic.cooldowns.is_empty())
	scene.queue_free()
	await process_frame
	return {"release":release_at,"contact":contact_at,"travel":contact_at-release_at}


func _verify_body_continuity() -> void:
	const LUNA_ASSETS := "res://assets/meadows_slice/characters/luna/"
	var idle := Image.load_from_file(LUNA_ASSETS + "empty/idle/east.webp")
	idle.convert(Image.FORMAT_RGBA8)
	for pose in ["ready","middle","aim","lower"]:
		var art := Image.load_from_file(LUNA_ASSETS + "wand/east-master/" + pose + ".png")
		art.convert(Image.FORMAT_RGBA8)
		assert(art.get_height() == idle.get_height())
		for y in range(idle.get_height()):
			for x in range(idle.get_width()):
				var side_edge := 69 if y < 143 else (68 if y < 154 else (67 if y < 168 else 66))
				var backpack := y >= 121 and y <= 175 and x <= side_edge
				if y >= 114 and y < 192 and not backpack:
					continue
				var original := idle.get_pixel(x,y)
				if original.a > 0.0:
					assert(original == art.get_pixel(x,y), "Original protected body pixels stay unchanged.")


func _test() -> void:
	_verify_body_continuity()
	var qa := OS.get_environment("MEADOWS_LIVE_SPELLS_QA")
	if not qa.is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var results := []
	var capture_from := OS.get_environment("MEADOWS_LIVE_SPELLS_QA_FROM")
	for i in 4:
		results.append(await _trial(i,qa if capture_from.is_empty() or i >= int(capture_from) else ""))
	assert(results[2]["travel"] < results[0]["travel"] and results[0]["travel"] <= results[1]["travel"])
	assert(results[3]["travel"] == 0)
	await _trial(2,"",true)
	print("MEADOWS LIVE SPELLS OK: four real fox contacts, timing by element (60 Hz), fast bolt stopped by thin wall; ",results)
	quit()
