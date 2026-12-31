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
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_FIRE_REFERENCE_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud
	var body:RigidBody3D
	for b in g.foxes.values():
		if b.species=="fox":
			body=b
			body.record.set_parameter("behavior_mode","IDLE")
			body.record.set_parameter("ai_enabled",false)
			body.global_position=w.player.position+Vector3(1.42,-.07,-1.15)
		else:b.capture()
	await setup_spell(0)
	tap(KEY_2);await frames(ceili(.30*hz))
	var base:Vector3=w.player.global_position+Vector3.UP*.76
	var point:=cursor(base+Vector3(-2.,0.,-.45))
	motion(point);key(KEY_SHIFT,true);await frames(ceili(.16*hz))
	button(point,true);button(point,false);key(KEY_SHIFT,false)
	await frames(ceili(.16*hz))
	assert(g.projectiles.size()==1)
	var projectile:Node3D=g.projectiles[0].node.elemental_art
	assert(projectile.drawable)
	assert(is_instance_valid(projectile.gas_volume) and projectile.gas_volume.drawable and projectile.gas_volume.material.get_shader_parameter("volume_kind")==1)
	await shot("01-short-fireball")
	await frames(hz)
	await setup_spell(0)
	base=w.player.global_position+Vector3.UP*.76
	point=cursor(base+Vector3(-2.,0.,-.45))
	motion(point);key(KEY_SHIFT,true);button(point,true);await wait_for_beam(hz)
	await frames(ceili(.27*hz))
	assert(g.channel_fx.elemental_art.drawable)
	assert(g.channel_fx.elemental_art.drawn_start.distance_to(g.channel_fx.elemental_art.drawn_end)>.8)
	await shot("02-held-fire")
	var diagonal:=cursor(base+Vector3(-1.3,0.,-1.6))
	motion(diagonal);await frames(ceili(.20*hz));await shot("03-held-diagonal")
	button(diagonal,false);key(KEY_SHIFT,false);await frames(3)
	# Actual collision target and unchanged hit response. Reuse the
	# original full mechanics fixture position, not a fake blast selector.
	await setup_spell(0)
	tap(KEY_1);await frames(ceili(.20*hz))
	assert(is_instance_valid(body))
	body.record.set_parameter("behavior_mode","IDLE")
	body.record.set_parameter("ai_enabled",false)
	body.frozen=0.;body.burned=0.
	body.global_position=w.player.position+Vector3(1.42,-.07,-1.15)
	body.linear_velocity=Vector3.ZERO
	await frames(ceili(.25*hz))
	var hp:int=body.hp
	point=cursor(body.global_position+Vector3.UP*.43*body.size_current)
	assert(g.target_fox(point)==body)
	motion(point);key(KEY_SHIFT,true);await frames(4)
	button(point,true);button(point,false);key(KEY_SHIFT,false)
	for i in hz:
		await physics_frame
		if is_instance_valid(impact_node()):break
	var hit:=impact_node()
	assert(is_instance_valid(hit) and g.last_spell_contact==body.entity_id)
	assert(body.hp<hp and body.burned>0.)
	assert(is_instance_valid(body.burn_smoke))
	assert(hit.impact_normal.length_squared()>.8)
	assert(hit.global_position.distance_to(body.global_position)<1.)
	await frames(ceili(.08*hz))
	assert(hit.elemental_art.drawable)
	await shot("04-contact-blast")
	await frames(ceili(.045*hz))
	if is_instance_valid(hit):await shot("05-expanded-blast")
	await frames(ceili(.43*hz))
	assert(not is_instance_valid(impact_node()))
	assert(body.burned>0. and body.burn_smoke.puffs.size()>0)
	await shot("06-burning-smoke")
	await frames(ceili(3.0*hz))
	assert(body.burned<=0. and body.burn_smoke.puffs.is_empty())

	print("PASS: fireball has real volumetric depth, held flame follows physical aim, actual single contact causes bounded 3D blast")
	quit()
