extends SceneTree
## Actual laboratory and physical pocket integration. No synthetic pocket API.
const Scene=preload("res://meadow.tscn")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node;var g:Node;var a:Node;var p:Node;var hz:=30;var proof:=""
func _initialize():call_deferred("run")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func motion(v:Vector2):
	var e:=InputEventMouseMotion.new();e.position=v;root.push_input(e,true)
func click(v:Vector2):
	motion(v)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=v;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func rune(id:String):
	for b in a.panel._runes:
		if b.rune_id==id:click(b.get_global_rect().get_center());await process_frame;return
	assert(false)
func open_lab():
	g.select_tool("mia-lab");await frames(2);tap(KEY_E);await process_frame;assert(a.active() and paused and a.panel._runes.size()==15)
func brew(ids:Array[String]):
	await open_lab()
	for id in ids:await rune(id)
	assert(a.panel._picks==ids and not a.panel._brew.disabled,str([a.panel._picks,a.panel._result.text]))
	var old:int=p.records.size();click(a.panel._brew.get_global_rect().get_center());await process_frame
	assert(a.panel._mixing)
	await create_timer(.76,true).timeout;await process_frame
	assert(not a.active() and not paused and p.records.size()==old+1 and p.selected())
	var r:Dictionary=p.active_record();assert(r.portions==1 and r.kind=="drink" and r.effects==Recipes.effects(Recipes.resolve(ids)))
	return r.id
func drink(id:String):
	assert(p.active_id()==id);tap(KEY_E);await frames(ceili(hz*.65));assert(not p.owns(id) and p.last_consumed==id)
func target_fox():
	var b:RigidBody3D=g.foxes.values()[0];b.apply_changes({"ai_enabled":false})
	b.global_position=w.player.global_position+Vector3.RIGHT*.90;b.linear_velocity=Vector3.ZERO;await frames(2);return b
func throw_to(id:String,b:RigidBody3D):
	assert(p.active_id()==id);var screen:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.35)
	click(screen);await frames(3);assert(not p.owns(id) and a.flights.size()==1)
	await frames(ceili(hz*.65));assert(a.flights.is_empty() and a.last_launch_hit.get("target")==b.entity_id,str([a.last_launch_hit,b.global_position,w.player.global_position]))
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ALCHEMY_THERMAL_PROOF")
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;a=g.alchemy;p=g.pockets
	assert(Recipes.resolve(["Pyro"])=="ALC-R03" and Recipes.resolve(["Tempo"])=="ALC-R10" and Recipes.resolve(["Tempo","Electro"])=="ALC-R27")
	assert(Recipes.effects("ALC-R03")==[{"id":"PYRO","value":8}] and Recipes.effects("ALC-R10")==[{"id":"TEMPO","value":14}] and Recipes.effects("ALC-R27")==[{"id":"WORLD_HASTE","value":60}])
	# Real brew and actual drinking: no immediate invented damage burst.
	g.health=100.;var id:String=await brew(["Pyro"]);await drink(id)
	assert(w.player.has_meta("alchemy_burn_active") and g.health==100.)
	await frames(ceili(hz*.75));assert(g.health==98.);await shot("01-luna-real-burn")
	id=await brew(["Limbo"]);await drink(id);var stop:float=g.health
	assert(not w.player.has_meta("alchemy_burn_active"));await frames(hz+2);assert(g.health==stop)
	# Real throw to frozen creature thaws first; second dose burns it for 8s.
	w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(ceili(hz*.4))
	var b:RigidBody3D=await target_fox();b.frozen=3.;var hp:int=b.hp
	id=await brew(["Pyro"]);await throw_to(id,b)
	assert(b.frozen<=.01 and not b.has_meta("alchemy_burn_active") and b.hp==hp)
	id=await brew(["Pyro"]);await throw_to(id,b)
	assert(b.has_meta("alchemy_burn_active") and b.hp==hp);await shot("02-fox-burn-after-bottle")
	await frames(hz);assert(b.hp==hp-2)
	id=await brew(["Limbo"]);await throw_to(id,b);assert(not b.has_meta("alchemy_burn_active"))
	var before:int=b.hp;await frames(hz);assert(b.hp==before)
	# Real wet geometry, not a forged status flag, extinguishes an active burn.
	var dry_position:Vector3=b.global_position;var wet:=Vector3.INF
	for x in range(140,1130,10):
		for y in range(120,640,10):
			var q:=Stage.ground_point(Vector2(x,y))
			if w.lake.meadow.in_water(q):wet=q;break
		if wet.is_finite():break
	assert(wet.is_finite())
	assert(a._apply(b,Recipes.effects("ALC-R03"),b.global_position,Vector3.RIGHT));assert(b.has_meta("alchemy_burn_active"))
	b.global_position=wet;b.linear_velocity=Vector3.ZERO;await frames(2);assert(not b.has_meta("alchemy_burn_active") and b.hp==before)
	b.global_position=dry_position;b.linear_velocity=Vector3.ZERO;await frames(2)
	# Actual local clock random branch, world untouched; physical profile
	# remains unchanged, only personal time and dependent movement/timers.
	id=await brew(["Tempo"]);await drink(id)
	var local:float=a.local_scale(w.player);assert(local in [a.LOCAL_SLOW,a.LOCAL_FAST]);assert(is_equal_approx(g.world_clock.simulation_scale(),1.) and is_equal_approx(g.world_clock.luna_scale(),local));await shot("03-luna-tempo")
	var remaining:float=a.state[w.player.get_instance_id()].tempo;await frames(Engine.physics_ticks_per_second);assert(absf(a.state[w.player.get_instance_id()].tempo-(remaining-1.))<.17)
	id=await brew(["Limbo"]);await drink(id);assert(is_equal_approx(a.local_scale(w.player),1.) and is_equal_approx(g.world_clock.luna_scale(),1.))
	id=await brew(["Tempo"]);await throw_to(id,b)
	local=a.local_scale(b);assert(local in [a.LOCAL_SLOW,a.LOCAL_FAST] and is_equal_approx(b.time_pace,local));assert(is_equal_approx(g.world_clock.luna_scale(),1.));await shot("04-fox-tempo")
	id=await brew(["Limbo"]);await throw_to(id,b);assert(is_equal_approx(a.local_scale(b),1.) and is_equal_approx(b.time_pace,1.))
	# World-haste is canonical 2x world and 60 real active seconds, not a
	# changed Hourglass slider or accelerated Luna. Actual E brew/drink.
	id=await brew(["Tempo","Electro"]);await drink(id)
	assert(a.world_haste_remaining>59. and a.world_haste_remaining<=60.)
	assert(is_equal_approx(g.world_clock.scale(),1.) and is_equal_approx(g.world_clock.simulation_scale(),2.) and is_equal_approx(g.world_clock.luna_scale(),1.) and is_equal_approx(b.time_pace,2.));await shot("05-world-haste")
	var world_before:float=g.world_clock.world_seconds;var duration:float=a.world_haste_remaining
	await frames(Engine.physics_ticks_per_second);assert(absf(g.world_clock.world_seconds-world_before-2.)<.2 and absf(a.world_haste_remaining-duration+1.)<.15)
	# Temporary haste overlays the ordinary control, rather than overwriting
	# a user-selected Hourglass value or its existing Luna exception.
	assert(g.world_clock.set_pace_scale(.5));await frames(4)
	assert(is_equal_approx(g.world_clock.scale(),.5) and is_equal_approx(g.world_clock.simulation_scale(),1.) and is_equal_approx(g.world_clock.luna_scale(),.5))
	g.world_clock.affects_luna=false;await frames(3);assert(is_equal_approx(g.world_clock.luna_scale(),1.))
	id=await brew(["Limbo"]);await drink(id);assert(a.world_haste_remaining==0. and is_equal_approx(g.world_clock.scale(),.5) and is_equal_approx(g.world_clock.simulation_scale(),.5) and is_equal_approx(g.world_clock.luna_scale(),1.))
	assert(g.world_clock.set_pace_scale(1.));g.world_clock.affects_luna=true;await frames(3)
	print("PASS real brew/drink/throw Pyro (thaw then burn), exact HP ticks, Clear, Tempo personal clock both bodies, World Haste unaffected Luna, cleanup ",hz)
	quit()
