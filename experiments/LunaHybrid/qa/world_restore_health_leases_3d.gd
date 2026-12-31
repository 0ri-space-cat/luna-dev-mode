extends "res://qa/alchemy_thermal_tempo_3d.gd"
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
	var fail_once:=true
	func _matches(plan:Dictionary)->bool:
		if fail_once:fail_once=false;return false
		return super._matches(plan)
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;a=g.alchemy;p=g.pockets
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var turtle:RigidBody3D;var axo:RigidBody3D
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false);b.capture()
		if b.species=="turtle":turtle=b
		if b.species=="axolotl":axo=b
	await frames(hz/2)
	assert(fox.release_at(w.player.global_position+Vector3.RIGHT*1.05));await frames(hz/2)
	fox.damage(50);g.health=40.
	var id:String=await brew(["Eterna"]);await throw_to(id,fox)
	id=await brew(["Eterna"]);await drink(id)
	id=await brew(["Pyro"]);await throw_to(id,fox)
	id=await brew(["Pyro"]);await drink(id)
	assert(a.state[fox.get_instance_id()].regen>0. and a.state[w.player.get_instance_id()].regen>0. and w.player.has_meta("alchemy_burn_active"))
	assert(turtle.release_at(w.player.global_position+Vector3.LEFT*1.05));await frames(hz/2)
	var at:Vector3=w.player.global_position+Vector3(0.,0.,1.45);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
	assert(axo.release_at(at));await frames(hz/2)
	g.select_tool("wand");await frames(hz*2)
	var h:Node=g.world_history;var choice:Dictionary=h.checkpoint(.5)
	assert(not choice.is_empty() and choice.state.get("core_restore_ready",false),str([h.restore_core._quiet(),h.restore_core._status_capture(),choice.get("stamp")]))
	var core:Dictionary=choice.state.core.duplicate(true);var rows:Dictionary=core.temporary_statuses
	assert(rows.has(fox.entity_id) and rows.has("@LUNA") and rows["@LUNA"].has("burn") and rows[fox.entity_id].has("burn"))
	var fox_rid:RID=fox.get_rid();var player_rid:RID=w.player.get_rid()
	g.world_clock.affects_luna=true;assert(g.world_clock.set_pace_scale(4.))
	for i in hz*16:
		await physics_frame
		if a.state.is_empty():break
	assert(a.state.is_empty() and not w.player.has_meta("alchemy_burn_active") and not fox.has_meta("alchemy_burn_active"),str(a.state))
	assert(g.world_clock.set_pace_scale(1.));await frames(hz)
	var hp:float=g.health;var fox_hp:int=fox.hp;var branch:int=h.branch
	var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
	assert(not h.restore_checkpoint(choice) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
	assert(g.health==hp and fox.hp==fox_hp and a.state.is_empty() and not w.player.has_meta("alchemy_burn_active") and h.branch==branch)
	h.restore_core=normal;await frames(3)
	var forged:Dictionary=core.duplicate(true);forged.temporary_statuses["@LUNA"].burn=900.
	assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="status_schema")
	assert(h.restore_checkpoint(choice),h.last_restore_rejection)
	assert(fox.get_rid()==fox_rid and w.player.get_rid()==player_rid and h.branch==branch+1)
	assert(g.health==core.player.health and fox.hp==int(core.fauna[fox.entity_id].hp))
	assert(h.restore_core._canon(h.restore_core._status_capture().rows)==h.restore_core._canon(rows))
	assert(w.player.has_meta("alchemy_burn_active") and fox.has_meta("alchemy_burn_active"))
	var luna_regen:float=rows["@LUNA"].regen;var burn:float=rows["@LUNA"].burn;var fox_regen:float=rows[fox.entity_id].regen;var fox_burn:float=rows[fox.entity_id].burn
	await frames(hz)
	var lr:float=a.state[w.player.get_instance_id()].regen;var br:float=a.state[w.player.get_instance_id()].burn_remaining;var fr:float=a.state[fox.get_instance_id()].regen;var fb:float=a.state[fox.get_instance_id()].burn_remaining
	assert(lr<luna_regen and br<burn and fr<fox_regen and fb<fox_burn)
	var regen_ticks:int=ceili(luna_regen)-ceili(lr);var burn_ticks:int=ceili(burn-.00001)-ceili(br-.00001)
	assert(g.health==core.player.health+regen_ticks-2*burn_ticks and fox.hp==int(core.fauna[fox.entity_id].hp)+ceili(fox_regen)-ceili(fr)-2*(ceili(fox_burn-.00001)-ceili(fb-.00001)))
	print("PASS real brewed health leases, exact HP/ticks, same RIDs, invalid passport, atomic rollback ",hz);quit()
