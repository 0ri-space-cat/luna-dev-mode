extends SceneTree
## Native editor/artist guide: same camera and authored geometry, no actors,
## no HUD, no separate manually drawn collision diagram.
const Stage=preload("res://world/hybrid_stage.gd")
var out:=""
func _initialize():call_deferred("_test")
func shot(label:String):
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(label+".png"))==OK)
func _test():
	root.size=Vector2i(1280,720);out=OS.get_environment("LUNA_GUIDE_PROOF")
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	var world:=Node3D.new();root.add_child(world)
	var cam:=Camera3D.new();world.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=Stage.HEIGHT;cam.rotation=Vector3(-Stage.PITCH,0,0);cam.position=Stage.FOCUS+cam.basis.z*Stage.DISTANCE;cam.current=true
	var stage:=Stage.new();world.add_child(stage);stage.setup(cam);stage.set_art_variant(3)
	assert(stage.physical_slice and stage.layout.version==1)
	await shot("01-art-reference")
	stage.set_underlayer(true);await shot("02-exact-projection-guide")
	var manifest:Dictionary={"canvas":[1280,720],"projection":"orthographic", "camera_height":Stage.HEIGHT,"pitch_radians":Stage.PITCH,"objects":[]}
	for body in stage.collision_bodies:
		var points:Array=[]
		for v:Vector3 in body.get_child(0).shape.get_faces():
			var p:=cam.unproject_position(body.to_global(v));points.append([p.x,p.y])
		manifest.objects.append({"id":str(body.name),"role":body.get_meta("structure_role","wall"),"triangles_projected_px":points})
	assert(manifest.objects.size()>=4)
	if not out.is_empty():
		var f:=FileAccess.open(out.path_join("03-projected-geometry.json"),FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(manifest,"  "));f.close()
	print("PASS real projection guide, ",manifest.objects.size()," physical mesh objects, same camera transform, no HUD/actors.")
	quit()
