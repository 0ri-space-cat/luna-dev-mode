extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Thermal = preload("res://scripts/skeleton/thermal_reactions_2d.gd")
const GIANT := preload("res://scripts/meadows/meadow_parameters.gd").GIANT_SIZE


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	var view = Entry.instantiate()
	root.add_child(view)
	for tick in 5: await physics_frame
	var fox = view._fox
	var luna = view.actor
	assert(fox.set_parameter("behavior_mode","IDLE"))
	fox.position = Vector2(550,390)
	fox.motion.reset_on_surface(fox.position,0.0)
	luna.position = Vector2(764,395)
	luna.motion.reset_on_surface(luna.position,0.0)
	view.cam.position_smoothing_enabled = false
	for tick in 5: await physics_frame
	Thermal.apply(fox,"PYRO",9)
	var cue: Node2D = view.fire._cues[fox]
	for tick in 5: await physics_frame
	assert(fox.thermal_state.mode == "burn")
	assert(not view.fire._alpha_rims.has(fox) and cue.legacy_rim_alpha == 1.0)
	var normal_flame: float = cue.backdrop_flame_width()
	assert(fox.set_parameter("size",GIANT))
	for tick in 5: await physics_frame
	assert(fox.thermal_state.mode == "burn" and is_zero_approx(cue.legacy_rim_alpha))
	var rim: Node2D = view.fire._alpha_rims[fox]
	assert(rim.visible and rim.get_parent() == view._fox_cel and rim.show_behind_parent)
	assert(rim.material.get_shader_parameter("pose") == view._fox_cel.texture)
	assert(rim.material.get_shader_parameter("fox_motion"))
	assert(is_equal_approx(rim.material.get_shader_parameter("stroke_width_px"), 4.2))
	var giant_flame: float = cue.backdrop_flame_width()
	assert(giant_flame > normal_flame * 3.0)
	var zoom: Vector2 = view.cam.zoom
	view.cam.zoom *= .7
	for tick in 4: await physics_frame
	assert(is_equal_approx(cue.backdrop_flame_width(), giant_flame), "Zoom does not change the world-space flame size")
	view.cam.zoom = zoom
	for tick in 4: await physics_frame
	var proof := OS.get_environment("MEADOWS_BURN_RIM_PROOF")
	if not proof.is_empty():
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof) == OK)
	Thermal.apply(fox,"HYDRO",2)
	for tick in 5: await physics_frame
	assert(not rim.visible and fox.thermal_state.is_empty())
	view.fire.untrack_body(fox)
	await process_frame
	await process_frame
	assert(not is_instance_valid(rim))
	print("MEADOWS BURN RIM OK: original normal-size path, exact giant pose, extinguish and cleanup")
	quit(0)
