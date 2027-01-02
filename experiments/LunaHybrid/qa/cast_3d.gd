extends SceneTree
const Studio=preload("res://cast/studio.gd")
func _initialize():call_deferred("test")

func test():
	var out:=OS.get_environment("CAST_PROOF")
	var scene=Studio.new()
	root.add_child(scene)
	scene.set_process(false)
	var seen:={}
	for j in Studio.GROUPS.size():
		scene.present(j)
		for a in scene.models:
			assert(a.rig.get_bone_count()>=19 and not seen.has(a.character))
			seen[a.character]=true
			assert(a.rig.get_child(0).material_override.shader==preload("res://luna/cel.gdshader"))
			assert(a.rig.get_child(0).material_override.next_pass.shader==preload("res://luna/line.gdshader"))
			for hz in [30,60]:
				for i in hz:
					a.motion_pose(float(i)/hz,1.,float(i)/hz,0.,0.,0.,1./hz,Vector3.BACK,true)
					assert(a.rig.get_bone_global_pose(a.joints.FootL).is_finite())
		var views:={"front":0.,"turn":.64,"profile":PI/2,"back":PI,"walk":.92,"step":.92}
		for view in views:
			scene.show_pose(views[view],.15 if view!="step" else .65,view in ["walk","step"])
			await process_frame
			if DisplayServer.get_name()=="headless":continue
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			assert(im.get_size()==Vector2i(1280,720))
			assert(im.save_png(out.path_join(Studio.LABELS[j]+"-"+view+".png"))==OK)
	print("PASS cast ",seen.keys())
	quit()
