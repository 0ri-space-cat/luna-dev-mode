extends "res://qa/alchemy_thermal_tempo_3d.gd"
func player_walk()->float:
	Input.action_press("walk_left");await frames(ceili(hz*.65))
	var speed:=Vector2(w.player.velocity.x,w.player.velocity.z).length()
	Input.action_release("walk_left");await frames(ceili(hz*.4));return speed
func fox_walk(b:RigidBody3D)->float:
	b.record.set_parameter("behavior_mode","WANDER");b.record.set_parameter("ai_enabled",true)
	b.wander_dir=Vector3.RIGHT;b.wander_timer=100.
	await frames(ceili(hz*.65))
	var v:Vector3=b.sim_velocity();var speed:=Vector2(v.x,v.z).length()
	b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE");b.linear_velocity=Vector3.ZERO
	await frames(2);return speed
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;a=g.alchemy;p=g.pockets
	assert(Recipes.resolve(["Hydro","Electro"])=="ALC-R22" and Recipes.effects("ALC-R22")==[{"id":"ENERGY","value":16}])
	var home:Vector3=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1
	w.player.position=home;w.player.velocity=Vector3.ZERO
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var turtle:RigidBody3D;var axo:RigidBody3D
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false);b.capture()
		if b.species=="turtle":turtle=b
		if b.species=="axolotl":axo=b
	await frames(hz/2)
	var baseline:float=g.luna_speed;var fox_base:float=fox.record.get_parameter("speed")
	var normal:float=await player_walk();assert(normal>baseline*.9,str(normal))
	w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	var id:String=await brew(["Hydro","Electro"]);await drink(id)
	assert(w.player.has_meta("alchemy_energy_active") and a.state[w.player.get_instance_id()].energy_remaining>15.)
	var boosted:float=await player_walk()
	assert(boosted>normal*1.85 and boosted<normal*2.15,str([normal,boosted]))
	assert(g.luna_speed==baseline and g.world_clock.scale()==1. and g.world_clock.luna_scale()==1.)
	w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	var fox_at:Vector3=w.player.global_position+Vector3.RIGHT*1.05
	fox_at.y=w.stage.height_at(Vector2(fox_at.x,fox_at.z),-4.)
	assert(fox.release_at(fox_at));fox.relocate_local(fox_at);await frames(hz/2)
	var fox_normal:float=await fox_walk(fox);assert(fox_normal>fox_base*.25,str(fox_normal))
	fox.relocate_local(fox_at);await frames(hz/2)
	id=await brew(["Hydro","Electro"]);await throw_to(id,fox)
	assert(fox.has_meta("alchemy_energy_active") and fox.record.get_parameter("speed")==fox_base and fox.time_pace==1.)
	assert(is_equal_approx(fox.drive_speed(),fox_base*2.))
	fox.relocate_local(fox_at);await frames(hz/2)
	var fox_boost:float=await fox_walk(fox)
	assert(fox_boost>fox_normal*1.5,str([fox_normal,fox_boost]))
	fox.relocate_local(fox_at);await frames(hz/2)
	assert(turtle.release_at(w.player.global_position+Vector3.LEFT*1.35));await frames(hz/2)
	var at:Vector3=w.player.global_position+Vector3(0.,0.,1.6);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
	assert(axo.release_at(at));await frames(hz/2)
	g.select_tool("wand");await frames(hz*2)
	var h:Node=g.world_history;var choice:Dictionary=h.checkpoint(.5)
	assert(not choice.is_empty() and choice.state.get("core_restore_ready",false),str([h.restore_core._quiet(),h.restore_core._status_capture(),choice.get("stamp")]))
	var rows:Dictionary=choice.state.core.temporary_statuses
	assert(rows.has("@LUNA") and rows.has(fox.entity_id) and rows["@LUNA"].energy>0. and rows[fox.entity_id].energy>0.)
	var fox_rid:RID=fox.get_rid();var player_rid:RID=w.player.get_rid()
	g.world_clock.affects_luna=true;assert(g.world_clock.set_pace_scale(4.))
	for i in hz*30:
		await physics_frame
		if a.state.is_empty():break
	assert(a.state.is_empty() and not w.player.has_meta("alchemy_energy_active") and not fox.has_meta("alchemy_energy_active"))
	assert(g.world_clock.set_pace_scale(1.));await frames(hz)
	assert(h.restore_checkpoint(choice),h.last_restore_rejection)
	assert(fox.get_rid()==fox_rid and w.player.get_rid()==player_rid and h.restore_core._canon(h.restore_core._status_capture().rows)==h.restore_core._canon(rows))
	assert(w.player.has_meta("alchemy_energy_active") and fox.has_meta("alchemy_energy_active"))
	# Re-dose refreshes, never multiplies twice. Clear ends the same lease.
	assert(a.apply_dose(Recipes.effects("ALC-R22")));assert(a.state[w.player.get_instance_id()].energy_remaining==16.)
	assert(a.apply_dose(Recipes.effects("ALC-R09")));assert(not w.player.has_meta("alchemy_energy_active"))
	assert(a._apply(fox,Recipes.effects("ALC-R09"),fox.global_position,Vector3.RIGHT));assert(not fox.has_meta("alchemy_energy_active"))
	await frames(2);assert(a.state.is_empty() and g.luna_speed==baseline and fox.record.get_parameter("speed")==fox_base)
	print("PASS R22 actual rune brew/drink/throw, measured Luna/fox drive speeds ",normal,"/",boosted," ",fox_normal,"/",fox_boost,", expiry and restore, refresh and clear ",hz);quit()
