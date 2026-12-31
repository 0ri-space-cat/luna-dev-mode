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
	# Sample the actual render as soon as the charged sphere has grown, rather
	# than assuming a heavily loaded host cannot advance extra ticks
	# during a process-frame wait.
	var art:Node3D
	for j in 12:
		await process_frame
		if g.projectiles.is_empty():continue
		var candidate:Node3D=g.projectiles[0].node.elemental_art
		if candidate.drawable and candidate.lightning.core_radius>.19 and candidate.solid_vertices>0 and candidate.lightning.branch_count>=5 and candidate.lightning.spark_count>=7 and candidate.vapor_vertices>0:
			art=candidate;break
	assert(is_instance_valid(art),"real released projectile has a solid core, halo and surface discharges")
	assert(art.pool[0].material_override.get_shader_parameter("style")==7)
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
	for slot in [2]:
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
		assert(fx.lightning.branch_count>=15 and fx.lightning.core_radius==0.)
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
	# Impact on a real creature, not a free-space marker. Hold the
	# lightning only long enough to make contact, then let it dissipate.
	await setup_spell(2)
	fox=null
	for creature in g.foxes.values():
		if creature.species=="fox":fox=creature
	assert(is_instance_valid(fox))
	fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	var target_position:Vector3=w.player.global_position+Vector3(-1.6,.04,-.30)
	assert(fox.release_at(target_position))
	await frames(ceili(.17*hz))
	var point:=cursor(fox.global_position+Vector3.UP*.50)
	motion(point);key(KEY_SHIFT,true);await frames(ceili(.22*hz))
	button(point,true);button(point,false);key(KEY_SHIFT,false)
	for i in ceili(.6*hz):
		await physics_frame
		if is_instance_valid(g.lightning_contact_fx):break
	assert(is_instance_valid(g.lightning_contact_fx),"short real hit creates temporary surface electricity")
	var electric:Node3D=g.lightning_contact_fx
	await frames(3)
	assert(electric.mode=="lightning_contact" and electric.contact_target==fox and electric.elemental_art.drawable)
	assert(electric.elemental_art.lightning.branch_count>=5)
	assert(g.last_spell_contact==fox.entity_id)
	await shot("2-impact")
	var previous:Vector3=electric.contact_world
	fox.apply_central_impulse(Vector3.UP*fox.mass*3.0)
	await frames(ceili(.15*hz))
	assert(electric.contact_world.distance_to(previous)>.025,"electric arcs stay on actual moving target")
	await frames(hz)
	assert(not is_instance_valid(electric),"temporary electricity fully expires")
	# Real airborne, downward short cast into the actual ground. The
	# resulting crackles are distributed and stay in the surface plane.
	fox.capture();await setup_spell(2)
	tap(KEY_SPACE);await frames(ceili(.12*hz));assert(not w.player.is_on_floor())
	var down:=cursor(w.player.global_position+Vector3(-1.6,-.62,-.3))
	motion(down);key(KEY_SHIFT,true);button(down,true);button(down,false);key(KEY_SHIFT,false)
	var ground_fx:Node3D
	for i in ceili(.65*hz):
		await physics_frame
		if is_instance_valid(g.lightning_contact_fx) and g.lightning_contact_fx.contact_world_normal.y>.65:
			ground_fx=g.lightning_contact_fx;break
	assert(is_instance_valid(ground_fx),"ground strike creates electric micro-cracks")
	await frames(3)
	var bounds:Vector3=ground_fx.elemental_art.solid.get_aabb().size
	assert(ground_fx.elemental_art.drawable and bounds.y<.10 and bounds.x<.65 and bounds.z<.65 and bounds.x>.10)
	await shot("2-ground-impact")
	await frames(ceili(.22*hz));await shot("2-ground-impact-late")
	await frames(hz);assert(not is_instance_valid(ground_fx))
	print("PASS: white core and surface lightning, unchanged branched stream, real ground/creature contact hugs surface and dissipates, mana and cooldown")
	quit()
