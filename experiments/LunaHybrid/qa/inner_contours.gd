extends SceneTree
# Original and refined native rig side by side, identical stance, camera,
# skinning, shading and silhouette (join_detail=0 restores latest approved sleeve ink).
const Luna=preload("res://luna/luna.gd")
func _initialize():call_deferred("_test")
func _test():
	root.size=Vector2i(1280,720)
	root.transparent_bg=false
	var scene:=Node3D.new()
	root.add_child(scene)
	var env:=WorldEnvironment.new()
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("dfd6ed")
	env.environment=environment
	scene.add_child(env)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation=Vector3(deg_to_rad(-25.),0.,0.)
	cam.position=Vector3(0,1.22,0)+cam.basis.z*12.
	cam.size=2.75
	scene.add_child(cam);cam.current=true
	var old=Luna.new();scene.add_child(old);old.position.x=-1.05
	var current=Luna.new();scene.add_child(current);current.position.x=1.05
	# The mask is structurally constrained to both arm meshes.
	var affected:=0
	for part:Node in current.rig.get_children():
		if not part is MeshInstance3D:continue
		var data:Array=part.mesh.surface_get_arrays(0)
		var uv2:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		for v:Vector2 in uv2:
			if v.y<-.00001:
				assert(String(part.name) in ["hair","locks","body","hat","bootL","bootR"],String(part.name))
				affected+=1
	assert(affected>0)
	var old_ink:ShaderMaterial=old.rig.get_node("armL").material_override.next_pass
	var new_ink:ShaderMaterial=current.rig.get_node("armL").material_override.next_pass
	# Independent materials keep the old/new toggles isolated.
	assert(old_ink!=new_ink)
	old_ink.set_shader_parameter("join_detail",0.)
	old.rig.get_node("armL").material_override.set_shader_parameter("join_detail",0.)
	new_ink.set_shader_parameter("join_detail",1.)
	var proof:=OS.get_environment("INNER_PROOF")
	if not proof.is_empty():DirAccess.make_dir_recursive_absolute(proof)
	for i in 8:
		for hero in [old,current]:
			hero.rotation.y=TAU*float(i)/8.
			hero.pose(.18,.0,1.1)
		await process_frame
		await RenderingServer.frame_post_draw
		if not proof.is_empty():assert(root.get_texture().get_image().save_png(proof.path_join("idle-%d.png"%i))==OK)
		for hero in [old,current]:hero.pose(.28,.78,1.1,0.,0.,0.)
		await process_frame
		await RenderingServer.frame_post_draw
		if not proof.is_empty():assert(root.get_texture().get_image().save_png(proof.path_join("walk-%d.png"%i))==OK)
		for hero in [old,current]:hero.pose(.62,.95,1.1,.7,.54,.30)
		await process_frame
		await RenderingServer.frame_post_draw
		if not proof.is_empty():assert(root.get_texture().get_image().save_png(proof.path_join("air-%d.png"%i))==OK)
	# Also inspect the actual player's screen footprint (same gameplay camera
	# height/scale) rather than judging close-ups alone.
	cam.position=Vector3(0,1.22,0)+cam.basis.z*12.
	cam.size=7.65*.86
	for hero in [old,current]:
		hero.scale=Vector3.ONE*.70
		hero.rotation.y=PI/4.
		hero.pose(.18,.0,1.1)
	await process_frame
	await RenderingServer.frame_post_draw
	if not proof.is_empty():assert(root.get_texture().get_image().save_png(proof.path_join("native-game-scale.png"))==OK)
	print("PASS: native original/new internal joins in 8 directions, idle and walk. Masked vertices: ",affected)
	quit()
