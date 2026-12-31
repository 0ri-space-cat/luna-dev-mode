extends SceneTree
# Actual F5/Shift/cursor input, actual projectile body and floor landings.
const Meadow=preload("res://meadow.tscn")
const Wind=preload("res://mechanics/element_wind_3d.gd")
var w:Node
var g:Node
var ui:CanvasLayer
var hz:=30
var proof:=""
var landed_count:=0
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func click(p:Vector2):motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func cursor(p:Vector3)->Vector2:return w.camera.unproject_position(p)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_WIND_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud
	var fox:RigidBody3D
	for b in g.foxes.values():
		if b.species=="fox":fox=b
		b.capture()
	g.select_tool("wand");click(ui.hud.spell_center(3));await frames(4);assert(g.spell==3)
	var base:Vector3=w.player.global_position+Vector3.UP*.76
	var aim:=cursor(base+Vector3(-2.,0.,-.45))
	motion(aim);key(KEY_SHIFT,true);await frames(ceili(.19*hz))
	button(aim,true);await frames(ceili(.60*hz))
	assert(g.cast_channel and is_instance_valid(g.channel_fx))
	var fx:Node3D=g.channel_fx.elemental_art
	assert(fx.drawable and fx.vapor_vertices>1000)
	var span:float=fx.drawn_start.distance_to(fx.drawn_end)
	assert(span>2.0 and fx.drawn_start.distance_to(g._muzzle(g.tool_aim))<.035)
	assert(fx.drawn_axis.dot((g.held_mesh.global_basis*g.Grip.WAND_EMITTER).normalized())>.98)
	await shot("01-directed")
	await frames(ceili(.14*hz));await shot("02-directed-next")
	motion(cursor(base+Vector3(-1.,0.,-.225)));await frames(ceili(.20*hz))
	assert(absf(fx.drawn_start.distance_to(fx.drawn_end)-span)<.45 and fx.drawable)
	motion(cursor(base+Vector3(-.8,0.,-2.0)));await frames(ceili(.20*hz))
	assert(fx.drawn_axis.dot((g.held_mesh.global_basis*g.Grip.WAND_EMITTER).normalized())>.98)
	await shot("03-direction-diagonal")
	button(aim,false);key(KEY_SHIFT,false);await frames(4);assert(not g.cast_channel)
	# Real projectile swept from the physical star into an existing actor.
	var place:Vector3=w.player.global_position+Vector3(-1.72,.0,-.20)
	assert(fox.release_at(place));fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	await frames(ceili(.26*hz))
	g.mana=100.;g.cooldowns.clear()
	var hp:int=fox.hp;var m:float=fox.mass
	var f:=cursor(fox.global_position+Vector3.UP*.38)
	assert(g.cursor_ray(f).get("collider")==fox)
	motion(f);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(f,true);button(f,false);key(KEY_SHIFT,false)
	var found_projectile:=false
	for i in hz:
		await physics_frame
		if g.projectiles.size()>0 and g.projectiles[0].spell==3:
			var v:Node3D=g.projectiles[0].node
			if v.age>.085:
				found_projectile=true;assert(v.mode=="projectile" and v.drawable)
				await shot("04-short-travel");break
	assert(found_projectile)
	for i in hz:
		await physics_frame
		if g.last_spell_contact==fox.entity_id:break
	assert(g.last_spell_contact==fox.entity_id and fox.wind_spin_elapsed<fox.WIND_SPIN_SECONDS)
	await frames(ceili(.15*hz))
	assert(absf(fox.model.rotation.y-fox.wind_spin_base)>.2)
	assert(fox.hp==hp and is_equal_approx(fox.mass,m))
	await shot("05-short-impact")
	await frames(ceili(.9*hz))
	assert(fox.wind_spin_elapsed>=fox.WIND_SPIN_SECONDS)
	fox.capture()
	# The reusable landing signal only emits after a held magic jump.
	w.magic_landed.connect(func(kind:int,_at:Vector3,_size:float):
		assert(kind==3);landed_count+=1)
	motion(aim);key(KEY_SHIFT,true);await frames(2);tap(KEY_SPACE);await frames(ceili(.12*hz));assert(not w.player.is_on_floor())
	for i in hz*2:
		await physics_frame
		if landed_count>0:break
	assert(landed_count==1 and w.player.is_on_floor())
	await frames(ceili(.18*hz));await shot("06-shift-wind-landing")
	key(KEY_SHIFT,false);await frames(ceili(.8*hz))
	tap(KEY_SPACE);await frames(ceili(.8*hz));assert(landed_count==1)
	print("PASS wind real held ray, moving short vortex, fox spin/force/health/mass, and Shift jump landing signal ",hz)
	quit()
