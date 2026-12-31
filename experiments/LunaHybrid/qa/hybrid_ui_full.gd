extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var ui:CanvasLayer
var dest:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await process_frame
func key(k:Key):
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=pressed
		root.push_input(e,true)
func click(p:Vector2):
	var move:=InputEventMouseMotion.new();move.position=p;root.push_input(move,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true)
func capture(label:String):
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dest)
	assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
func _test():
	root.size=Vector2i(1280,720)
	dest=OS.get_environment("LUNA_FULL_UI_QA")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(24);ui=w.gameplay.hud
	assert(ui.hud.catalog_tools().size()==19)
	assert(ui.hud.active_tool()=="wand")
	await capture("01-hud")
	var real_body:RigidBody3D=w.gameplay.foxes.values()[0]
	real_body.damage(8);await frames(2)
	assert(ui.creature_health_marks().size()==1)
	assert(ui.creature_health_marks()[0].hp==92)
	await capture("01b-health")
	ui.set_ball_occupied(true);ui.select_tool("tamagotchi");await frames(8)
	assert(ui.utility_artifacts.capsule.occupied())
	await capture("01c-ball-occupied")
	ui.set_ball_occupied(false);ui.select_tool("wand");await frames(2)
	click(ui.hud.tool_center());await frames(3);assert(ui.hud.wheel_open)
	click(ui.hud.screen(ui.hud.wheel_center()));await frames(20)
	assert(ui.hud.catalog_open)
	await capture("02-catalog")
	for id in ui.TOOLS:
		var texture:Texture2D=ui.tool_preview_texture(id)
		assert(texture!=null,id)
		if DisplayServer.get_name()!="headless":
			var image:=texture.get_image()
			assert(not image.is_empty() and image.get_used_rect().has_area(),id)
			var occupied:=image.get_used_rect()
			var center:=Vector2(occupied.get_center())
			var error:=center.distance_to(Vector2(image.get_size())*.5)
			print(id," thumbnail center error ",error)
			assert(error<=4.,id+" preview off-center")
			assert(Rect2i(Vector2i.ZERO,image.get_size()).encloses(occupied.grow(5)),id+" clipped preview")
	key(KEY_ESCAPE);await frames(3)
	assert(not ui.hud.catalog_open)
	w.gameplay.select_tool("hourglass");await frames(2)
	assert(ui.hud.hourglass_arc_visible()) # Actual Hourglass now implemented.
	w.gameplay.select_tool("portal-gun");await frames(2);assert(ui.hud.portal_size_visible())
	w.gameplay.select_tool("bestiary");key(KEY_E);await frames(3);assert(ui.bestiary.visible)
	assert(ui.bestiary._records.size()>=1)
	await capture("03-bestiary")
	key(KEY_ESCAPE);await frames(2);assert(not ui.bestiary.visible)
	for species in ["fox","turtle","axolotl"]:
		if not ResourceLoader.exists("res://fauna/"+species+"-portrait.png"):continue
		ui.show_remote("QA_"+species,species,null,null,-1.,species)
		ui.remote._change_hue(.66)
		await frames(2)
		assert(ui.remote._paint_kind=="hybrid_"+species and ui.remote._sample.get_shader_parameter("enabled"))
		assert(ui.remote._sample.get_shader_parameter("pigment_mask")!=null)
		await capture("remote-"+species)
		key(KEY_ESCAPE);await frames(2);assert(not ui.remote.visible)
	key(KEY_ESCAPE);await frames(2);assert(paused and ui.pause_menu.visible)
	await capture("04-pause")
	key(KEY_ESCAPE);await frames(2);assert(not paused and not ui.pause_menu.visible)
	ui.set_location("DUPLICATION_LAKE")
	ui.set_position_marker(Vector2(640,360),Vector2(.5,.5))
	assert(ui.hud.map_is_lake())
	await capture("05-lake-map")
	ui.set_location("MEADOWS")
	ui.set_position_marker(Vector2(640,360),Vector2(.5,.5))
	assert(not ui.hud.map_is_lake())
	print("PASS original HUD/catalog, 19 rendered tool previews, bestiary, real pause/escape and lake minimap")
	quit()
