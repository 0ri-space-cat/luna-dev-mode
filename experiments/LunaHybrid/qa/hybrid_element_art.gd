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
	proof=OS.get_environment("LUNA_ELEMENT_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud
	for b in g.foxes.values():b.capture()
	for slot in 4:
		await setup_spell(slot)
		var base:Vector3=w.player.global_position+Vector3.UP*.76
		var point:=cursor(base+Vector3(-2.,0.,-.45))
		assert(not ui.is_pointer_over_ui(point))
		await short_at(slot,"%d-short"%slot,point)
		await setup_spell(slot)
		motion(point);key(KEY_SHIFT,true);await frames(ceili(.27*hz))
		assert(g.magic_stance.visible and g.magic_stance.strength>.9)
		assert(g.magic_stance.global_position.dot(w.camera.global_basis.z)<(w.player.global_position+w.camera.global_basis.y*.8).dot(w.camera.global_basis.z))
		await shot("%d-haze"%slot)
		button(point,true);await wait_for_beam(hz)
		await frames(ceili(.20*hz))
		var fx:Node3D=g.channel_fx.elemental_art
		assert(fx.drawable and fx.pool.size()>0)
		if slot==0:
			assert(is_instance_valid(fx.gas_volume) and fx.gas_volume.mesh is BoxMesh and fx.gas_volume.drawable)
			assert(fx.gas_volume.global_basis.x.length()>.01 and fx.gas_volume.global_basis.y.length()>.01 and fx.gas_volume.global_basis.z.length()>.01)
			assert(fx.cloud_used==0,"Held fire has no smoke trail")
		else:
			var rendered:=0
			for model:MeshInstance3D in fx.pool:
				if not model.visible:continue
				assert(model.mesh is ImmediateMesh,"Spell bodies must be actual solid geometry, not painted quads")
				var bounds:Vector3=model.mesh.get_aabb().size
				assert(bounds.x>.01 and bounds.y>.01 and bounds.z>.01,"Nonzero depth on actual native mesh")
				rendered+=1
			assert(rendered>0)
		var start:Vector3=fx.drawn_start
		var end:Vector3=fx.drawn_end
		var axis:Vector3=fx.drawn_axis
		assert(start.distance_to(g._muzzle(g.tool_aim))<.035)
		var wand_axis:Vector3=(g.held_mesh.global_basis*g.Grip.WAND_EMITTER).normalized()
		assert(wand_axis.dot(axis)>.98, "Actual wand emission must align")
		var span:=start.distance_to(end)
		assert(span>.8)
		await shot("%d-held"%slot)
		var near:=cursor(base+Vector3(-1.,0.,-.225))
		motion(near);await frames(ceili(.18*hz))
		assert(g.cast_channel)
		assert(absf(fx.drawn_start.distance_to(fx.drawn_end)-span)<.45,"Cursor distance must not change reach unless physically blocked.")
		var very_near:=cursor(base+Vector3(-.16,0.,-.036))
		motion(very_near);await frames(2)
		assert(g.channel_fx.elemental_art.drawn_axis.dot((g.held_mesh.global_basis*g.Grip.WAND_EMITTER).normalized())>.98)
		button(very_near,false);key(KEY_SHIFT,false);await frames(2)
		assert(not g.cast_channel and not g.cast_button)
		# Airborne short and continuous casting use actual falling/jumping pose.
		await setup_spell(slot)
		tap(KEY_SPACE);await frames(ceili(.14*hz))
		assert(not w.player.is_on_floor())
		var down:=cursor(w.player.global_position+Vector3(-1.6,-.62,-.3))
		motion(down);key(KEY_SHIFT,true);button(down,true);button(down,false);key(KEY_SHIFT,false)
		var releases:int=g.releases
		await frames(ceili(.11*hz));assert(g.releases==releases+1)
		await shot("%d-air-short"%slot)
		await frames(ceili(.65*hz))
		await setup_spell(slot)
		tap(KEY_SPACE);await frames(ceili(.08*hz))
		down=cursor(w.player.global_position+Vector3(-1.6,-.62,-.3))
		motion(down);key(KEY_SHIFT,true);button(down,true)
		await wait_for_beam(hz)
		assert(g.channel_fx.elemental_art.drawn_axis.y<-.01)
		await shot("%d-air-held"%slot)
		button(down,false);key(KEY_SHIFT,false);await frames(ceili(.35*hz))
	print("PASS: four volumetric spatial meshes, live wand alignment, rising haze, short and held ground & air casts, finite reach, mana and real cooldown")
	quit()
