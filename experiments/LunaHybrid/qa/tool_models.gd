extends SceneTree
const Tools=preload("res://tools3d/held_tools.gd")
func _initialize():
	call_deferred("_review")
func _review():
	var world:=Node3D.new();root.add_child(world)
	var env:=WorldEnvironment.new();env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("dfdce9")
	world.add_child(env)
	var cam:=Camera3D.new();world.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=3.0
	cam.position=Vector3(0,0,9);cam.current=true
	var tools=["remote","gravity-gun","compass","pokeball","wand"]
	var instances:Array[Node3D]=[]
	for i in tools.size():
		var obj:=Tools.make(tools[i])
		assert(obj!=null and obj.get_child_count()>0,tools[i])
		world.add_child(obj);instances.append(obj)
		obj.position=Vector3((i-2)*.94,.37,0)
		obj.rotation_degrees=Vector3(0,[-10,-61,18,-20,0][i],0)
		var label:=Label3D.new();label.text=tools[i];label.pixel_size=.006;label.font_size=24;label.modulate=Color("492d5b");label.outline_size=0
		world.add_child(label);label.position=Vector3((i-2)*.94,-.30,.0)
	var base:=OS.get_environment("TOOL_PROOF")
	if base.is_empty():base="/tmp/tool-proof"
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(base+"-front.png")
	for i in instances.size():instances[i].rotation_degrees+=Vector3(12,104,0)
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(base+"-back.png")
	print("PASS: true 3D tool models, all "+str(instances.size())+" model IDs and both views saved")
	quit()
