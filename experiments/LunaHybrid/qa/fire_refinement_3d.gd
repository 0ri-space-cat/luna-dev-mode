extends SceneTree
# Real F5 gameplay entry and the original F6 HUD input, backed by live
# 3D actors, physics queries and actual UI save events.
const SpatialEffect=preload("res://mechanics/spatial_fx.gd")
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
func impact_node()->Node3D:
	for n:Node in g.get_children():
		if n is SpatialEffect and n.mode=="fire_impact":return n as Node3D
	return null
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_FIRE_REFINE_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud
	var body:RigidBody3D
	for b in g.foxes.values():
		if b.species=="fox":body=b
		b.capture()
	await setup_spell(0)
	var base:Vector3=w.player.global_position+Vector3.UP*.76
	var point:=cursor(base+Vector3(-2.,0.,-.45))
	motion(point);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(point,true);button(point,false);key(KEY_SHIFT,false)
	await frames(ceili(.16*hz));assert(g.projectiles.size()==1)
	var fx:Node3D=g.projectiles[0].node.elemental_art
	assert(fx.gas_volume.drawable and fx.gas_volume.material.get_shader_parameter("volume_kind")==1)
	var dimensions:Vector3=fx.gas_volume.global_basis.get_scale();assert(dimensions.x/dimensions.z>.93 and dimensions.x/dimensions.z<1.10)
	await shot("01-round-fireball");await frames(ceili(.7*hz))
	await setup_spell(0)
	var center:Vector2=cursor(w.player.global_position+Vector3.UP*.76)
	point=center+Vector2(-150.,0.)
	motion(point);key(KEY_SHIFT,true);await frames(ceili(.20*hz));button(point,true);await frames(ceili(.48*hz))
	assert(g.cast_channel)
	fx=g.channel_fx.elemental_art
	var old:=Vector3.ZERO;var worst:=0.;var min_projected:=1.;var min_frame_dot:=1.;var last_x:=Vector3.ZERO;var clipped_headings:=0;var open_headings:=0
	for i in range(65):
		var angle:=PI+TAU*float(i)/64.
		point=center+Vector2.from_angle(angle)*150.
		motion(point);await frames(1)
		assert(fx.drawable and fx.gas_volume.drawable)
		var axis:Vector3=fx.gas_volume.drawn_axis;var start:Vector3=fx.gas_volume.drawn_start
		var projected:Vector2=cursor(start+axis)-cursor(start);var target:Vector2=point-cursor(start)
		if projected.length()>1. and target.length()>20.:min_projected=minf(min_projected,projected.normalized().dot(target.normalized()))
		if not old.is_zero_approx():worst=maxf(worst,old.angle_to(axis))
		var x:Vector3=fx.gas_volume.global_basis.x.normalized()
		if not last_x.is_zero_approx():min_frame_dot=minf(min_frame_dot,last_x.dot(x))
		old=axis;last_x=x
		if i%8==0:
			var q:=PhysicsRayQueryParameters3D.create(start,start+axis*g.SPELL_REACH,g.BODY_MASK);q.exclude=[w.player.get_rid()]
			var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
			if start.distance_to(fx.drawn_end)<g.SPELL_REACH-.035:
				assert(not hit.is_empty() and fx.drawn_end.distance_to(hit.position)<.035,"Short direction must be a physical collision, never cursor distance")
				clipped_headings+=1
			else:open_headings+=1
			await shot("02-direction-%02d"%(i/8))
	print("FIRE CIRCLE worst rad=",worst," projected alignment=",min_projected," frame continuity=",min_frame_dot)
	assert(min_projected>.89 and worst<.48 and min_frame_dot>.82 and clipped_headings>0 and open_headings>0)
	button(point,false);key(KEY_SHIFT,false);await frames(5)
	# Actual creature contact drives the existing burn timer, smoke, fire and
	# isolated tint uniform. No writes to the remote base pigment.
	await setup_spell(0);assert(body.release_at(w.player.global_position+Vector3(-1.72,0.,-.20)))
	body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false)
	await frames(ceili(.26*hz));point=cursor(body.global_position+Vector3.UP*.38)
	var original:Color=body.paint_color;var hp:int=body.hp
	motion(point);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(point,true);button(point,false);key(KEY_SHIFT,false)
	for i in hz:
		await physics_frame
		if g.last_spell_contact==body.entity_id:break
	assert(g.last_spell_contact==body.entity_id and body.burned>0. and body.hp<hp)
	await frames(ceili(.32*hz))
	assert(body.burn_smoke.flame.visible and body.burn_smoke.puffs.size()>0 and body.burn_smoke.burn_glow>.8 and body.paint_color==original)
	assert(body.model.sculpt.paint.get_shader_parameter("burn_tint")>.8)
	await shot("03-burning-fox")
	await frames(ceili(.36*hz));await shot("04-burning-fox-next")
	await frames(ceili(2.4*hz));assert(body.burned<=0. and not body.burn_smoke.flame.visible and body.model.sculpt.paint.get_shader_parameter("burn_tint")<.001 and body.paint_color==original)
	await shot("05-restored-fox")
	print("PASS round gas fireball, real cursor circle/8 directions, burn flame+smoke+tint and original pigment restoration ",hz);quit()
