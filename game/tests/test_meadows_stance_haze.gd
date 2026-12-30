extends SceneTree
# Real prepared wand state, art resources and relative render transforms;
# no unrelated colored silhouette, no dependence on current cast cel.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func capture(name:String):
	var dir:=OS.get_environment("LUNA_HAZE_PROOF")
	if dir.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir.path_join(name+".png"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var h=Session.instantiate()
	h.profile_path="user://stance_haze_%d.json"%OS.get_process_id()
	h.display_path=h.profile_path+".cfg"
	root.add_child(h)
	current_scene=h
	await frames(9)
	w=h.world
	assert(w.hud.activate_tool("wand"))
	var haze:Node=w.moon._magic_haze
	var hero:Sprite2D=w.moon._sprite
	assert(not haze.visible)
	assert(haze.get_child_count()==1 and haze.field.material.shader==haze.AURA)
	var main_modulate:Color=hero.modulate
	var main_z:int=hero.z_index
	key(KEY_SHIFT,true)
	await frames(ceili(.30*hz))
	assert(haze.visible and haze.strength>.9 and haze.z_index==hero.z_index-1)
	assert(hero.modulate==main_modulate and hero.z_index==main_z)
	var distinct:Dictionary={}
	for i in 4:
		assert(w.magic.select(i))
		await frames(2)
		assert(haze.current_tint==Magic.SPELLS[i].color)
		assert(haze.aura_material.get_shader_parameter(&"element_color")==haze.current_tint)
		distinct[haze.current_tint]=true
		await capture(str(i)+"-ground")
		if OS.get_environment("LUNA_HAZE_MOVIE")=="1":await frames(roundi(1.4*hz))
	assert(distinct.size()==4)
	# Upward optical motion changes phase but never extends/tints the real sprite.
	var phase:float=haze.phase
	var previous:Vector2=haze.field.position
	await frames(6)
	assert(haze.phase>phase and absf(haze.aura_material.get_shader_parameter(&"flow_phase")-haze.phase)<.001)
	assert(haze.field.position.distance_to(previous)<3.)
	var rect:=hero.transform*hero.get_rect()
	assert(haze.field.position.y<rect.position.y,"light dissolves above head")
	await capture("4-flow")
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(ceili(.20*hz))
	assert(not w.actor.motion.grounded and haze.visible and haze.z_index==hero.z_index-1)
	await capture("5-air")
	key(KEY_SHIFT,false)
	await frames(ceili(.30*hz))
	assert(not haze.visible and hero.modulate==main_modulate)
	print("PASS continuous upward aura behind actual pose, 4 colors, fade, air and no tint ",hz," ",root.size)
	quit()
