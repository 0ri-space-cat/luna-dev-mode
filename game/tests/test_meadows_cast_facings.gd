extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	for index in 8:
		await _facing(index)
	print("MEADOWS CAST FACINGS OK: 8 real casts, pose sequence, drawn star release, contact and recovery.")
	quit()


func _facing(index: int) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var heading := Vector2.from_angle(PI * index / 4.0)
	var direction: StringName = meadow.moon.DIRECTIONS[index]
	var fox = meadow.entities.get_entity("MEADOWS_FOX")
	fox.set_parameter("ai_enabled",false)
	var origin := Vector2(626.0,442.0 - heading.y * 78)
	var point := origin + heading*168.0
	meadow.actor.position = origin
	meadow.actor.motion.reset_on_surface(origin,0.0)
	fox.position = point
	fox.motion.reset_on_surface(point,0.0)
	meadow.cam.position_smoothing_enabled = false
	meadow.cam.zoom = Vector2.ONE * 1.24
	for i in 4:
		await physics_frame
	var visual_target := point - Vector2(0,39)
	var screen: Vector2 = meadow.get_viewport().get_canvas_transform() * visual_target
	assert(meadow.magic.select(0))
	assert(meadow.request_cast_at(screen), "Real cursor entry for " + String(direction))
	var registered := false
	var phases := []
	var hold_seen := false
	for i in 56:
		await physics_frame
		var cel_index: int = meadow.moon.cast_pose_frame
		if cel_index >= 0:
			assert(meadow.moon.direction == direction)
			assert(meadow.moon.source_key == meadow.moon.cast_bank(direction) and not meadow.moon._sprite.flip_h)
			if phases.is_empty() or phases.back() != cel_index: phases.append(cel_index)
		if meadow.fire.releases == 1 and not registered:
			registered=true
			var clip: Dictionary = meadow.moon._catalog[meadow.moon.cast_bank(direction)]
			var cel: Dictionary = clip["frames"][meadow.moon.CAST_LEVEL]
			var tip: Array = cel["tip"]
			var tex: Texture2D = meadow.moon._cast_cels(direction)[meadow.moon.CAST_LEVEL]
			var pixels := tex.get_image()
			if pixels.is_compressed(): pixels.decompress()
			assert(pixels.get_pixel(roundi(tip[0]),roundi(tip[1])).a > .6)
			var foot: Array = cel["foot"]
			var drawn_tip: Vector2 = origin + Vector2(tip[0]-foot[0],tip[1]-foot[1]) * meadow.moon._sprite.scale
			assert(meadow.fire._start.distance_to(drawn_tip) < .1, "The release projects at the star.")
		if meadow.fire.releases == 1 and meadow.fire._hold_wand():
			assert(meadow.moon.cast_pose_frame == meadow.moon.CAST_LEVEL)
			hold_seen = true
	assert(registered and meadow.fire.releases == 1 and hold_seen)
	assert(phases == [0,3,1,3,2], "%s: %s" % [direction,phases])
	assert(meadow.fire.last_receiver=="MEADOWS_FOX" and meadow.fire.terminal==&"body", String(direction))
	assert(fox.get_parameter("health") < 100 and meadow.moon.cast_pose_frame == -1)
	meadow.queue_free()
	await process_frame
