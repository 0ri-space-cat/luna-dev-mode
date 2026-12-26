extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await process_frame
func check(condition:bool, message:String)->bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
func mouse_at(p:Vector2):
	Input.warp_mouse(p)
	var m:=InputEventMouseMotion.new()
	m.position=p
	root.push_input(m,true)
func _test():
	if DisplayServer.get_name()=="headless":
		print("HIRES CURSOR requires native display")
		quit(0)
		return
	root.size=Vector2i(1280,800)
	DisplayServer.window_move_to_foreground()
	root.grab_focus()
	var shell=Session.instantiate()
	shell.profile_path="user://hires_cursor_test_%d.json"%OS.get_process_id()
	shell.display_path="user://hires_cursor_test_%d.cfg"%OS.get_process_id()
	root.add_child(shell)
	await frames(12)
	var c=shell._hires_cursor
	if not check(is_instance_valid(c),"native high-res cursor not installed"):return
	mouse_at(Vector2(440,330))
	await frames(8)
	if not check(c.art.visible and c.art.texture.get_size()==Vector2(64,64),"native prism missing or focus lost"):return
	if not check(c.art.size==Vector2(32,32) and c.art.position.distance_to(root.get_mouse_position()-Vector2(4,4))<1,"native logical size or hotspot"):return
	if not check(Input.mouse_mode==Input.MOUSE_MODE_HIDDEN,"native system cursor should be hidden"):return
	var path:=OS.get_environment("CURSOR_PROOF")
	if not path.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join("cursor-native-session.png"))
	if not check(shell.set_display_mode("WINDOWED"),"windowed mode"):return
	await frames(6)
	# Exercise the exact existing clamp route with a real mouse motion.
	shell.world.window_limit=true
	mouse_at(Vector2(100,300))
	await frames(6)
	print("CLIP ",shell._cursor_clipped," visible ",c.art.visible," mode ",Input.mouse_mode," pos ",root.get_mouse_position()," rect ",shell.game_rect()," ownshide ",c._owns_hide)
	if not check(shell._cursor_clipped and c.art.visible,"clipped HD cursor not visible"):return
	if not check(c.art.position.distance_to(shell._clipped_pointer-Vector2(4,4))<1,"clipped cursor hotspot"):return
	if not path.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join("cursor-clipped.png"))
	c._left()
	if not check(not c.art.visible and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"cursor exit restore"):return
	shell.queue_free()
	await frames(4)
	print("HIRES CURSOR OK: native art at 32 logical px, correct hotspot, virtual edge and native fallback")
	quit(0)
