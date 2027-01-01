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
	var id:String=await brew(["Tempo"]);await throw_to(id,fox)
	id=await brew(["Tempo"]);await drink(id)
	assert(turtle.release_at(w.player.global_position+Vector3.LEFT*1.05));await frames(hz/2)
	var at:Vector3=w.player.global_position+Vector3(0.,0.,1.45);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
	assert(axo.release_at(at));await frames(hz/2)
	g.select_tool("wand");await frames(hz*2)
	var h:Node=g.world_history;var choice:Dictionary=h.checkpoint(.5)
	# At 30 Hz a Tempo lease can increase physical solver ticks; a fixed
	# number of physics-frame waits is no longer a fixed real history span.
	# Wait for the actual valid historical checkpoint, not a guessed count.
	for i in hz*4:
		if not choice.is_empty() and choice.state.get("core_restore_ready",false):break
		await physics_frame
		choice=h.checkpoint(.5)
	assert(not choice.is_empty() and choice.state.get("core_restore_ready",false),str([h.restore_core._quiet(),h.restore_core._status_capture(),choice.get("stamp")]))
	var core:Dictionary=choice.state.core.duplicate(true);var rows:Dictionary=core.temporary_statuses
	assert(rows.has(fox.entity_id) and rows.has("@LUNA") and rows["@LUNA"].has("tempo") and rows[fox.entity_id].has("tempo"))
	var fox_rid:RID=fox.get_rid();var player_rid:RID=w.player.get_rid();var rng:int=a.rng.state
	# Both leases really expire; shortcut only the real ordinary world clock.
	g.world_clock.affects_luna=true;assert(g.world_clock.set_pace_scale(4.))
	for i in hz*30:
		await physics_frame
		if a.state.is_empty():break
	assert(a.state.is_empty(),str(a.state))
	assert(g.world_clock.set_pace_scale(1.));await frames(hz*2)
	var branch:int=h.branch;var normal:RefCounted=h.restore_core
	var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
	assert(not h.restore_checkpoint(choice) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
	assert(a.state.is_empty() and g.world_clock.luna_scale()==1. and fox.time_pace==1. and h.branch==branch)
	h.restore_core=normal;await frames(3)
	var forged:Dictionary=core.duplicate(true);forged.temporary_statuses["@LUNA"].tempo.factor=9.
	assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="status_schema")
	assert(h.restore_checkpoint(choice),h.last_restore_rejection)
	assert(fox.get_rid()==fox_rid and w.player.get_rid()==player_rid and h.branch==branch+1 and a.rng.state==rng)
	assert(h.restore_core._canon(h.restore_core._status_capture().rows)==h.restore_core._canon(rows))
	assert(is_equal_approx(g.world_clock.luna_scale(),float(rows["@LUNA"].tempo.factor)) and is_equal_approx(fox.time_pace,float(rows[fox.entity_id].tempo.factor)))
	var luna_art:Node3D=a.state[w.player.get_instance_id()].tempo_art;var fox_art:Node3D=a.state[fox.get_instance_id()].tempo_art
	assert(is_instance_valid(luna_art) and luna_art.get_parent()==w.player and is_instance_valid(fox_art) and fox_art.get_parent()==fox)
	var old_world:float=g.world_clock.world_seconds
	await frames(hz)
	var elapsed:float=g.world_clock.world_seconds-old_world
	var lr:float=a.state[w.player.get_instance_id()].tempo;var fr:float=a.state[fox.get_instance_id()].tempo
	assert(elapsed>.1 and absf(lr-(float(rows["@LUNA"].tempo.remaining)-elapsed))<.035 and absf(fr-(float(rows[fox.entity_id].tempo.remaining)-elapsed))<.035,str([lr,fr,elapsed,rows]))
	assert(a.apply_dose(Recipes.effects("ALC-R09")));assert(a._apply(fox,Recipes.effects("ALC-R09"),fox.global_position,Vector3.RIGHT));await frames(4)
	assert(a.state.is_empty() and not is_instance_valid(luna_art) and not is_instance_valid(fox_art) and g.world_clock.luna_scale()==1. and fox.time_pace==1.)
	print("PASS real brewed personal Tempo leases, exact remaining base clocks, factors, same RIDs, no RNG reroll, visual cleanup, invalid passport and rollback ",hz);quit()
