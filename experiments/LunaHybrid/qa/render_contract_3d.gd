extends "res://qa/water_round_art_3d.gd"
## Render comparison of the actual meadow, held wand, fox and transparent
## capture bubble. No replacement scene, model, shader, or gameplay tuning.
const SIZE := Vector2i(1280,720)
var logic_only := false
var stats: Array[Dictionary] = []
var requested_renderer := ""
var timings: Dictionary = {}

func fail(message: String):
	push_error(message)
	quit(1)

func capture_frame(label: String):
	if logic_only:
		print("LOGIC_FRAME ",label)
		return
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if pic == null or pic.is_empty() or pic.get_size() != SIZE:
		fail("Missing native frame or wrong resolution: "+label)
		return
	if pic.save_png(proof.path_join(label+".png")) != OK:
		fail("Could not save frame: "+label)
		return
	stats.append({"frame":label,"width":pic.get_width(),"height":pic.get_height(),
		"camera_size":w.camera.size,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)})

func measure_steady_scene():
	if logic_only:
		return
	# CPU wall-clock intervals between rendered frames, not GPU timings.
	# Warm up resource compilation; measure the same wand pose on every backend.
	g.tool_show = 15.
	for i in 30:
		await RenderingServer.frame_post_draw
	var ms: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in 90:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		ms.append(float(now-last)/1000.)
		last = now
	ms.sort()
	timings = {"samples":ms.size(),"median_ms":ms[ms.size()/2],
		"p95_ms":ms[mini(ms.size()-1,int(floor(ms.size()*.95)))],
		"kind":"wall-clock frame intervals; driver vsync can still apply"}

func _test():
	logic_only = OS.get_environment("LUNA_RENDER_LOGIC_ONLY") == "1"
	requested_renderer = OS.get_environment("LUNA_RENDER_EXPECTED")
	var actual := RenderingServer.get_current_rendering_method()
	if not logic_only and (DisplayServer.get_name() == "headless" or requested_renderer != actual):
		fail("Native requested renderer unavailable: "+requested_renderer+" -> "+actual)
		return
	hz = 60
	Engine.physics_ticks_per_second = hz
	root.size = SIZE
	proof = OS.get_environment("LUNA_RENDER_PROBE_OUT")
	if not logic_only:
		if proof.is_empty() or DirAccess.make_dir_recursive_absolute(proof) != OK:
			fail("Native proof output is required")
			return
	w = Meadow.instantiate()
	root.add_child(w)
	current_scene = w
	await frames(hz/2)
	assert(w.player.is_on_floor())
	g = w.gameplay
	water = g.water_spell
	var fox: Node = g.foxes["MEADOWS_FOX"]
	# Deterministic encounter. Other creatures are hidden through the actual
	# custody API, never through an artificial renderer.
	for body in g.foxes.values():
		body.capture()
	var at: Vector3 = g.floor_point(w.player.global_position+Vector3(-1.75,0.,-.4))
	assert(fox.release_at(at))
	fox.record.set_parameter("ai_enabled",false)
	fox.record.set_parameter("behavior_mode","IDLE")
	g.select_tool("wand")
	var slot: int = g.hud.magic.slots.find(14)
	assert(slot >= 0)
	var slot_screen: Vector2 = g.hud.hud.spell_center(slot)
	motion(slot_screen)
	button(slot_screen,true)
	button(slot_screen,false)
	await frames(3)
	assert(g.spell == 14)
	var aim: Vector3 = fox.global_position+Vector3.UP*.4*fox.size_current
	g.show_tool(aim)
	g.tool_show = 2.
	await frames(12)
	assert(g.held_mesh.visible and (g.active_tool == "wand"))
	await capture_frame("01-gameplay-wand")
	key(KEY_2,true)
	key(KEY_2,false)
	await frames(30)
	var close_size: float = w.camera.size
	await capture_frame("02-close-wand")
	key(KEY_1,true)
	key(KEY_1,false)
	await frames(30)
	assert(w.camera.size > close_size)
	# Exact real starter short cast, not a manually drawn bubble.
	var p: Vector2 = w.camera.unproject_position(fox.global_position+Vector3.UP*.4*fox.size_current)
	motion(p)
	key(KEY_SHIFT,true)
	await frames(ceili(.19*hz))
	button(p,true)
	button(p,false)
	key(KEY_SHIFT,false)
	for i in hz:
		await physics_frame
		if water.bubbles.has(fox.get_instance_id()):
			break
	assert(water.bubbles.has(fox.get_instance_id()))
	await frames(ceili(.85*hz))
	check(fox)
	await capture_frame("03-water-front")
	fox.model.rotation.y += PI*.5
	await frames(2)
	check(fox)
	await capture_frame("04-water-side")
	g.select_tool("prism")
	g.show_tool(aim)
	g.tool_show = 4.
	await frames(20)
	assert(g.active_tool == "prism" and g.held_name == "prism" and g.held_mesh.visible)
	await capture_frame("05-gameplay-prism")
	key(KEY_2,true)
	key(KEY_2,false)
	await frames(30)
	assert(is_equal_approx(w.camera.size,close_size))
	await capture_frame("06-close-prism")
	key(KEY_1,true)
	key(KEY_1,false)
	g.select_tool("wand")
	await frames(30)
	var matched := OS.get_environment("LUNA_RENDER_MATCHED") == "1"
	if not logic_only and not matched:
		# Timing follows all screenshots, so benchmarking cannot shift the visual sequence.
		for i in 12*hz:
			if water.bubbles.is_empty():break
			await physics_frame
		assert(water.bubbles.is_empty())
		await frames(2*hz)
		g.show_tool(fox.global_position+Vector3.UP*.4*fox.size_current)
		await measure_steady_scene()
	if not logic_only:
		var meta := {"matched":matched,"requested_renderer":requested_renderer,"renderer":actual,
			"driver":RenderingServer.get_current_rendering_driver_name(),
			"display":DisplayServer.get_name(),"gpu":RenderingServer.get_video_adapter_name(),
			"size":[SIZE.x,SIZE.y],"physics_hz":hz,"frames":stats,
			"msaa_3d":int(root.msaa_3d),"frame_timings":timings}
		var f := FileAccess.open(proof.path_join("render.json"),FileAccess.WRITE)
		assert(f != null)
		f.store_string(JSON.stringify(meta,"  "))
		assert(stats.size()==6)
	print("PASS RENDER CONTRACT ", "LOGIC ONLY — no visual result" if logic_only else actual+" native frames")
	quit()
