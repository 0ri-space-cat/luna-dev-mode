extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
var w:Node
var proof:=OS.get_environment("NATIVE_SAMPLING_PROOF")
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	if b!=w.actor:b.set_parameter("behavior_mode","IDLE")
func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	w.qa_turtle_enabled=true
	root.add_child(w)
	await frames(8)
	w.cam.position_smoothing_enabled=false
	w.set_test_input(Vector2.ZERO)
	var fox=w._fox
	var turtle=w._turtle
	assert(is_instance_valid(turtle))
	place(w.actor,Vector2(560,420))
	place(fox,Vector2(658,425))
	place(turtle,Vector2(770,425))
	for body in [w.actor,fox,turtle]:assert(body.set_parameter("size",1.0))
	w.world_clock.set_time_of_day(720)
	await frames(15)
	var bodies:Array=[w.actor,fox,turtle]
	var arts:Array[Sprite2D]=[w.moon._sprite,w._fox_cel,w._turtle_cel]
	var source_sizes:Array[Vector2]=[]
	var source_heights:Array[float]=[]
	for art in arts:
		assert(art.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
		assert(FileAccess.get_file_as_string(art.material.shader.resource_path).contains("native_source_sampling"))
		source_sizes.append(art.texture.get_size())
		source_heights.append((art.get_global_transform_with_canvas()*art.get_rect()).size.y)
	await snap("01-normal")
	for scale_factor:float in [.5,.25,1.0]:
		for body in bodies:
			if scale_factor==.25:
				assert(body.can_apply_size_potion("SHRINK"))
				body.apply_size_potion("SHRINK",30.0)
			else:
				if scale_factor==1.0:
					body.potion_size_remaining=0.0
					body._finish_size_potion()
				assert(body.set_parameter("size",scale_factor),str([body.entity_id,scale_factor]))
		await frames(ceili(hz*.65))
		for i in arts.size():
			var art:Sprite2D=arts[i]
			assert(art.texture.get_size()==source_sizes[i],"Scaling must keep full native cel dimensions")
			var height:float=(art.get_global_transform_with_canvas()*art.get_rect()).size.y
			assert(absf(height/source_heights[i]-scale_factor)<.19)
		await snap("size-"+str(scale_factor))
	print("MEADOWS NATIVE SAMPLING OK: full source cels throughout shrink/restore, three real bodies ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
