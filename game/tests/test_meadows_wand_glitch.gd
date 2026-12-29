extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Rain=preload("res://scripts/meadows/pink_rain.gd")
var w:Node
var hz:int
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
func rmb(p:Vector2,down:bool)->void:
	var move:=InputEventMouseMotion.new()
	move.position=p
	w._input(move)
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.physical_keycode=KEY_E
	e.pressed=down
	w._input(e)
func snap(name:String):
	if proof.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func place(body:Node,p:Vector2)->void:
	body.position=p
	body.motion.reset_on_surface(p,0)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
func open_body(body:Node)->void:
	assert(w.hud.activate_tool("wand"))
	var ev:=InputEventMouseMotion.new()
	ev.position=w._hack_pick_rect(body).get_center()
	w._input(ev)
	var hack:=InputEventKey.new()
	hack.keycode=KEY_H
	hack.physical_keycode=KEY_H
	hack.pressed=true
	w._input(hack)
	assert(w.editor.visible and w._target==body.entity_id)
func verify_burst(art:Sprite2D,name:String,close_mid:=false)->void:
	var glitch=w._wand_glitch
	var original:Material=art.material
	var tint:=art.self_modulate
	await frames(2)
	assert(glitch.art==art and glitch.overlay==null and not glitch._source_hidden)
	assert(glitch.remaining_delay>1.8 and glitch.remaining_delay<=5.)
	var before:int=glitch.bursts
	var t:=0
	while glitch.bursts==before and t<hz*6:
		assert(art.material==original and art.self_modulate==tint)
		await process_frame
		t+=1
	assert(glitch.bursts==before+1 and glitch._source_hidden)
	assert(t>=hz*1.7)
	assert(glitch.duration>=.36 and glitch.duration<=.40)
	assert(glitch.strength>=.42 and glitch.strength<=.64)
	assert(glitch.capture.transparent_bg and glitch.capture.size.x<=2048 and glitch.capture.size.y<=2048)
	assert(glitch.painted.texture==art.texture and glitch.painted.material==original)
	assert(glitch.painted.hframes==art.hframes and glitch.painted.vframes==art.vframes and glitch.painted.frame==art.frame)
	assert(glitch.painted.region_enabled==art.region_enabled and glitch.painted.region_rect==art.region_rect)
	assert(glitch.painted.flip_h==art.flip_h and glitch.painted.flip_v==art.flip_v)
	assert(glitch.overlay.get_parent()==art and glitch.overlay.visible and is_zero_approx(art.self_modulate.a))
	assert(w._edit_size_outline.visible and w._edit_size_outline.get_parent()==art)
	assert(glitch.material.shader.resource_path.ends_with("silhouette_glitch.gdshader"))
	assert(is_equal_approx(float(glitch.material.get_shader_parameter("phase")),0.5/8.0))
	await snap(name+"-start")
	for i in hz:
		if not glitch._source_hidden or glitch.phase>=glitch.duration*.34:break
		await process_frame
	assert(glitch._source_hidden and glitch.phase>=glitch.duration*.34 and art.material==original)
	await snap(name+"-peak")
	if not proof.is_empty():
		var cel:Image=glitch.capture.get_texture().get_image()
		assert(cel!=null and not cel.is_empty() and cel.get_used_rect().has_area(),"source viewport must actually render")
		assert(cel.save_png(proof.path_join(name+"-cel.png"))==OK)
	if close_mid:
		w.close_target()
	else:
		for i in hz:
			if not glitch._source_hidden:break
			await process_frame
		assert(not glitch._source_hidden)
		assert(glitch.remaining_delay>=1.9 and glitch.remaining_delay<=5.)
		await snap(name+"-recovered")
		w.close_target()
	assert(glitch.art==null and glitch.overlay==null and glitch.capture==null and not glitch._source_hidden)
	assert(art.material==original and art.self_modulate==tint and art.is_visible_in_tree())
	await frames(2)
	assert(art.get_node_or_null("WandWave")==null and art.get_node_or_null("WandWaveSource")==null)
	print("WAND WAVE ",name," OK; elapsed ",float(t)/hz)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if not proof.is_empty():
		DisplayServer.window_move_to_foreground()
		root.grab_focus()
	w=Entry.instantiate()
	w.qa_turtle_enabled=true
	root.add_child(w)
	await physics_frame
	var fox=w._fox
	var turtle=w._turtle
	w.cam.position_smoothing_enabled=false
	w.set_test_input(Vector2.ZERO)
	w._wand_glitch.rng.seed=180927
	assert(w.WAND_GLITCH_ENABLED)
	place(w.actor,Vector2(560,440))
	place(fox,Vector2(661,440))
	place(turtle,Vector2(850,485))
	fox.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("behavior_mode","IDLE")
	assert(fox.set_parameter("size",1.65))
	await frames(8)
	open_body(fox)
	await snap("fox-rest")
	await verify_burst(w._fox_cel,"fox")
	# Remote editor/rain never starts a wand lease.
	assert(w.hud.activate_tool("remote"))
	await frames(12)
	assert(w._wand_glitch.art==null and w._wand_glitch.capture==null)
	# Real turtle's authored paint is captured unmodified; cancellation
	# while the wave is visible restores the original in that same frame.
	place(w.actor,Vector2(720,460))
	await frames(4)
	open_body(turtle)
	await verify_burst(w._turtle_cel,"turtle",true)
	# A physical consumable on the meadow floor uses the same path.
	place(w.actor,Vector2(560,440))
	var donut:Node=w.create_meadow_consumable("TEST_WAVE_DONUT","DONUT",Vector2(620,470),0)
	await frames(5)
	open_body(donut)
	await verify_burst(donut.get_meta(&"loose_art"),"donut")
	# Real self-hack entry (right-button hold in world, not a fake editor).
	assert(w.hud.activate_tool("wand"))
	var empty:=root.get_visible_rect().size*Vector2(.61,.72)
	assert(w._can_hold_self_hack(empty))
	rmb(empty,true)
	w._step_self_hack(w.SELF_HACK_HOLD+.02)
	rmb(empty,false)
	w._step_self_hack(w.SELF_HACK_WINDUP+.02)
	assert(w.editor.visible and w._target=="LUNA")
	await verify_burst(w.moon._sprite,"luna")
	# Discover and print a real catalog fox with the glacier palette.
	print("WAND WAVE catalog: opening catalog")
	assert(w.hud.activate_tool("catalog"))
	place(w.actor,Vector2(560,440))
	place(fox,Vector2(660,440))
	var tools=w.utility_artifacts
	await frames(20)
	var e:=InputEventKey.new()
	e.keycode=KEY_ENTER
	e.pressed=true
	w._input(e)
	assert(tools.catalog_panel.visible)
	var tokens:Array[String]=[]
	tools._summon_from_catalog("fox","glacier",tokens,{"size":1.0,"speed":.9})
	assert(is_instance_valid(tools.summons.pending))
	print("WAND WAVE catalog: printing")
	var printing:Sprite2D=tools.summons.pending
	var rain=printing.get_child(0)
	rain.set_process(false)
	rain.advance(Rain.LENGTH+.001)
	for i in 3:await physics_frame
	var born=w.entities.get_entity(tools.summons.live_id)
	assert(is_instance_valid(born) and born!=fox)
	print("WAND WAVE catalog: creature spawned")
	var born_art:Sprite2D=w._visual_for_target(born.entity_id)
	assert(born_art.coat_palette==&"glacier")
	place(born,Vector2(650,425))
	place(fox,Vector2(850,460))
	place(w.actor,Vector2(550,425))
	born.set_parameter("behavior_mode","IDLE")
	await frames(6)
	open_body(born)
	await verify_burst(born_art,"catalog-glacier")
	print("MEADOWS WAND WAVE OK: five real targets, random intervals, eight discrete cels, intact source material, clean close and no Remote ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
