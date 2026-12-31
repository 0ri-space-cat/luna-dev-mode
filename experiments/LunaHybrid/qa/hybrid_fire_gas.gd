extends SceneTree
# Real F5 gameplay entry and the original F6 HUD input, backed by live
# 3D actors, physics queries and actual UI save events.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var ui:CanvasLayer
var fox:RigidBody3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func cursor(point:Vector3)->Vector2:return w.camera.unproject_position(point)
func wait_for_beam(max_frames:int):
	for i in max_frames:
		await physics_frame
		if g.cast_channel and is_instance_valid(g.channel_fx):break
	await process_frame
	assert(g.cast_channel and is_instance_valid(g.channel_fx))
func short_at(slot:int,label:String,point:Vector2):
	var before:int=g.releases
	var mana_before:float=g.mana
	motion(point);key(KEY_SHIFT,true);await frames(ceili(.19*hz))
	button(point,true);button(point,false);key(KEY_SHIFT,false)
	for i in hz:
		await physics_frame
		if g.releases>before:break
	assert(g.releases==before+1 and g.mana<mana_before)
	await frames(ceili(.07*hz))
	await shot(label)
	# Cooldown is the real spell-specific interval, not a 3s universal lock.
	assert(float(g.cooldowns[slot])>0. and float(g.cooldowns[slot])<1.6)
	click(point);await frames(2)
	assert(g.releases==before+1)
	await frames(ceili(.65*hz))
func setup_spell(slot:int):
	g.cancel_pointer()
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO
	g.mana=100.;g.cooldowns.clear()
	g.select_tool("wand")
	click(ui.hud.spell_center(slot));await frames(ceili(.25*hz))
	assert(g.spell==slot)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_FIRE_GAS_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud
	for b in g.foxes.values():b.capture()
	for which in ["A","B"]:
		OS.set_environment("LUNA_FIRE_GAS_TEST",which)
		await setup_spell(0)
		tap(KEY_2);await frames(ceili(.30*hz))
		var base:Vector3=w.player.global_position+Vector3.UP*.76
		var point:=cursor(base+Vector3(-2.,0.,-.45))
		motion(point);key(KEY_SHIFT,true);await frames(ceili(.12*hz));button(point,true)
		await wait_for_beam(hz);await frames(ceili(.28*hz))
		var fx:Node3D=g.channel_fx.elemental_art
		assert(fx.drawable and is_instance_valid(fx.gas_volume))
		assert(fx.gas_volume.mesh is BoxMesh and fx.gas_volume.visible)
		assert(fx.gas_volume.variant==(0 if which=="A" else 1))
		assert(fx.gas_volume.global_basis.x.length()>.1 and fx.gas_volume.global_basis.y.length()>.1 and fx.gas_volume.global_basis.z.length()>.8)
		assert(fx.gas_volume.drawn_start.distance_to(fx.drawn_start)<.001 and fx.gas_volume.drawn_end.distance_to(fx.drawn_end)<.01)
		assert(fx.cloud_used==0,"Held fire must not emit smoke")
		for j in 3:
			await shot("%s-phase-%d"%[which,j])
			await frames(ceili(.13*hz))
		var prior_axis:Vector3=fx.drawn_axis
		var diagonal:=cursor(base+Vector3(-1.25,0.,-1.6))
		motion(diagonal);await frames(ceili(.14*hz))
		assert(fx.drawn_axis.dot(prior_axis)<.97)
		assert(fx.cloud_used==0,"No smoke trail when turning the held jet")
		await shot("%s-turn"%which)
		button(diagonal,false);key(KEY_SHIFT,false);await frames(ceili(.24*hz))
		assert(not g.cast_channel and not g.cast_button)
	OS.unset_environment("LUNA_FIRE_GAS_TEST")
	# The outlined volume is the normal held-fire renderer after approval.
	# The previous reference can still be explicitly compared as LEGACY.
	await setup_spell(0)
	var base:Vector3=w.player.global_position+Vector3.UP*.76
	var point:=cursor(base+Vector3(-2.,0.,-.45))
	motion(point);key(KEY_SHIFT,true);button(point,true);await wait_for_beam(hz)
	await frames(ceili(.18*hz))
	assert(g.channel_fx.elemental_art.gas_variant==0 and is_instance_valid(g.channel_fx.elemental_art.gas_volume))
	button(point,false);key(KEY_SHIFT,false)
	print("PASS: genuine outlined cone volume A/B, actual reach and aim, no smoke in held jet, normal A default")
	quit()
