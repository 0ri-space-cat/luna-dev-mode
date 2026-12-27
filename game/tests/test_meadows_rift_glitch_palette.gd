extends "res://tests/test_meadows_rift_ground.gd"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_glitch_palette_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	var fox=w._fox
	place(fox,Vector2(5370,505))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	await frames(.2)
	await setup_tool("compass")
	var body_key:String=Rift.body_key(fox.entity_id)
	var tool_key:String=Rift.tool_key("compass")
	print("CLIP_BEGIN palette ",Engine.get_process_frames())
	arm("compass",812)
	var seen_body:=false
	var seen_tool:=false
	var lift:=false
	for i in hz*4:
		await physics_frame
		await process_frame
		lift=lift or fox.motion.elevation>10.
		if w.rift._bursts.has(body_key):
			var burst=w.rift._bursts[body_key]
			if is_instance_valid(burst.material):
				assert(burst.material.get_shader_parameter("preserve_colors")==true)
				seen_body=true
		if w.rift._bursts.has(tool_key):
			var burst=w.rift._bursts[tool_key]
			if is_instance_valid(burst.material):
				assert(burst.material.get_shader_parameter("preserve_colors")==false)
				seen_tool=true
	assert(lift and seen_body and seen_tool,str([lift,seen_body,seen_tool]))
	print("CLIP_END palette ",Engine.get_process_frames())
	# A standalone ordinary hack keeps its default bright digital core.
	var ordinary=Rift.Glitch.new()
	var art:Sprite2D=w._visual_for_target(fox.entity_id)
	ordinary.trigger(art)
	assert(is_instance_valid(ordinary.material) and ordinary.material.get_shader_parameter("preserve_colors")==false)
	ordinary.clear()
	w.rift.affected_body(fox.entity_id)
	assert(w.rift._bursts[body_key].material.get_shader_parameter("preserve_colors")==true)
	print("PASS F6 RIFT PALETTE: kinetic creature original hue, infected tool and ordinary hack blue")
	host.queue_free()
	await process_frame
	quit()
