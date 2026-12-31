extends SceneTree
# F5 real physical Nova, shared instability and rejection before mutation.
const Meadow=preload("res://meadow.tscn")
const Lake=preload("res://world/lake_stage.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
var w:Node
var g:Node
var inv:Node
var ws:Node
var ui:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func motion(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func drag_wand(p:Vector2):
	var start:Vector2=ui.hud.tool_center()
	motion(start);button(start,true);motion(p,true);await frames(1)
	assert(inv.dragging_id=="wand")
	button(p,false);await frames(2)
	assert(inv.dragging_id.is_empty())
func aim_at(body_id:String)->Vector2:
	var b:RigidBody3D=inv.records[body_id].body
	for dy:float in [0.,.04,-.025]:
		var p:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*dy)
		if inv.pointed_tool(p)==body_id:return p
	assert(false,"Physical wand ray not found: "+body_id)
	return Vector2.INF
func save_editor():
	click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41))
	await frames(2)
func toggle(id:int):
	var sw:CheckButton=ui.editor.controls["SPELL_ENABLED_"+str(id)]
	assert(ui.editor._scroll.get_global_rect().has_point(sw.get_global_rect().get_center()),str([id,sw.get_global_rect(),ui.editor._scroll.get_global_rect()]))
	click(sw.get_global_rect().get_center());await process_frame
func _near_body(body_id:String,offset:=.68):
	var b:RigidBody3D=inv.records[body_id].body
	for signum in [1.,-1.]:
		var p:Vector3=b.global_position+Vector3.RIGHT*offset*signum
		p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)+.08
		if w.stage.is_walkable(p) and not w.stage.in_water(p):
			w.player.position=p;w.player.velocity=Vector3.ZERO
			await frames(5);return
	assert(false)
func cast():
	var p:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.RIGHT*.5)
	motion(p);key(KEY_SHIFT,true);button(p,true);button(p,false);key(KEY_SHIFT,false)
	await frames(1)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_NOVA_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);inv=g.inventory;ws=g.wands;ui=g.hud
	assert(ws.magic.slots==[0,1,2,3]);g.select_spell(10);assert(g.spell==0)
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(w.lake.inside)
	var shoreline:=Lake.shore_y(640.)
	w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)))
	assert(ws._wet_point(wet).is_finite());await drag_wand(wet)
	assert(ws.duplicate_exists);await frames(ceili(hz*.65));await _near_body("wand-copy")
	var cp:=aim_at("wand-copy");w.girl.rotation.y=atan2(inv.records["wand-copy"].body.global_position.x-w.player.global_position.x,inv.records["wand-copy"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.id==Pair.DUPLICATE and ui.editor.controls.has("SPELL_ENABLED_10"))
	assert(not ws.commit_other(Pair.DUPLICATE,{"SPELL_ENABLED_10":true}))
	assert(ws.commit_other(Pair.DUPLICATE,{"SPELL_ENABLED_0":false,"SPELL_ENABLED_10":true}))
	motion(cp);tap(KEY_F);await frames(3);assert(ws.retained_body=="wand-copy")
	g.select_spell(10);assert(g.spell==10 and ws.magic.slots.has(10));assert(ws.magic.loadouts[Pair.ORIGINAL].slots==[0,1,2,3])
	# Return to real meadow where ordinary bodies already exist.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(not w.lake.inside)
	w.player.position=w.start_pos+Vector3.UP*.08;w.player.velocity=Vector3.ZERO;await frames(hz/3)
	for b in g.foxes.values():
		b.global_position+=Vector3.RIGHT*8.;b.linear_velocity=Vector3.ZERO
	var near:RigidBody3D=g.spawn_fox(w.player.position+Vector3.RIGHT*.9,{"ai_enabled":false})
	var left:RigidBody3D=g.spawn_fox(w.player.position+Vector3.LEFT*.9,{"ai_enabled":false})
	var heavy:RigidBody3D=g.spawn_fox(w.player.position+Vector3.BACK*1.1,{"ai_enabled":false,"mass":5.})
	assert(is_instance_valid(near) and is_instance_valid(left) and is_instance_valid(heavy))
	await frames(5);var initial_hp:int=near.hp
	var O:Vector3=w.player.global_position+Vector3.UP*(10.*g.supernova.Stage.UNIT)
	var C:Vector3=near.global_position+Vector3.UP*(near.collider.shape.height*.55)
	assert(not g.supernova._impulse(O,near,C,near.mass,20).is_zero_approx())
	assert(g.supernova._impulse(O,near,C+Vector3.UP,near.mass,20).is_zero_approx())
	assert(g.supernova._impulse(O,near,O+Vector3.RIGHT*2.,near.mass,20).is_zero_approx())
	var wall:=StaticBody3D.new();wall.collision_layer=1;w.add_child(wall)
	var wall_shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.1,1.2,1.2);wall_shape.shape=box;wall.add_child(wall_shape)
	wall.global_position=O.lerp(C,.5);await frames(2)
	assert(g.supernova._impulse(O,near,C,near.mass,20).is_zero_approx())
	wall.free();await frames(1)
	var mana:float=g.mana;var count:int=g.releases
	await cast();assert(g.releases==count+1 and g.mana<mana-23. and g.cooldowns[10]>1.9)
	assert(near.entity_id in g.supernova.last_hits and left.entity_id in g.supernova.last_hits and not heavy.entity_id in g.supernova.last_hits,str(g.supernova.last_hits))
	assert(near.linear_velocity.x>0. and left.linear_velocity.x<0. and near.hp==initial_hp)
	assert(g.script_recovery.reserved_work>280. and g.script_recovery.reserved_work<=288.)
	await frames(3);await shot("01-wave")
	if OS.get_environment("LUNA_NOVA_NATIVE_ONLY")=="1":
		await frames(5);await shot("02-expansion");print("PASS real native Nova wave");quit();return
	await cast();assert(g.releases==count+1)
	await frames(ceili(2.04*hz));await cast()
	assert(g.releases==count+2 and g.script_recovery.warning());await shot("02-warning")
	await frames(ceili(2.04*hz));mana=g.mana
	var c2:int=g.releases
	var pos:Vector3=w.player.position
	await cast()
	assert(g.releases==c2 and g.mana>=mana-.1 and g.cooldowns[10]<=.001,str([g.releases,c2,g.mana,mana,g.cooldowns[10],g.script_recovery.reserved_work,g.script_recovery.history]))
	await process_frame;assert(paused and g.script_recovery.active and g.script_recovery.history.size()==1)
	await shot("03-recovery")
	# The real tree/physics is paused, not merely a UI label.
	pos=w.player.position
	await create_timer(.25,true).timeout;assert(w.player.position==pos and g.script_recovery.remaining<10.)
	await create_timer(10.0,true).timeout;assert(not paused and not g.script_recovery.busy())
	assert(g.script_recovery.reserved_work==0.)
	var data:Dictionary=g.script_recovery.snapshot();assert(g.script_recovery.restore(data))
	# Same component rejects a script batch against committed Nova pressure.
	assert(g.script_recovery.reserve_supernova());assert(g.script_recovery.reserve_batch(224,2))
	assert(not g.script_recovery.reserve_batch(225,2));await process_frame
	assert(paused and g.script_recovery.history.back().source=="SCRIPTS" and g.script_recovery.history.back().scripts==2)
	print("PASS real wand Nova impulse, mana/cooldown, pressure/shared batch rejection, actual pause, history snapshot and restore ",hz)
	quit()
