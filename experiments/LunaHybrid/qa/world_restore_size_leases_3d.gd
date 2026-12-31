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
	assert(fox.release_at(w.player.global_position+Vector3.RIGHT*1.35));await frames(hz/2)
	var baseline:float=w.size_goal;var fox_base:float=fox.size_goal;var fox_record:float=fox.record.get_parameter("size")
	var id:String=await brew(["Cosmo","Limbo"]);await drink(id)
	id=await brew(["Cosmo","Eterna"]);await throw_to(id,fox)
	assert(w.player.has_meta("alchemy_size_active") and fox.has_meta("alchemy_size_active"))
	assert(turtle.release_at(w.player.global_position+Vector3.LEFT*1.35));await frames(hz/2)
	var at:Vector3=w.player.global_position+Vector3(0.,0.,1.6);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
	assert(axo.release_at(at));await frames(hz/2)
	g.select_tool("wand");await frames(hz*3)
	var h:Node=g.world_history;var choice:Dictionary=h.checkpoint(.5)
	assert(not choice.is_empty() and choice.state.get("core_restore_ready",false),str([h.restore_core._quiet(),h.restore_core._status_capture(),choice.get("stamp")]))
	var core:Dictionary=choice.state.core.duplicate(true);var rows:Dictionary=core.temporary_statuses
	assert(rows.has("@LUNA") and rows.has(fox.entity_id) and rows["@LUNA"].scale_lease.mode=="SHRINK" and rows[fox.entity_id].scale_lease.mode=="GROW")
	assert(absf(w.physical_size-.55)<.01 and fox.size_current>fox_base+.30 and fox.record.get_parameter("size")==fox_record)
	var fox_rid:RID=fox.get_rid();var player_rid:RID=w.player.get_rid()
	g.world_clock.affects_luna=true;assert(g.world_clock.set_pace_scale(4.))
	for i in hz*30:
		await physics_frame
		if a.state.is_empty():break
	assert(a.state.is_empty(),str(a.state))
	assert(g.world_clock.set_pace_scale(1.));await frames(hz)
	assert(absf(w.physical_size-baseline)<.01 and absf(fox.size_current-fox_base)<.01,str([w.physical_size,w.size_goal,baseline,fox.size_current,fox.size_goal,fox_base]))
	var branch:int=h.branch
	var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
	assert(not h.restore_checkpoint(choice) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
	assert(a.state.is_empty() and not w.player.has_meta("alchemy_size_active") and not fox.has_meta("alchemy_size_active") and h.branch==branch)
	h.restore_core=normal;await frames(3)
	var forged:Dictionary=core.duplicate(true);forged.temporary_statuses["@LUNA"].scale_lease.baseline=900.
	assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="status_schema")
	assert(h.restore_checkpoint(choice),h.last_restore_rejection)
	assert(fox.get_rid()==fox_rid and w.player.get_rid()==player_rid and h.branch==branch+1)
	assert(w.physical_size==core.player.size and fox.size_current==core.fauna[fox.entity_id].size and fox.record.get_parameter("size")==fox_record)
	assert(h.restore_core._canon(h.restore_core._status_capture().rows)==h.restore_core._canon(rows))
	assert(w.player.has_meta("alchemy_size_active") and fox.has_meta("alchemy_size_active"))
	await frames(hz)
	assert(a.state[w.player.get_instance_id()].remaining<rows["@LUNA"].scale_lease.remaining and a.state[fox.get_instance_id()].remaining<rows[fox.entity_id].scale_lease.remaining)
	# Expiry returns to real baseline via the existing spring, not permanent hacked size.
	g.world_clock.affects_luna=true;assert(g.world_clock.set_pace_scale(4.))
	for i in hz*30:
		await physics_frame
		if a.state.is_empty():break
	assert(g.world_clock.set_pace_scale(1.));await frames(hz)
	assert(a.state.is_empty() and absf(w.physical_size-baseline)<.01 and absf(fox.size_current-fox_base)<.01 and fox.record.get_parameter("size")==fox_record,str([w.physical_size,w.size_goal,baseline,fox.size_current,fox.size_goal,fox_base,a.state]))
	print("PASS real brewed size leases, historical baseline and spring, same RIDs, invalid passport, atomic rollback and expiry ",hz);quit()
