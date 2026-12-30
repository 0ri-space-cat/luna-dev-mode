extends SceneTree
# Visually review the real character rig from the actual gameplay camera,
# normal and close, not a stand-in portrait or isolated Blender render.
const Meadow=preload("res://meadow.tscn")
var w:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var event:=InputEventKey.new()
	event.physical_keycode=k;event.keycode=k;event.pressed=down
	Input.parse_input_event(event);Input.flush_buffered_events()
func shot(label:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("HYBRID_MODEL_PROOF")
	w=Meadow.instantiate()
	root.add_child(w);current_scene=w
	await frames(hz/2)
	assert(w.player.is_on_floor())
	await shot("00-normal")
	key(KEY_2,true);key(KEY_2,false)
	await frames(roundi(.5*hz))
	await shot("01-close")
	var directions:=[[KEY_D],[KEY_D,KEY_S],[KEY_S],[KEY_S,KEY_A],[KEY_A],[KEY_A,KEY_W],[KEY_W],[KEY_W,KEY_D]]
	for i in 8:
		w.reset_player()
		await frames(hz/4)
		for k:Key in directions[i]:key(k,true)
		await frames(roundi(.35*hz))
		await shot("walk-%d"%i)
		for k:Key in directions[i]:key(k,false)
		await frames(roundi(.18*hz))
	w.reset_player()
	await frames(hz/4)
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frames(roundi(.33*hz))
	assert(not w.player.is_on_floor())
	await shot("jump")
	await frames(roundi(.65*hz))
	assert(w.player.is_on_floor())
	print("PASS MODEL: actual 8 compass walk poses, close/normal, jump and landing ",hz)
	quit()
