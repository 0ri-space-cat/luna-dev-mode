extends SceneTree
# Same scene and real lake geometry for the active hero and independent
# named bodies. Visual adapter injection never alters playable availability.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_player_profile.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(b:Node,p:Vector2)->bool:
	return Travel._place(w,b,p,0.,w._entity_location(p))
func position_for(x:float,depth:float)->Vector2:
	return Vector2(x,Geometry.sampled_shore_y(x)-depth)
func expect_water(b:Node,art:Sprite2D,depth:float):
	var shown:float=w.duplication_lake.wading.depths.get(b.entity_id,0.)
	assert(absf(shown-depth)<3.,str([b.entity_id,shown,depth,b.position]))
	var mat:=art.material as ShaderMaterial
	assert(mat!=null and bool(mat.get_shader_parameter("lake_wading"))==(depth>.2))
	assert(absf(float(mat.get_shader_parameter("lake_waterline_y"))-(b.global_position.y-b.motion.elevation-shown))<.04)
	assert(float(mat.get_shader_parameter("lake_rise_offset"))==0.)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://named_wading_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var actor:Node=w.actor
	assert(place(actor,Geometry.MEADOW_GATE-Vector2(45,0)))
	var e:=InputEventKey.new()
	e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	w._input(e);e.pressed=false;w._input(e)
	await frames(.6)
	assert(w.duplication_lake.inside())
	assert(place(actor,position_for(2700,-30)))
	assert(w.moon.configure_profile("LUNA_CHIBI"))
	var v:Node=w.moon._profile_visual
	assert(v.configure("ori"))
	assert(w.active_character_key()=="LUNA" and not Profile.available(true).has("LUNA_CHIBI"))
	var ori:Node=w.spawn_named_hero("ori",position_for(2470,-45),0.)
	var yuki:Node=w.spawn_named_hero("yuki",position_for(2920,-45),0.)
	assert(is_instance_valid(ori) and is_instance_valid(yuki))
	for b:Node in [ori,yuki]:
		b.walk_remaining=20.
		b.walk_heading=Vector2.ZERO
		assert(place(b,b.position))
	await frames(.1)
	# Real physical walking into the shallow band, where no player copy
	# should be born; the other two actual bodies sample their own depths.
	w.set_test_input(Vector2.UP)
	for i in hz*5:
		if Geometry.depth_at(actor.position)>=9.:break
		await physics_frame
	w.set_test_input(Vector2.ZERO)
	await frames(.2)
	assert(Geometry.depth_at(actor.position)>=6. and Geometry.depth_at(actor.position)<Geometry.COPY_DEPTH)
	expect_water(actor,v._sprite,minf(Geometry.depth_at(actor.position)*.92,64.*actor.body_size))
	assert(place(ori,position_for(2470,12.)))
	assert(place(yuki,position_for(2920,33.)))
	await frames(.6)
	expect_water(ori,w._visual_for_target(ori.entity_id),12.*.92)
	expect_water(yuki,w._visual_for_target(yuki.entity_id),33.*.92)
	assert(w.duplication_lake.clone_serial==0)
	assert(ori.get_meta(&"named_hero_visual")._shadow.self_modulate.a<.15)
	assert(yuki.get_meta(&"named_hero_visual")._shadow.self_modulate.a<.15)
	# Return each one independently; the other still has its own waterline
	# and the actor's original shader is restored on profile exit.
	assert(place(ori,position_for(2470,-25.)))
	await frames(.3)
	expect_water(ori,w._visual_for_target(ori.entity_id),0.)
	expect_water(yuki,w._visual_for_target(yuki.entity_id),33.*.92)
	assert(ori.get_meta(&"named_hero_visual")._shadow.self_modulate.a>.95)
	assert(place(yuki,position_for(2920,-25.)))
	assert(place(actor,position_for(2700,-30.)))
	await frames(.4)
	expect_water(yuki,w._visual_for_target(yuki.entity_id),0.)
	expect_water(actor,v._sprite,0.)
	assert(w.moon.configure_profile("LUNA"))
	await frames(.05)
	expect_water(actor,w.moon._sprite,0.)
	assert(w.duplication_lake.clone_serial==0)
	print("PASS named/profiles lake occlusion: genuine entry, actual independent depths, dry exit and clean profile; ",hz," ",root.size)
	quit()
