extends SceneTree
# Headless source/registration guard. With LUNA_SCENE_PROOF set and a real
# display, also records the running sprite in the ordinary Meadows scene.
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const NEW_WALKS := [&"south", &"east", &"west", &"south_east", &"south_west"]
const NEW_SPRINTS := [&"south", &"north", &"north_east", &"north_west"]
const RUN_ALPHA := "ef73c67917db18a5663bfe20a1442162e3289dfc576a332d6cdc6af83577acd2"
func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	meadow.set_test_input(Vector2.ZERO)
	await physics_frame
	var luna = meadow.moon
	# The first user movement should not synchronously unpack a new
	# ground sheet; every permitted frame is ready before input.
	assert(luna._cache.size()==56,str(luna._cache.size()))
	for bank_key:String in luna._cache:
		assert(not bank_key.begins_with("empty/run/south_east/") and not bank_key.begins_with("empty/run/south_west/"))

	# A fresh walk starts on a passing foot. Turning just after a full
	# stride must keep the contact cel, including across the sprint bank.
	luna.show_pose(Vector2.ZERO,0.,false,0.)
	luna.show_pose(Vector2.RIGHT,1.,false,0.)
	assert(luna._step_slot == 3)
	luna.show_pose(Vector2.RIGHT,97.,false,0.)
	assert(luna._step_slot == 0)
	luna.show_pose(Vector2(1,1),1.,false,0.)
	assert(luna._step_slot == 0 and luna.direction == &"south_east")
	luna.show_pose(Vector2.RIGHT,1.,true,0.)
	luna.show_pose(Vector2.RIGHT,1.,false,0.)
	assert(luna._step_slot == 0)
	luna.show_pose(Vector2.ZERO,0.,false,0.)
	for direction: StringName in luna.DIRECTIONS:
		assert(luna._idle[String(direction)].resource_path.ends_with("/empty/idle/%s.webp" % direction))
		var walk: Dictionary = luna._verified_locomotion("empty/walk/%s" % direction)
		var density := 2 if direction in [&"south_east", &"south_west", &"north", &"north_east", &"north_west"] else 1
		assert(is_equal_approx(walk.pixel_density,1.72*density))
		var walk_trial := direction in NEW_WALKS
		var walk_dir := "empty/motion-review/walk" if walk_trial else "empty/walk/registered"
		assert(walk.get("atlas") == "%s/%s.webp" % [walk_dir, direction])
		assert(walk.status == ("playtest_f6" if walk_trial else "hand_verified"))
		assert(walk.registration == "whole_registered_f6" and walk.frames.size() == 4)
		var heading := Vector2.from_angle(luna.DIRECTIONS.find(direction) * PI / 4.0)
		var master: Image = luna._idle[String(direction)].get_image()
		var unit: float = luna.IDLE_HEIGHT_WORLD * luna._pose_scale(direction,"idle",0) / master.get_height()
		var rest_height := (master.get_height() - _top(master)) * unit
		var step_scale := Vector2.ZERO
		var total := 0.0
		for slot in range(4):
			luna._gait_bank = "empty/walk/%s" % direction
			luna.gait_ms = total + 65.0
			luna.show_pose(heading,.1,false,0.0)
			var cel := luna._sprite.texture as ImageTexture
			assert(cel != null and cel.get_size() == Vector2(242,319)*density)
			assert(cel == luna._motion_cel(luna.source_key,walk,slot))
			assert(luna.palette.pose_material.get_shader_parameter(&"outer_inset") == 0.0)
			if walk_trial or density == 2:
				assert(luna.palette.pose_material.get_shader_parameter(&"ink_delta") == Vector3.ZERO)
				assert(luna.palette.pose_material.get_shader_parameter(&"fabric_delta").y > 0.0)
				assert(luna.palette.pose_material.get_shader_parameter(&"outline_taper") == 0.0)
			assert(not luna._sprite.flip_h)
			assert((luna._sprite.position + Vector2(121,298)*density*luna._sprite.scale).length() < .001)
			if slot == 0:
				step_scale = luna._sprite.scale
			assert(step_scale.is_equal_approx(luna._sprite.scale))
			var height: float = (walk.pivot[1] - _top(cel.get_image())) * step_scale.y
			assert(absf(height/rest_height - 1.0) < .018, "%s / %d: %f vs %f" % [direction,slot,height,rest_height])
			if direction in [&"east", &"west"]:
				assert(absf(float(walk.frames[slot].ms) - 195.0) <= 12.0)
			total += float(walk.frames[slot].ms)
		if direction in [&"east", &"west"]:
			assert(total == 780.0)
		luna.show_pose(Vector2.ZERO,0.0,false,0.0)
		assert(luna.visual_state == "idle" and luna._landing_time > 0.0)
		assert(luna._sprite.texture is ImageTexture)
		assert(step_scale.is_equal_approx(luna._sprite.scale))
		luna.advance_idle(.08,true)
		luna.show_pose(Vector2.ZERO,0.0,false,0.0)
		assert(luna._sprite.texture == luna._idle[String(direction)])
		if direction in NEW_SPRINTS:
			var run_key := "empty/run/%s" % direction
			var trial: Dictionary = luna._verified_locomotion(run_key)
			assert(trial.get("atlas") == "empty/motion-review/run/%s.webp" % direction)
			assert(trial.status == "playtest_f6" and trial.frames.size() == 4)
			var phase := 0.0
			for slot in range(4):
				luna._gait_bank = run_key
				luna.gait_ms = phase + 1.0
				luna.show_pose(heading, .1, true, 0.0)
				assert(luna.palette.pose_material.get_shader_parameter(&"outer_inset") == 0.0)
				assert(luna.palette.pose_material.get_shader_parameter(&"fabric_delta").y > 0.0)
				assert(luna.palette.pose_material.get_shader_parameter(&"ink_delta") == Vector3.ZERO)
				assert(luna.visual_state == "run" and luna.source_key == run_key)
				assert(luna._sprite.texture == luna._motion_cel(run_key, trial, slot))
				assert((luna._sprite.position + Vector2(121,298)*luna._sprite.scale).length() < .001)
				phase += float(trial.frames[slot].ms)
		elif direction not in [&"east", &"west"]:
			assert(luna._verified_locomotion("empty/run/%s" % direction).is_empty())
		var cast: Dictionary = luna._catalog[luna.cast_bank(direction)]
		assert(cast.get("status") == "active_f6")
		if direction == &"east":
			assert(cast.frames[1].file == "wand/east-master/aim.png")
		elif direction == &"south_east":
			assert(cast.sheet == "wand/facings/south-east-whole-cels.webp")
		else:
			assert(cast.sheet == "wand/facings/%s.webp" % direction)

	for direction: String in ["east", "west"]:
		var bank := "empty/run/" + direction
		var run: Dictionary = luna._verified_locomotion(bank)
		assert(run.atlas == bank + ".webp")
		assert(run.pivot == [294.0, 385.0] and run.frames.size() == 4 and run.pixel_density == 2.0)
		for cel: Dictionary in run.frames:
			assert(cel.ms == 120.0)
		var heading := Vector2.RIGHT if direction == "east" else Vector2.LEFT
		var start := Vector2(626.0, 442.0)
		meadow.actor.position = start
		meadow.actor.motion.reset_on_surface(start, 0.0)
		meadow.set_test_input(heading, true)
		for i in 18:
			await physics_frame
		assert(luna.source_key == bank and luna.visual_state == "run")
		var cel := luna._sprite.texture as AtlasTexture
		assert(cel.atlas.resource_path.ends_with("/%s.webp" % bank))
		assert(luna._sprite.flip_h == (direction == "west"))
		var raster := cel.atlas.get_image()
		assert(raster.get_size() == Vector2i(1176, 868))
		assert(is_equal_approx(luna._sprite.scale.x * 2.0, luna.WORLD_PER_ATLAS_PIXEL * luna.visual_scale_factor * luna.body_visual_size))
		raster.convert(Image.FORMAT_RGBA8)
		var rgba := raster.get_data()
		var alpha := PackedByteArray()
		alpha.resize(raster.get_width() * raster.get_height())
		for i in alpha.size():
			alpha[i] = rgba[i * 4 + 3]
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(alpha)
		assert(hash.finish().hex_encode() == RUN_ALPHA, "Approved unarmed sprint coverage/geometry changed.")
		var dest := OS.get_environment("LUNA_SCENE_PROOF")
		if not dest.is_empty() and DisplayServer.get_name() != "headless":
			assert(DirAccess.make_dir_recursive_absolute(dest) == OK)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(dest.path_join("meadows-run-%s.png" % direction)) == OK)
	print("MEADOWS LUNA SOURCES OK: 8 idles/walks/casts, 4 trial sprints and 2 unchanged profile sprints; registration and raw trial ink verified.")
	quit()


func _top(image: Image) -> int:
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a >= .5:
				return y
	return image.get_height()
