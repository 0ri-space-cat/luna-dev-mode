extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=true;root.push_input(e,true)
	e.pressed=false;root.push_input(e,true)
func shot(name:String):
	var d:=OS.get_environment("LUNA_UNDERLAYER_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d);assert(root.get_texture().get_image().save_png(d.path_join(name+".png"))==OK)
func witness(label:String)->bool:
	var stage:Node3D=w.stage
	stage.set_code_filter(true)
	var colliders:Array[StaticBody3D]=stage.collision_bodies.duplicate()
	var pos:Vector3=w.player.position
	var mask:int=w.player.collision_mask
	var prior:Array=[]
	for b:StaticBody3D in colliders:prior.append([b.get_rid(),b.get_child(0).shape.get_rid(),b.collision_layer,b.transform])
	await shot(label+"-normal")
	tap(KEY_F8);await frames(3)
	assert(stage.underlayer_visible and w.player.collision_mask==mask and w.player.position.distance_to(pos)<.04 and w.player.is_on_floor())
	assert(stage.underlayer_plate.visible and stage.underlayer_plate.material_override.get_shader_parameter("code_enabled")==true)
	assert(stage.underlayer_plate.material_override.get_shader_parameter("region_mask") is Texture2D)
	for m in stage.code_surfaces:assert(not m.visible)
	await shot(label+"-painted-code")
	stage.set_code_filter(false);await frames(2)
	for m in stage.code_surfaces:assert(not m.visible)
	assert(stage.underlayer_plate.visible and stage.underlayer_plate.material_override.get_shader_parameter("code_enabled")==false)
	await shot(label+"-painted-clean")
	stage.set_code_filter(true);stage.set_projection_debug(true);await frames(2)
	assert(not stage.underlayer_plate.visible)
	var matched:=0
	for b:StaticBody3D in colliders:
		var m:=stage.get_node(str(b.name)+"ActualSurface") as MeshInstance3D
		assert(m!=null and m.visible and m.get_meta("source_body_rid")==b.get_rid())
		var raw:PackedVector3Array=b.get_child(0).shape.get_faces()
		var visual:PackedVector3Array=m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert(raw.size()==visual.size() and m.transform.is_equal_approx(b.transform*b.get_child(0).transform))
		for i in raw.size():assert(raw[i].distance_to(visual[i])<0.000002,str([b.name,i,raw[i],visual[i],raw[i].distance_to(visual[i])]))
		assert(int(m.get_meta("physical_edge_count"))>0)
		matched+=raw.size()/3
	await shot(label+"-exact-guide")
	stage.set_projection_debug(false);await frames(2)
	assert(stage.underlayer_plate.visible)
	tap(KEY_F8);await frames(3)
	assert(not stage.underlayer_visible and w.player.collision_mask==mask)
	for i in colliders.size():
		var b:StaticBody3D=stage.collision_bodies[i];assert(b==colliders[i]);assert([b.get_rid(),b.get_child(0).shape.get_rid(),b.collision_layer,b.transform]==prior[i]);assert(not stage.get_node(str(b.name)+"ActualSurface").visible)
	print("EXACT SOURCE TRIANGLES ",label," ",matched)
	return true
func passage()->bool:
	var stage:Node3D=w.stage
	var entry:Vector3=stage.ground_point(Vector2(530,169));var dest:Vector3=stage.ground_point(Vector2(530,115))
	assert(stage.physical_slice and stage.is_walkable(entry) and stage.is_walkable(dest))
	w.player.position=entry+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	await frames(hz/2);assert(w.player.is_on_floor())
	await shot("03a-passage-mouth-normal")
	Input.action_press("walk_forward");await frames(40);Input.action_release("walk_forward");await frames(5)
	var reached:Vector3=w.player.position
	assert(reached.z<entry.z-.65 and stage.is_walkable(reached) and w.player.is_on_floor(),str([entry,dest,reached]))
	await shot("03b-behind-waterfall-normal")
	var body_at:Vector3=w.player.position
	tap(KEY_F8);await frames(3)
	assert(stage.underlayer_visible and stage.curtain.visible==false and stage.underlayer_plate.visible and w.player.position.distance_to(body_at)<.04)
	var side_query:=PhysicsRayQueryParameters3D.create(body_at+Vector3.UP*.45,body_at+Vector3.UP*.45+Vector3.RIGHT*.75,8)
	var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(side_query)
	assert(not hit.is_empty() and hit.collider in stage.collision_bodies,str(hit))
	await frames(12)
	var top:Vector2=w.camera.unproject_position(w.player.position+Vector3.UP*1.57)
	assert(top.y>=0.0,str(["body top cropped",top]))
	await shot("03c-actual-hidden-passage")
	Input.action_press("walk_back");await frames(42);Input.action_release("walk_back");await frames(5)
	assert(w.player.position.z>body_at.z+.65 and w.player.is_on_floor())
	await shot("03d-return-through-same-physical-path")
	tap(KEY_F8);await frames(3)
	assert(not stage.underlayer_visible and stage.curtain.visible)
	print("PASS real hidden route, actual input traverses both modes, side ray hits same collision")
	return true

func lake_depth_witness()->bool:
	var stage:Node3D=w.stage
	assert(stage.physical_depth)
	var heights:Array[float]=[]
	for d:float in [-16.,0.,7.,35.,100.]:
		var p:Vector3=stage.ground_point(Vector2(610.,stage.shore_y(610.)-d))
		var expected:float=stage.height_at(Vector2(p.x,p.z))
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.,p-Vector3.UP*2.,1)
		var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(ray)
		assert(not hit.is_empty() and hit.collider==stage.collision_bodies[0])
		assert(absf(expected-(hit.position as Vector3).y)<.0001,str([d,expected,hit.position]))
		heights.append(expected)
		assert(stage.in_water(p+Vector3.UP*expected)==(d>0.))
		assert(stage.copy_water(p+Vector3.UP*expected)==(d>=35.))
	assert(absf(heights[0])<.0001 and heights[-1]<-.5)
	var deep:Vector3=stage.ground_point(Vector2(610.,stage.shore_y(610.)-35.))
	w.player.position=deep+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz);assert(w.player.is_on_floor() and w.player.position.y<-.12 and stage.copy_water(w.player.position))
	await shot("04a-real-depth-normal")
	tap(KEY_F8);await frames(3);assert(stage.underlayer_plate.visible and not stage.underlayer_water_mesh.visible)
	await shot("04b-painted-registered-real-depth")
	stage.set_projection_debug(true);await frames(3);assert(stage.underlayer_water_mesh.visible)
	await shot("04c-actual-water-guide")
	stage.set_projection_debug(false);tap(KEY_F8);await frames(3);assert(not stage.underlayer_water_mesh.visible)
	print("PASS real bathymetry ray match and copy-depth threshold ", heights)
	return true

func _test():
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz);w.underlayer_data_stream.enabled=false
	assert(w.player.is_on_floor())
	if not await witness("01-meadow"):quit(1);return
	if w.stage.physical_slice and not await passage():quit(1);return
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/2);assert(w.lake.near_gate());tap(KEY_E);await frames(hz/2)
	assert(w.lake.inside and w.player.is_on_floor())
	if not await witness("02-lake"):quit(1);return
	if w.stage.physical_depth and not await lake_depth_witness():quit(1);return
	print("PASS real same meshes and colliders across both modes, Meadow and Lake, no alternate physics")
	quit()
