extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _trial(height: float) -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var origin := Vector2(605,450)
	meadow.actor.position = origin
	meadow.actor.motion.reset_on_surface(origin,0.0)
	meadow.set_test_input(Vector2.ZERO)
	var fox = meadow.entities.get_entity("MEADOWS_FOX")
	var target := origin + Vector2(150,0)
	fox.position = target
	fox.motion.reset_on_surface(target,0.0)
	fox.set_parameter("ai_enabled",false)
	meadow.cam.position_smoothing_enabled = false
	# A one-unit wall halfway between two old six-unit samples.
	var barrier := {"bounds":Rect2(origin.x + 86.5,410,1,80),"height":height,"layer":1}
	meadow._walls.append(barrier)
	meadow._build_wall(barrier)
	for i in 4:
		await physics_frame
	assert(meadow.magic.select(3))
	var pointer: Vector2 = meadow.get_viewport().get_canvas_transform() * (origin + Vector2(12,0))
	assert(meadow.request_cast_at(pointer))
	var reach := -1.0
	for i in 60:
		await physics_frame
		var fx = meadow.fire.fx
		# A physical collision still exists when a very close wall is
		# already before the registered wand tip. In that case the drawn
		# gust is deliberately invisible rather than pointing backwards.
		if reach < 0 and meadow.fire.terminal==&"gust" and fx.impact >= 0 and is_equal_approx(fx.flight,1.0):
			reach = meadow.fire._gust_end.x - origin.x
			assert(fx.contact.is_equal_approx(meadow.fire._gust_end),"presentation must keep the genuine impact endpoint")
			var physical:Vector2=meadow.fire._gust_end-meadow.fire._gust_origin
			var visible:Vector2=meadow.fire._gust_end-meadow.fire._visual_muzzle
			if visible.dot(physical)<=0.:
				assert(not fx._wind_sprite.visible and not fx.drawable,"no reverse gust behind the tip")
			else:
				assert(fx._wind_sprite.visible and fx.drawable)
			var capture := OS.get_environment("MEADOW_GUST_CAPTURE")
			if not capture.is_empty():
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(capture.path_join("wind-%d.png" % int(height))) == OK)
	assert(reach > 0)
	var shift: float = fox.position.x - target.x
	print("height=",height," wind reach=",reach," fox shift=",shift)
	assert(meadow.fire.terminal == &"gust")
	if height > 10:
		assert(absf(shift) < 0.1)
		assert(reach <= 86.5 and reach >= 86.4, "Wind effect crossed the barrier")
	else:
		assert(shift > 6 and is_equal_approx(reach,meadow.fire.MEADOW_GUST_REACH))
	meadow.queue_free()
	await process_frame


func _test() -> void:
	await _trial(8.0)
	# Above the wind front, but low enough that a ray to the chest could pass.
	await _trial(12.0)
	await _trial(160.0)
	quit()
