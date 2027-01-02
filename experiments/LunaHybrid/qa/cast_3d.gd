extends SceneTree
const Studio=preload("res://cast/studio.gd")
func _initialize():call_deferred("test")

func test():
	var out:=OS.get_environment("CAST_PROOF")
	var scene=Studio.new()
	root.add_child(scene)
	scene.set_process(false)
	var seen:={}
	var video:=OS.get_environment("CAST_MOVIE")=="1" and DisplayServer.get_name()!="headless"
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
		if video:
			for i in 96:
				var yaw:=TAU*smoothstep(.03,1.,i/95.)
				scene.show_pose(yaw,i/24.,j!=4)
				await process_frame
				await RenderingServer.frame_post_draw
				var frame:=root.get_texture().get_image()
				assert(frame.save_jpg(out.path_join("frame-%04d.jpg"%(j*96+i)),.96)==OK)
	assert(seen.size()==15)
	await closeups(scene,out)
	if DisplayServer.get_name()!="headless":await outfit_views(scene,out)
	scene.free()
	if OS.get_environment("CAST_MEADOW")=="1":await in_meadow(out)
	print("PASS cast ",seen.keys())
	quit()

# Place visual actors on the real stage in QA only. No NPC bodies or save writes.
func in_meadow(out:String):
	var host=load("res://shell/session_3d.tscn").instantiate()
	host.preferences_path="user://cast_qa.cfg"
	root.add_child(host)
	current_scene=host
	for i in 12:await physics_frame
	var world=host.world
	var visitors:=[]
	for j in [2,3,1,4,0]:
		for v in visitors:v.free()
		visitors.clear()
		var ids:Array=Studio.GROUPS[j] if j!=0 else ["chibi"]
		for i in ids.size():
			var a=Studio.Actor.new()
			a.character=ids[i]
			world.add_child(a)
			a.scale=world.girl.scale
			var x:float=762.+(i-(ids.size()-1)*.5)*(82. if j==1 else 112.)
			var p:=Vector2(x,342.+10.*cos(i*2.))
			if j==0:p=Vector2(550,530)
			if j==4:p=Vector2(672.+i*188,371.)
			var floor_pos:Vector3=world.gameplay.floor_point(world.Stage.ground_point(p))
			assert(floor_pos.is_finite(),str(p))
			a.global_position=floor_pos
			a.rotation.y=.18-.16*i
			a.pose(.24,0.,.26*i)
			visitors.append(a)
		for i in 3:await process_frame
		if DisplayServer.get_name()=="headless":continue
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		assert(im.save_png(out.path_join("meadow-"+Studio.LABELS[j]+".png"))==OK)
	print("PASS cast on meadow")

# A fixed camera for comparing jaw, ears and eyes across all six actors.
func closeups(scene:Node3D,out:String):
	for yaw in [0.,.61,PI/2]:
		var sheet:=Image.create(1280,720,false,Image.FORMAT_RGBA8)
		for index in [2,3]:
			scene.present(index)
			for i in scene.models.size():
				var a=scene.models[i]
				a.position=Vector3((i-1)*1.13,-1.70*a.rig.scale.y-.067,0)
			scene.camera.size=1.99
			scene.camera.look_at_from_position(Vector3(0,0,9),Vector3.ZERO)
			scene.show_pose(yaw,.2,false)
			await process_frame
			if DisplayServer.get_name()=="headless":continue
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im,Rect2i(0,180,1280,360),Vector2i(0,(index-2)*360))
		if DisplayServer.get_name()!="headless":
			assert(sheet.save_png(out.path_join("portraits-%d.png"%roundi(rad_to_deg(yaw))))==OK)

# Check the overlap of hair, prints and sleeves during both arm swings.
func outfit_views(scene:Node3D,out:String):
	for index in [2,3]:
		scene.present(index)
		for i in scene.models.size():
			var a=scene.models[i]
			a.position=Vector3((i-1)*1.12,-1.23*a.rig.scale.y,0)
		scene.camera.size=1.89
		scene.camera.look_at_from_position(Vector3(0,0,9),Vector3.ZERO)
		for view in ["front","left","right"]:
			scene.show_pose(0. if view=="front" else .85,.35 if view=="left" else .85,view!="front")
			await process_frame
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			assert(im.save_png(out.path_join("outfit-%d-%s.png"%[index,view]))==OK)
		# Compare the foot silhouette, arch and tread at a fixed scale.
		scene.camera.size=1.12
		for i in scene.models.size():
			var a=scene.models[i]
			a.position=Vector3((i-1)*.65,-.33,0)
		for view in ["front","side","rear","step"]:
			var yaw:float={"front":.2,"side":PI/2,"rear":PI,"step":1.08}[view]
			scene.show_pose(yaw,.32,view=="step")
			await process_frame
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			assert(im.save_png(out.path_join("feet-%d-%s.png"%[index,view]))==OK)
	var oni=scene.models[0]
	for other in scene.models.slice(1):other.hide()
	scene.camera.size=1.04
	oni.position=Vector3(0,-.39,0)
	for i in 3:
		scene.show_pose([0.,.94,PI/2][i],[.2,.36,.78][i],i!=0)
		await process_frame
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		assert(im.save_png(out.path_join("joints-%d.png"%i))==OK)
