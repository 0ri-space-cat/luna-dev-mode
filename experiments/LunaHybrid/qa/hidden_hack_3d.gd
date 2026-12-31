extends SceneTree
const Meadow=preload("res://meadow.tscn")
# Test fixture only: the production physical pair is authored separately.
class ProfileFixture extends Node:
	var enabled:=false
	var developer:=false
	var token:='LUNA_WAND'
	func can_cast_hidden_hack()->bool:return enabled
	func hack_wand_token()->String:return token
	func hack_wand_developer()->bool:return developer
var w:Node
var g:Node
var fx:Node
var ui:CanvasLayer
var proof:=""
var hz:=60
var p:=ProfileFixture.new()
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func motion(v:Vector2):
	var e:=InputEventMouseMotion.new();e.position=v;root.push_input(e,true)
func button(v:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=v;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(v:Vector2):button(v,true);button(v,false)
func cast(v:Vector2):
	motion(v);key(KEY_SHIFT,true);await frames(ceili(.19*hz));click(v);key(KEY_SHIFT,false)
func launch_wait()->bool:
	for i in hz:
		await physics_frame
		if is_instance_valid(fx.shot):return true
	return false
func finish_wait():
	for i in hz*2:
		await physics_frame
		if not is_instance_valid(fx.shot):break
	await frames(2)
func reset_cast():
	ui.close_hack();await frames(2);g.mana=100.;g.cooldowns.clear()
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func wall(center:Vector3,normal:Vector3,reflect:bool)->StaticBody3D:
	var b:=StaticBody3D.new();b.collision_layer=1;b.collision_mask=0;b.set_meta("reflects_projectiles",reflect)
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(1.7,1.7,.07);c.shape=sh;b.add_child(c)
	var m:=MeshInstance3D.new();var q:=BoxMesh.new();q.size=sh.size;m.mesh=q;var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#8296b4") if reflect else Color("#9f826d");m.material_override=mat;b.add_child(m)
	w.add_child(b);b.global_position=center;b.look_at(center+normal,Vector3.UP);return b
func _reflection_test(dev:bool,v:Vector2):
	await reset_cast();p.developer=dev
	await cast(v);assert(await launch_wait())
	var point:Vector3=fx.shot.global_position+fx.heading*1.1
	var desired:Vector3=point.direction_to(w.player.global_position+Vector3.UP*.43*w.physical_size)
	var normal:Vector3=(fx.heading-desired).normalized()
	var support:=wall(point,normal,true)
	await finish_wait();assert(fx.last_reflections==1 and fx.last_receiver=="LUNA",str([fx.last_reflections,fx.last_receiver,point,normal]))
	assert(ui.editor.visible==dev)
	if dev:assert(ui.editor.id=="LUNA" and fx.self_lease_valid());await shot("04-reflected-editor")
	ui.close_hack();support.queue_free();await frames(3)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_HACK_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;fx=g.hidden_hack;ui=g.hud
	var fox:RigidBody3D
	for b in g.foxes.values():
		if b.species=="fox":fox=b
		b.capture()
	g.select_tool("wand")
	# Explicit injected authority, not a public HUD slot or shortcut.
	fx.add_child(p);fx.profile_fixture=p;g.spell=11
	var base:Vector3=w.player.global_position
	var pos:=Vector3.INF
	for i in 16:
		var a:=TAU*float(i)/16.
		var target:=base+Vector3(cos(a),0.,sin(a))*4.6
		if w.stage.is_walkable(target) and fox.release_at(target):pos=target;break
	assert(pos.is_finite(),"No distant valid fauna location for test")
	fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	await frames(hz/3)
	var at:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.4)
	assert(not g._near(fox) and g.cursor_ray(at).get("collider")==fox)
	var hp:int=fox.hp
	await cast(at);await frames(hz/2);assert(not is_instance_valid(fx.shot) and not ui.editor.visible and g.releases==0)
	p.enabled=true
	await cast(at);assert(await launch_wait());assert(g.cooldowns.get(11,0.)>1.8 and g.mana<89.)
	await frames(ceili(.10*hz));await shot("01-glitched-projectile")
	await finish_wait();assert(ui.editor.visible and ui.editor.id==fox.entity_id and fx.lease_valid(fox),str([fx.last_receiver,ui.editor.visible,fox.global_position]))
	assert(fox.hp==hp);await shot("02-real-distant-editor")
	ui.editor.show_tab("Физика");await frames(2);ui.editor.pending["mass"]=2.;click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(2)
	assert(not ui.editor.visible and is_equal_approx(fox.mass,2.))
	# No bypass for ordinary static walls. Real terminal sweep, no editor.
	await reset_cast();await cast(at);assert(await launch_wait());var center:Vector3=fx.shot.global_position+fx.heading*1.1;var obstacle:=wall(center,-fx.heading,false)
	await finish_wait();assert(not ui.editor.visible and fx.last_reflections==0 and fx.last_receiver.is_empty());obstacle.queue_free();await frames(3)
	# Revocation even if custody changes and later returns before contact.
	await reset_cast();await cast(at);assert(await launch_wait());p.token="LUNA_WAND_DUPLICATE";await frames(2);p.token="LUNA_WAND";await finish_wait();assert(not ui.editor.visible and fx.authority_lost)
	fox.capture();await frames(3)
	var self_aim:Vector2=w.camera.unproject_position(base+Vector3.UP*.76+Vector3(-2.,0.,-.25))
	await _reflection_test(false,self_aim);await _reflection_test(true,self_aim)
	print("PASS real hidden transport: no unauthorised cast, actual distant fox lease/commit without damage, ordinary wall, custody revocation, reflected PLAYFUL rejection and DEVELOPER self editor ",hz);quit()
