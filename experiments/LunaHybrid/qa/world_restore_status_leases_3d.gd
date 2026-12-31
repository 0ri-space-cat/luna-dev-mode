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
	# Real rune/custody path. First brew and throw R45 to fox.
	var id:String=await brew(["Limbo","Tempo"]);await throw_to(id,fox)
	assert(fox.has_meta("alchemy_sleep_active"))
	# Source of independent flute lease is the same verified body method
	# (flute's real input sequence is covered by qa/flute_3d).
	assert(fox.try_music_sleep(30.))
	# Second real dose, Amora on a different physical creature.
	assert(turtle.release_at(w.player.global_position+Vector3.LEFT*1.05));await frames(hz/2)
	id=await brew(["Amora"]);await throw_to(id,turtle)
	assert(turtle.get_meta("alchemy_social")=="CHARM")
	# All captured QA bodies are returned to physical ground before sampling;
	# never invent a second occupied capsule.
	var at:Vector3=w.player.global_position+Vector3(0.,0.,1.45);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
	assert(axo.release_at(at));await frames(hz/2)
	g.select_tool("wand");await frames(hz*3)
	var history:Node=g.world_history
	var choice:Dictionary={}
	for i in hz*4:
		choice=history.checkpoint(1.)
		if not choice.is_empty() and choice.state.get("core_restore_ready",false) and choice.state.core.get("temporary_statuses",{}).has(turtle.entity_id):break
		await physics_frame
	assert(not choice.is_empty() and choice.state.get("core_restore_ready",false),str([history.restore_core._quiet(),history.restore_core._status_capture(),choice.get("stamp")]))
	var statuses:Dictionary=choice.state.core.temporary_statuses.duplicate(true)
	assert(statuses.has(fox.entity_id) and statuses.has(turtle.entity_id))
	var old_fox:Dictionary=statuses[fox.entity_id];var old_turtle:Dictionary=statuses[turtle.entity_id]
	assert(old_fox.sleep>0. and old_fox.music>old_fox.sleep and old_turtle.social=="CHARM" and old_turtle.social_remaining>0.)
	var fox_rid:RID=fox.get_rid();var turtle_rid:RID=turtle.get_rid()
	var before_hp:int=fox.hp;var before_branch:int=history.branch
	# Real expiry under simulation time. No further recipe/pocket mutation.
	assert(g.world_clock.set_pace_scale(4.))
	for i in 1400:
		await physics_frame
		if not fox.has_meta("alchemy_sleep_active") and fox.music_sleep_remaining==0. and not turtle.has_meta("alchemy_social"):break
	assert(not fox.has_meta("alchemy_sleep_active") and fox.music_sleep_remaining==0. and not turtle.has_meta("alchemy_social"))
	assert(g.world_clock.set_pace_scale(1.));await frames(hz)
	assert(history.restore_core._status_capture().rows.is_empty())
	var live_clock:float=g.world_clock.world_seconds
	# A deliberately failed postcondition must roll back both physical
	# and status state; no ghost sleep or lost identity survives.
	var normal:RefCounted=history.restore_core;var fault:=FaultCore.new();fault.setup(history);history.restore_core=fault
	assert(not history.restore_checkpoint(choice) and history.last_restore_rejection=="postcondition_rollback",history.last_restore_rejection)
	assert(history.branch==before_branch and g.world_clock.world_seconds==live_clock and not fox.has_meta("alchemy_sleep_active") and not turtle.has_meta("alchemy_social") and fox.music_sleep_remaining==0.)
	history.restore_core=normal;await frames(3)
	# Mutating the caller's decoded copy does not change the stored source.
	choice.state.core.temporary_statuses[fox.entity_id].sleep=-900.
	assert(history.restore_checkpoint(choice),history.last_restore_rejection)
	assert(history.branch==before_branch+1 and fox.get_rid()==fox_rid and turtle.get_rid()==turtle_rid and fox.hp==before_hp)
	assert(history.restore_core._canon(history.restore_core._status_capture().rows)==history.restore_core._canon(statuses))
	assert(fox.get_parameter("asleep") and not fox.record.get_parameter("asleep") and turtle.get_meta("alchemy_social")=="CHARM")
	await frames(hz)
	assert(a.state[fox.get_instance_id()].sleep_remaining<old_fox.sleep and fox.music_sleep_remaining<old_fox.music and a.state[turtle.get_instance_id()].social_remaining<old_turtle.social_remaining)
	# An unsupported simultaneous effect still refuses without remapping.
	var quiet_choice:Dictionary=history.checkpoint(.5)
	assert(not quiet_choice.is_empty() and quiet_choice.state.core_restore_ready)
	assert(a._apply(w.player,Recipes.effects("ALC-R27"),w.player.global_position,Vector3.RIGHT))
	assert(not history.restore_core._quiet())
	assert(not history.restore_checkpoint(quiet_choice) and history.last_restore_rejection=="unsupported_active_state")
	# Clear unsupported world haste, expire the restored leases again, sample an
	# actual quiet checkpoint and prove the inverse direction too.
	assert(a.apply_dose(Recipes.effects("ALC-R09")))
	assert(g.world_clock.set_pace_scale(4.))
	for i in 1400:
		await physics_frame
		if not fox.has_meta("alchemy_sleep_active") and fox.music_sleep_remaining==0. and not turtle.has_meta("alchemy_social"):break
	assert(g.world_clock.set_pace_scale(1.));await frames(hz*3)
	var before_rage:Dictionary=history.checkpoint(1.)
	assert(not before_rage.is_empty() and before_rage.state.core_restore_ready and before_rage.state.core.temporary_statuses.is_empty())
	# Supplemental fixture application exercises real canonical executor,
	# with no ingredient or item roster changes across the checkpoint.
	assert(a._apply(fox,Recipes.effects("ALC-R15"),fox.global_position,Vector3.RIGHT))
	assert(fox.has_meta("alchemy_social") and history.restore_core._quiet())
	var forged:Dictionary=before_rage.state.core.duplicate(true)
	forged.temporary_statuses[fox.entity_id]={"music":0.,"sleep":0.,"social":"RAGE","social_remaining":99.,"shove_cooldown":0.}
	assert(not history.restore_core.restore(forged) and history.restore_core.last_rejection=="status_schema" and fox.get_meta("alchemy_social")=="RAGE")
	assert(history.restore_checkpoint(before_rage),history.last_restore_rejection)
	assert(not fox.has_meta("alchemy_social") and a.state.is_empty() and history.restore_core._status_capture().rows.is_empty() and fox.get_rid()==fox_rid)
	print("PASS immutable real potion and flute lease checkpoint, expiry, postcondition rollback, restored same RIDs and ticking; unsafe world haste still refuses ",hz);quit()
