extends SceneTree
const Scene=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
var p:Node
var hz:=30
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;RenderingServer.force_draw();await process_frame;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func click(at:Vector2,button_id:MouseButton):
	var m:=InputEventMouseMotion.new();m.position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.button_index=button_id;e.pressed=down;root.push_input(e,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_GHOST_PROOF")
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	var g:Node=w.gameplay;g.select_tool("portal-gun");p=g.portals
	for creature in g.foxes.values():creature.capture()
	assert(g.world_clock.set_time_of_day(30.));await frames(5)
	var a:=Stage.ground_point(Vector2(640,455));var b:=Stage.ground_point(Vector2(766,455))
	w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO;await frames(5)
	click(w.camera.unproject_position(a),MOUSE_BUTTON_LEFT);click(w.camera.unproject_position(b),MOUSE_BUTTON_RIGHT);await frames(hz);assert(p.pair_ready())
	Input.action_press("walk_forward")
	for i in hz*2:
		await physics_frame
		if p.player_transit.active():break
	Input.action_release("walk_forward");assert(p.player_transit.active())
	var saw:=false;var fixed:=OS.get_environment("LUNA_EXPECT_GHOST_SHADE")!="0"
	while p.player_transit.active():
		await physics_frame
		if not p.player_transit.active():break
		var ghosts:Array=p.player_transit.ghosts
		if ghosts[0].visible and ghosts[1].visible:
			var dark:Color=w.daylight.outside_ambient;var expected:=Vector3(dark.r,dark.g,dark.b) if fixed else Vector3.ONE
			for ghost:Node3D in ghosts:
				var m:ShaderMaterial=ghost.rig.get_node("body").material_override
				assert(m.get_shader_parameter("daylight_ambient")==expected and m.next_pass.get_shader_parameter("daylight_ambient")==expected)
			await shot("actual-portal-split-night");saw=true;break
	assert(saw)
	print("PASS real split portal ghost ","local night ambient" if fixed else "reproduced ungraded ghost at night")
	quit()
