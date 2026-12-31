extends SceneTree
const Tools=preload("res://tools3d/held_tools.gd")
const Preview=preload("res://tools3d/tool_preview.gd")
const Meadow=preload("res://meadow.tscn")
var proof:=""
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(proof.path_join(name+".png"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("TOOL_PROOF")
	if not proof.is_empty():DirAccess.make_dir_recursive_absolute(proof)
	var board:=Node3D.new();root.add_child(board)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("f7f4fb");board.add_child(env)
	var cam:=Camera3D.new();board.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=5.1;cam.position=Vector3(0,0,9);cam.current=true
	for i in Tools.IDS.size():
		var id:String=Tools.IDS[i]
		var item:=Tools.make(id);assert(is_instance_valid(item) and item.get_child_count()>0,id)
		board.add_child(item)
		var bounds:=Tools.bounds(item)
		assert(bounds.size.x>.01 and bounds.size.y>.01 and bounds.size.z>.01,id)
		var offset:=Vector3(float(i%5-2)*1.6,1.66-float(i/5)*1.20,0)
		item.rotation_degrees=Vector3(-10,-24,0)
		item.position=offset-item.basis*bounds.get_center()
		var label:=Label3D.new();label.text=id;label.pixel_size=.007;label.font_size=22;label.modulate=Color("492d5b");label.outline_size=0;board.add_child(label);label.position=offset-Vector3(0,.52,0)
	await frames(8);await snap("01-all-19-models")
	board.queue_free();await process_frame
	var w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz)
	var g=w.gameplay
	for id in Tools.IDS:
		g.select_tool(id)
		g.show_tool(w.player.global_position+Vector3(0,1.2,2))
		g.tool_show=1.5
		await frames(ceili(hz/3.0))
		assert(g.tool_is_carried(id) and g.active_tool==id and g.held_name==id and g.held_mesh.visible,id)
		# The flute has its own two-wrist playing/grip contract, independent
		# of the generic dual-handed book and laptop pose.
		assert(g.grip.hands.size()==(2 if id in ["flute","laptop","catalog","bestiary"] else 1),id)
		assert(w.girl.rig.get_node("OpenPalmR").visible==(id=="remote"))
		var design_bounds:AABB=Tools.bounds(g.held_mesh)
		var actual_bounds:Vector3=design_bounds.size*g.held_mesh.scale
		print(id," held physical dimensions ",actual_bounds)
		if id=="remote":assert(actual_bounds.y<.34 and g.grip.hands["R"].get_child_count()==0)
		if id not in ["wand","gravity-gun","portal-gun","scanner"]:assert(actual_bounds.length()<.79,id+" handheld prop too large")
		var wrist_error:=0.
		for side in g.grip.hands:
			var anchor:Vector3=g.grip.hands[side].get_meta("wrist_anchor")
			var wrist:Vector3=w.girl.rig.get_bone_global_pose(w.girl.joints["Wrist"+side]).origin
			wrist_error=maxf(wrist_error,wrist.distance_to(g.held_mesh.transform*anchor))
		print(id," max wrist to modeled grip anchor ",wrist_error)
		assert(wrist_error<.1,id)
		if id in ["portal-gun","gravity-gun","scanner"]:
			var muzzle:Vector3={"portal-gun":Vector3(0.,.14,.338),"gravity-gun":Vector3(0.,.146,.295),"scanner":Vector3(0.,.155,.281)}[id]
			var origin:Vector3=g.held_mesh.to_global(muzzle)
			var direction:Vector3=origin.direction_to(g.tool_aim)
			assert(direction.dot(g.held_mesh.global_basis.z.normalized())>.93,id+" actual emitter must point towards target")

		await snap("held-"+id)
	print("PASS 19 volumetric tools, 19 actual scene held poses, wrist IK and emitter aim at ",hz," Hz")
	quit()
