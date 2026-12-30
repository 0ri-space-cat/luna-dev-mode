extends SceneTree
# Real keyboard/physics through F5. Collision meshes are compared directly
# with the visible mesh triangle arrays; no screen-space polygon checks.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/sculpted_stage.gd")
var w:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func tick(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var event:=InputEventKey.new()
	event.physical_keycode=k;event.keycode=k;event.pressed=down
	Input.parse_input_event(event);Input.flush_buffered_events()
func shot(label:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK)
func place(p:Vector2,y:float=0.):
	w.player.position=Stage.ground_point(p,y)+Vector3.UP*.13
	w.player.velocity=Vector3.ZERO;w.girl.reset_motion()
	await tick(hz/4)
func geometry_check():
	var vertices:=0
	var triangles:=0
	var bodies:=0
	for n:Node in w.stage.get_children():
		if not n is MeshInstance3D:continue
		var m:MeshInstance3D=n
		var data:Array=m.mesh.surface_get_arrays(0)
		var pts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normal:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		for v:Vector3 in pts:assert(v.is_finite(),str([m.name,v]))
		for v:Vector3 in normal:assert(v.is_finite())
		vertices+=pts.size()
		if m.has_meta("collision_body"):
			var body:StaticBody3D=m.get_node(m.get_meta("collision_body"))
			var shape:ConcavePolygonShape3D=body.get_child(0).shape
			var faces:PackedVector3Array=m.mesh.get_faces()
			var collision:PackedVector3Array=shape.get_faces()
			assert(faces.size()==collision.size(),str([m.name,faces.size(),collision.size()]))
			for i in range(0,faces.size(),maxi(1,faces.size()/137)):
				assert(faces[i].distance_to(collision[i])<.000001,str([m.name,i]))
			bodies+=1;triangles+=faces.size()/3
		# No display of the complete original screen/matte.
		assert(not String(m.name).contains("Painting") and not String(m.name).contains("CameraReserve"))
		assert(m.material_override is ShaderMaterial)
		var shader:Shader= m.material_override.shader
		assert(not shader.resource_path.contains("painted_projection") and not shader.resource_path.contains("falls.gdshader"))
	print("EXACT VISUAL COLLISION ",bodies," bodies ",triangles," triangles; total ",vertices," finite vertices")
	assert(bodies>=12 and triangles>10000)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("SCULPT_WORLD_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await tick(hz/2)
	assert(w.player.is_on_floor())
	geometry_check()
	await shot("00-spatial-meadow")
	# The tree's rendered trunk, not a portion of the turf, owns the collider.
	var base:Vector3=w.stage.obstacles[0]
	var trunk_hits:=0
	var center:=base+Vector3.UP*.66
	for i in 12:
		var angle:=float(i)*TAU/12.
		var start:=center+Vector3(cos(angle),0.,sin(angle))*.80
		var ray:=PhysicsRayQueryParameters3D.create(start,center,1)
		var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and String(hit.collider.name).contains("TreeTrunk"):trunk_hits+=1
	assert(trunk_hits>0,"Tree must have reachable spatial trunk faces")
	print("TREE TRUNK ",trunk_hits," angular ray contacts")
	if not proof.is_empty() and DisplayServer.get_name()!="headless":
		# QA-only alternate angle proves all exposed surfaces are real.
		w.set_physics_process(false)
		var cam:Camera3D=w.camera
		var old:=cam.transform
		var focus:=Vector3(0.,.55,0.)
		cam.rotation=Vector3(deg_to_rad(-33.),deg_to_rad(13.),0.)
		cam.position=focus+cam.basis.z*Stage.DISTANCE
		await shot("00b-alternate-spatial-camera")
		cam.transform=old;w.set_physics_process(true)
	# Abrupt reversals in both directions. The brim remains exactly
	# attached to the head, while the independent tip still moves.
	var max_root:=0.
	var max_tip:=0.
	for i in 5:
		var k:Key=KEY_D if i%2==0 else KEY_A
		key(k,true);key(KEY_SHIFT,true)
		for j in roundi(hz*.28):
			await physics_frame
			var rig:Skeleton3D=w.girl.rig
			max_root=maxf(max_root,rig.get_bone_pose_rotation(w.girl.joints.HatRoot).angle_to(Quaternion.IDENTITY))
			max_tip=maxf(max_tip,rig.get_bone_pose_rotation(w.girl.joints.HatTip).angle_to(Quaternion.IDENTITY))
			if i==1 and j in [1,3,5]:await shot("reverse-%d"%j)
		key(k,false)
	key(KEY_SHIFT,false)
	assert(max_root<.00001 and max_tip>.12,str([max_root,max_tip]))
	print("HAT ROOT ",max_root," TIP ",max_tip)
	# Real shrub has a physical volume. Approach the right foreground
	# from the meadow, hit exactly the visible shrub, then back away.
	await place(Vector2(1020,518))
	assert(w.player.is_on_floor())
	key(KEY_D,true)
	var bush_hits:=0
	for i in roundi(hz*1.35):
		await physics_frame
		for j in w.player.get_slide_collision_count():
			if String(w.player.get_slide_collision(j).get_collider().name).contains("DenseShrubs"):bush_hits+=1
	key(KEY_D,false)
	print("BUSH HITS ",bush_hits," at ",w.player.position)
	assert(bush_hits>0)
	await shot("01-shrub-contact")
	key(KEY_A,true);await tick(roundi(hz*.4));key(KEY_A,false)
	# Walk from the dry central meadow into the actual waterfall basin.
	await place(Vector2(500,246))
	assert(w.player.is_on_floor())
	key(KEY_W,true)
	var wet_frames:=0
	var lowest:=0.
	for i in roundi(hz*1.15):
		await physics_frame
		assert(w.player.position.is_finite() and w.player.velocity.is_finite())
		lowest=minf(lowest,w.player.position.y)
		if w.stage.in_water(w.player.position):wet_frames+=1
	key(KEY_W,false)
	print("BASIN wet_frames ",wet_frames," lowest ",lowest," at ",w.player.position)
	assert(wet_frames>hz*.20 and lowest<-.42 and w.player.is_on_floor())
	await shot("02-lower-water")
	# Walk in the basin with stable submerged feet, then jump back to land.
	var wet_origin:Vector3=w.player.position
	key(KEY_S,true);await tick(roundi(hz*.20))
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await tick(roundi(hz*.85));key(KEY_S,false)
	print("BASIN EXIT ",w.player.position," wet origin ",wet_origin)
	assert(w.player.position.y>-.12 and w.player.is_on_floor())
	await shot("03-back-on-land")
	# Confirm local cliff collision and that a real jump can reach its top.
	await place(Vector2(1115,243))
	assert(w.player.is_on_floor())
	key(KEY_W,true)
	var cliff_hits:=0
	for i in roundi(hz*.9):
		await physics_frame
		for j in w.player.get_slide_collision_count():
			if String(w.player.get_slide_collision(j).get_collider().name).contains("RightTerraceCliff"):cliff_hits+=1
	key(KEY_W,false)
	print("CLIFF CONTACT ",cliff_hits," pos ",w.player.position)
	assert(cliff_hits>0)
	await shot("04-cliff-contact")
	key(KEY_W,true);key(KEY_SPACE,true);key(KEY_SPACE,false)
	var climbed:=false
	for i in roundi(hz*1.2):
		await physics_frame
		if w.player.is_on_floor() and w.player.position.y>.8:climbed=true;break
	key(KEY_W,false)
	print("TERRACE ",climbed," ",w.player.position)
	assert(climbed)
	await shot("05-terrace-arrival")
	print("PASS SPATIAL: same triangles for render/collision, fixed hat seat, shrubs, water, cliff and terrace")
	quit()
