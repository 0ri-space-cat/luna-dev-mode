extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Showcase=preload("res://scripts/meadows/meadow_tool_showcase.gd")
var w:Node
var proof:=OS.get_environment("TOOL_GLASS_PROOF")
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await process_frame
func snap(name:String):
	if proof.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	root.add_child(w)
	await physics_frame
	var hud=w.hud
	var colors:Dictionary={}
	assert(hud._native_icon_layer.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
	assert(hud._native_icon_layer.material.shader.resource_path.ends_with("native_icon_sampling.gdshader"))
	assert(hud._vital_shadow.resource_path.ends_with("/vitals/light/backing.png"))
	var matte:Image=hud._vital_shadow.get_image()
	assert(matte.get_width()==800 and matte.get_height()==284)
	assert(matte.get_pixel(0,140).a<.01 and matte.get_pixel(400,140).a>.5 and matte.get_pixel(799,140).a<.01)
	for id in hud.available_tools:
		assert(hud.TOOL_GLASS_BY_ID.has(id),id)
		var tint:Color=hud.tool_glass(id)
		assert(not colors.has(tint),id)
		colors[tint]=id
		assert(hud.activate_tool(id))
		assert(hud.active_tool()==id)
		if id not in ["wand","tamagotchi","tamagotchi-care"]:
			var source:Texture2D=Showcase.PRISM if id=="prism" else load(Showcase.ROOT+("luna-door-compact" if id=="luna-door" else id)+".webp")
			assert(hud.showcase_tool_art(id)==source and source.get_size()==hud.showcase_tool_art(id).get_size(),id)
		await frames(2)
		if id in ["wand","hourglass","laptop","catalog","time-button","stamp","tamagotchi","bestiary"]:
			await snap("slot-"+id)
	assert(hud.tool_glass("")==hud.TOOL_HALO_GLASS)
	var groups:Array=[
		["wand","prism","gravity-gun","portal-gun","compass","camera","laptop","hourglass"],
		["time-button","mia-lab","catalog","luna-door","tamagotchi","tamagotchi-care","bestiary","stamp"],
		["flute","scanner","remote","","","","",""],
	]
	for n in groups.size():
		var favs:Array[String]=[]
		for id in groups[n]:
			favs.append(id if id in hud.available_tools else "")
		hud.favorites=favs
		assert(hud.activate_tool(favs[0]))
		hud.mouse_down(hud.tool_center())
		hud.mouse_up(hud.tool_center())
		await frames(4)
		assert(hud.wheel_open)
		await snap("wheel-"+str(n+1))
		for i in range(favs.size()):
			if favs[i].is_empty():continue
			click(hud.screen(hud.wheel_slot(hud.wheel_center(),i)))
			assert(hud.active_tool()==favs[i] and not hud.wheel_open)
			hud.mouse_down(hud.tool_center())
			hud.mouse_up(hud.tool_center())
			await frames(3)
			assert(hud.wheel_open)
		hud.wheel_open=false
		hud.queue_redraw()
		await frames(2)
	hud.catalog_open=true
	hud.queue_redraw()
	await frames(5)
	await snap("catalog")
	hud.catalog_open=false
	hud.bag_open=true
	hud.queue_redraw()
	await frames(5)
	await snap("inventory")
	print("MEADOWS TOOL GLASS OK: distinct shared palette, actual equipment and wheel selection at ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
