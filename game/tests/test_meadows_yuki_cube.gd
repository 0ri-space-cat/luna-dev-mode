extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
var w:Node
var book:Node
var pointer:TextureRect
var proof:=OS.get_environment("YUKI_CUBE_PROOF")
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await process_frame
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.physical_keycode=k
		e.pressed=down
		root.push_input(e,true)
func button(id:String):
	assert(book._controls.has(id),id)
	var b:Button=book._controls[id]
	assert(b.is_visible_in_tree() and not b.disabled,id)
	b.pressed.emit()
	await frames(4)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	root.push_input(e,true)
	if is_instance_valid(pointer):pointer.position=p-Vector2(3,3)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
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
	w.actor.position=fox.position-Vector2(100,0)
	w.actor.motion.reset_on_surface(w.actor.position,0.0)
	w.cam.position_smoothing_enabled=false
	w.set_test_input(Vector2.ZERO)
	fox.set_parameter("behavior_mode","IDLE")
	await frames(5)
	book=w.notebook
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(ceili(hz*3.0))
	for i in range(hz*10):
		if book._opening_t < 0:break
		await process_frame
	assert(book._opening_t < 0)
	await frames(4)
	assert(book.mode=="home" and book._yuki_cursor_active)
	assert(book._desktop.get_index() > book._shade.get_index() and book._desktop.is_visible_in_tree())
	# System cursors are not included by Godot's frame recorder; only for
	# the native visual proof mirror the very same cursor asset at pointer.
	if not proof.is_empty():
		pointer=TextureRect.new()
		pointer.texture=book.YUKI_CURSOR
		pointer.size=Vector2(36,36)
		pointer.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pointer.z_index=80
		book.add_child(pointer)
		aim(book._controls["new"].get_global_rect().get_center())
		await snap("01-laptop-cursor")
	await button("new")
	await button("then")
	await button("sleep")
	await button("target")
	await button("species_fox")
	await button("scope_one")
	assert(book.mode=="fox_pick" and w.pause_world.mode=="editor")
	var art:Sprite2D=w._visual_for_target(fox.entity_id)
	var point:Vector2=art.get_global_transform_with_canvas()*art.get_rect().get_center()
	aim(point)
	assert(book._hover==fox.entity_id and book._selection_outline_id==fox.entity_id)
	for frame in range(hz*2):
		aim(point)
		await process_frame
		if book._selection_ink_time>=.35:break
	assert(book._selection_outline.visible and book._selection_outline.get_parent()==art)
	assert(art.is_visible_in_tree() and book._selection_outline.get_script().resource_path.ends_with("meadow_target_preview.gd"))
	assert(book._selection_outline._ink.shader.resource_path.ends_with("target_preview.gdshader"))
	assert(not book._selection_outline._ink.get_shader_parameter("spectral_mode"))
	var ink:Color=book._selection_outline._ink.get_shader_parameter("ink")
	await frames(ceili(hz*.45))
	assert(book._selection_outline._ink.get_shader_parameter("ink")!=ink)
	await snap("02-script-color-outline")
	click(point)
	assert(book.target_id==fox.entity_id and w.pause_world.mode.is_empty())
	assert(book._selection_outline_id.is_empty() and not book._selection_outline.visible and book._yuki_cursor_active)
	assert(art.is_visible_in_tree())
	await frames(4)
	key(KEY_ESCAPE)
	assert(not book.has_focus_mode() and not book._yuki_cursor_active)
	print("MEADOWS YUKI SCRIPT SELECTION OK: real laptop cursor scope, shared rainbow contour, actual binding and restoration ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
