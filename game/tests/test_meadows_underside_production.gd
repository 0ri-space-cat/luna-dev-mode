extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
var scene
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	var directory:=OS.get_environment("MEADOWS_UNDERSIDE_PROOF")
	if directory.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png"))==OK)
func key(k:Key):
	var e=InputEventKey.new()
	e.physical_keycode=k;e.keycode=k;e.pressed=true
	root.push_input(e,true)
	e.pressed=false;root.push_input(e,true)
func mouse(p:Vector2,down:bool):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.pressed=down
	root.push_input(e,true)
func drag(a:Vector2,b:Vector2):
	mouse(a,true)
	if scene._tool_press_age>=0.:await frames(34)
	var e=InputEventMouseMotion.new()
	e.position=b;e.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(e,true)
	mouse(b,false)
func move_to(p:Vector2):
	for i in 550:
		var delta:Vector2=p-scene.actor.position
		if delta.length()<3.:break
		scene.set_test_input(delta.limit_length())
		await physics_frame
	scene.set_test_input(Vector2.ZERO)
	await frames(24)
func _test():
	root.size=Vector2i(1280,800)
	scene=Entry.instantiate()
	root.add_child(scene)
	await frames(10)
	assert(scene._underside_probe==null and is_instance_valid(scene._underside_view))
	var actors=scene.entities.list_ids()
	await snap("01 Обычные луга")
	await move_to(Vector2(350,440))
	key(KEY_I)
	var drop_world:=Vector2(400,426)
	await drag(scene.hud.tool_center(),root.get_canvas_transform()*drop_world)
	assert(not scene.projection.carried)
	key(KEY_I)
	await move_to(Vector2(650,466))
	assert(scene._underside_view.phase>0 and scene._underside_view.phase<1)
	var smooth_radius:float=scene._underside_view.island_radius
	await snap("02 Граница поля")
	await move_to(Vector2(790,475))
	assert(scene._underside_view.phase>.99)
	assert(scene._underside_view.island_radius<smooth_radius and scene._underside_view.island_radius>0.)
	assert(not scene._underside_view.contains_screen(Vector2(30,30)))
	assert(scene._underside_view._figures["luna"].visible and scene._underside_view._figures["fox"].visible)
	await snap("03 Изнанка")
	await move_to(Vector2(625,466))
	await snap("04 Возвращение")
	await move_to(drop_world+Vector2(-32,0))
	key(KEY_I)
	var wand:Sprite2D=scene._ground_wand
	await drag(wand.get_global_transform_with_canvas().origin,scene.hud.tool_center())
	await frames(25)
	assert(scene.projection.carried and scene._underside_view.phase==0.)
	assert(scene.entities.list_ids()==actors)
	await snap("05 Обратно")
	print("PASS PRODUCTION UNDERSIDE")
	quit()
