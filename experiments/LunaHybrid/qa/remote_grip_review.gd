extends SceneTree
# Real F5 input and native close-up review of the held right-hand Remote.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var ui:Node
var hz:=30
var proof:=""
var baseline:=false
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func click(p:Vector2):
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_GRIP_PROOF")
	baseline=OS.get_environment("LUNA_GRIP_BASELINE")=="1"
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;ui=g.hud
	var target:RigidBody3D
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="axolotl":target=b
		else:b.capture()
	target.global_position=w.start_pos+Vector3(1.05,.08,-.9);target.linear_velocity=Vector3.ZERO
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	g.select_tool("remote");await frames(3)
	var p:=Vector2.INF
	for f:float in [.60,.48,.35,.72,.24]:
		var pos:Vector2=w.camera.unproject_position(target.global_position+Vector3.UP*target.collider.shape.height*f)
		if g.target_fox(pos)==target and not ui.is_pointer_over_ui(pos):p=pos;break
	assert(p.is_finite())
	click(p);await frames(3)
	assert(ui.remote.visible)
	await shot("01-remote-in-game")
	if not baseline:await frames(hz*2)
	else:g.tool_show=20.
	await frames(9)
	assert(g.held_mesh.visible and g.tool_blend>.99)
	var hand:Node3D=g.grip.hands["R"]
	var actual_wrist:Vector3=w.girl.rig.get_bone_global_pose(w.girl.joints.WristR).origin
	var hand_anchor:Vector3=g.held_mesh.transform*hand.get_meta("wrist_anchor")
	print("remote wrist error ",actual_wrist.distance_to(hand_anchor))
	assert(actual_wrist.distance_to(hand_anchor)<(.07 if baseline else .02))
	assert(w.girl.rig.get_node("OpenPalmR").visible and w.girl.rig.get_node("OpenThumbR").visible)
	assert(w.girl.rig.get_node("OpenPalmL").visible)
	assert(hand.get_child_count()==0,"No generated fingers or second palm")
	assert(is_equal_approx(g.held_mesh.scale.x,.40),"Remote is physically smaller in hand")
	var original_mitten:MeshInstance3D=w.girl.rig.get_node("OpenPalmR")
	var wrist_pose:Transform3D=w.girl.rig.get_bone_global_pose(w.girl.joints.WristR)
	var center_local:Vector3=w.girl.rig.get_bone_global_rest(w.girl.joints.WristR).inverse()*original_mitten.get_aabb().get_center()
	var palm_center:Vector3=g.held_mesh.transform.affine_inverse()*(wrist_pose*center_local)
	print("Original mitten center in remote space ",palm_center)
	assert(palm_center.z<-.075 and palm_center.z>-.30 and absf(palm_center.x)<.24 and palm_center.y>-.36)
	await shot("02-held-open")
	if DisplayServer.get_name()!="headless":
		ui.hide()
		var cam:=Camera3D.new();w.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=1.65;cam.current=true
		var focus:Vector3=w.player.global_position+Vector3.UP*(.88*w.physical_size)
		cam.global_basis=w.camera.global_basis
		cam.global_position=focus+cam.global_basis.z*30.
		await shot("close-game-angle")
		var b:Basis=w.girl.global_basis.orthonormalized()
		for angle:float in [-.7,0.,.75,1.9]:
			cam.position=focus+b*Vector3(sin(angle)*2.8,1.25,cos(angle)*2.8)
			cam.look_at(focus)
			await shot("close-"+str(angle))
		cam.queue_free();ui.show();w.camera.current=true
	if not baseline:
		for down in [true,false]:
			var e:=InputEventKey.new();e.physical_keycode=KEY_ESCAPE;e.keycode=KEY_ESCAPE;e.pressed=down;Input.parse_input_event(e)
		await frames(hz)
		assert(not ui.remote.visible and not g.held_mesh.visible)
		assert(w.girl.rig.get_node("OpenPalmR").visible and w.girl.rig.get_node("OpenThumbR").visible)
	print("PASS Remote actual grip and sustained hold ",hz)
	quit()
