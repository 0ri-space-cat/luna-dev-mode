extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
var w:Node
var proof:=OS.get_environment("WAND_GLITCH_PROOF")
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await process_frame
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=down
		w._input(e)
func snap(name:String):
	if proof.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	root.add_child(w)
	await physics_frame
	var fox=w._fox
	w.actor.position=Vector2(560,440)
	w.actor.motion.reset_on_surface(w.actor.position,0)
	fox.position=Vector2(661,440)
	fox.motion.reset_on_surface(fox.position,0)
	fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	w.set_test_input(Vector2.ZERO)
	await frames(8)
	var art:Sprite2D=w._fox_cel
	var original:ShaderMaterial=art.material
	assert(w.hud.activate_tool("wand"))
	var point:Vector2=w._hack_pick_rect(fox).get_center()
	click(point)
	assert(w.editor.visible and w._target==fox.entity_id)
	await frames(ceili(hz*.36))
	assert(not w.WAND_GLITCH_ENABLED)
	assert(w._wand_glitch.art==null and art.material==original)
	var first:Variant=original.get_shader_parameter("hack_distortion")
	assert(first==null or is_zero_approx(float(first)))
	await snap("01-hack-original-contour")
	await frames(ceili(hz*.75))
	assert(w._wand_glitch.art==null and art.material==original)
	var later:Variant=original.get_shader_parameter("hack_distortion")
	assert(later==null or is_zero_approx(float(later)))
	assert(w._edit_size_outline.visible and w._edit_size_outline.get_parent()==art)
	w.close_target()
	assert(w._wand_glitch.art==null and art.material==original and art.is_visible_in_tree())
	# Remote has its own outline/rain but never leases the wand distortion.
	assert(w.hud.activate_tool("remote"))
	await frames(4)
	assert(w._wand_glitch.art==null and (original.get_shader_parameter("hack_distortion")==null or is_zero_approx(float(original.get_shader_parameter("hack_distortion")))))
	print("MEADOWS WAND GLITCH OK: approved normal contour, archived glitch disabled, no remote effect ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
