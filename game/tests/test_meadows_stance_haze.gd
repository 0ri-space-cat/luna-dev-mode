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
	assert(haze.particles.size()==14)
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
		assert(haze.particles[0].texture!=hero.texture)
		for p:Sprite2D in haze.particles:
			assert(p.texture.resource_path.contains("wand_stance_mist/"))
			assert(p.z_index==0)
			assert(p.modulate.a<=.40)
		distinct[haze.current_tint]=true
	assert(distinct.size()==4)
	# At least one fully visible particle rises between these two frames
	# while the heroine remains at the same actual pose.
	var candidates:Array=[]
	for p:Sprite2D in haze.particles:
		if p.visible and p.modulate.a>.20:
			candidates.append([p,p.position.y])
	await frames(2)
	var rose:=false
	for row in candidates:
		if row[0].visible and row[0].position.y<row[1]-.5:rose=true
	assert(rose)
	var rect:=hero.transform*hero.get_rect()
	var beyond_hat:=false
	for p:Sprite2D in haze.particles:
		if p.visible and p.position.y-p.texture.get_height()*p.scale.y*.5<rect.position.y:
			beyond_hat=true
	assert(beyond_hat,"mist dissolves above head")
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(ceili(.20*hz))
	assert(not w.actor.motion.grounded and haze.visible and haze.z_index==hero.z_index-1)
	key(KEY_SHIFT,false)
	await frames(ceili(.30*hz))
	assert(not haze.visible and hero.modulate==main_modulate)
	print("PASS painted upward mist behind actual pose, 4 colors, fade, air and no tint ",hz," ",root.size)
	quit()
