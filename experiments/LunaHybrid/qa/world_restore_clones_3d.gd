extends "res://qa/world_restore_cross_region_3d.gd"
const CP=preload("res://mechanics/profile_clone_state_3d.gd")
func _birth_one(x:float,id:String)->Node3D:
 for i in hz*7:
  if float(w.lake.cooldowns.get("LUNA",0.))<=0. and w.lake.global_cooldown<=0.:break
  await frames(1)
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06
 w.player.velocity=Vector3.ZERO
 for i in hz*2:
  if w.lake.clones.has(id):break
  await frames(1)
 assert(w.lake.clones.has(id),"real lake birth "+id)
 var b:Node3D=w.lake.clones[id]
 await _move(Lake.ground_point(Vector2(530.,665.)))
 for i in hz*14:
  if not w.lake.births.has(id) and b.action!="BIRTH" and b.is_on_floor():break
  await frames(1)
 assert(not w.lake.births.has(id) and b.action!="BIRTH" and b.is_on_floor(),"real birth must settle")
 b.ai_enabled=false;return b
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CLONE_HISTORY_PROOF")
 var shell_mode:bool=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_qa_clone_history_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 await _move(Stage.ground_point(Vector2(640,455)))
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 g.select_tool("time-button");await frames(hz)
 var h:Node=g.world_history;var hero_rid:RID=w.player.get_rid()
 var meadow_choice:Dictionary=await _checkpoint();var meadow_stamp:float=meadow_choice.stamp
 await _travel(true);check_region("DUPLICATION_LAKE")
 assert(w.lake.clones.is_empty())
 var c1:Node3D=await _birth_one(610.,"LUNA_LAKE_COPY")
 var rid1:RID=c1.get_rid();var model1:Node3D=c1.girl
 # Genuine birth trajectory has completed. Fix the harmless fixture's
 # positions on separate actual dry supports for repeatable geometry.
 c1.position=Lake.ground_point(Vector2(780.,650.))+Vector3.UP*.08;c1.velocity=Vector3.ZERO;c1.resize(1.20)
 await frames(hz*2);await _wait_quiet()
 var one:Dictionary=await _checkpoint();var saved:Dictionary=one.state.core.temporal_clones.state.rows[c1.entity_id]
 assert(one.state.core.temporal_clones.state.order==[c1.entity_id] and one.state.core.temporal_clones.instances[c1.entity_id]==str(c1.get_instance_id()))
 await screenshot("01-one-real-clone")
 # A subsequent actual Lake birth is not part of this chosen checkpoint.
 c1.resize(.85);c1.speed=.75;await frames(hz*2)
 var c2:Node3D=await _birth_one(900.,"LUNA_LAKE_COPY_2")
 c2.position=Lake.ground_point(Vector2(930.,660.))+Vector3.UP*.08;c2.velocity=Vector3.ZERO
 await frames(hz);await _wait_quiet()
 assert(w.lake.clones.keys()==[c1.entity_id,c2.entity_id] and CP.calm(c1) and CP.calm(c2))
 var rid2:RID=c2.get_rid();var current:Dictionary=h.restore_core.capture();var branch:int=h.branch
 # Raw edits cannot authorize roster changes, even with legitimate old data.
 assert(not h.restore_core.restore(one.state.core) and h.restore_core.last_rejection=="temporal_clone_identity")
 var forged:Dictionary=current.duplicate(true);forged.temporal_clones.instances[c1.entity_id]=str(c2.get_instance_id())
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="temporal_clone_identity")
 forged=current.duplicate(true);forged.temporal_clones.state.rows[c1.entity_id].position=forged.player.position.duplicate()
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="temporal_clone_geometry")
 assert(w.lake.clones.size()==2 and c1.get_rid()==rid1 and c2.get_rid()==rid2)
 await screenshot("02-two-later-real-clones")
 # Deliberate postcondition failure must reinsert the same parked body,
 # not reconstruct a replacement or advance its AI.
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 var row1:Dictionary=CP._row(c1);var row2:Dictionary=CP._row(c2);var clock:float=g.world_clock.world_seconds
 assert(not h.restore_checkpoint(one) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(w.lake.clones.keys()==current.temporal_clones.state.order and c1.get_rid()==rid1 and c2.get_rid()==rid2 and CP._matches(c1,row1) and CP._matches(c2,row2))
 assert(h.branch==branch and absf(g.world_clock.world_seconds-clock)<.0001)
 h.restore_core=normal;await frames(4);await _wait_quiet()
 assert(h.restore_checkpoint(one),h.last_restore_rejection)
 assert(w.lake.clones.keys()==[c1.entity_id] and c1.get_rid()==rid1 and c1.girl==model1 and w.lake.serial==1 and h.branch==branch+1 and w.player.get_rid()==hero_rid)
 var new_epoch:int=int(saved.epoch)+1;saved.epoch=new_epoch
 assert(CP._matches(c1,saved) and c2.is_queued_for_deletion())
 await frames(4);assert(not is_instance_valid(c2))
 await screenshot("03-one-restored-same-body")
 # Cross-address rewind before clone birth removes the remaining later
 # genuine body, leaving the previous region and actor identity intact.
 var earlier:Dictionary=h.checkpoint(h.now-meadow_stamp)
 assert(not earlier.is_empty() and earlier.state.core.region=="MEADOWS")
 assert(h.restore_checkpoint(earlier),h.last_restore_rejection)
 check_region("MEADOWS");assert(w.lake.clones.is_empty() and w.lake.serial==0 and w.player.get_rid()==hero_rid)
 await frames(4);assert(not is_instance_valid(c1));await screenshot("04-before-birth-return")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable actual clone birth rewind, same RID/mesh, exact rows and serial, raw forgery refusal, injected rollback, cross region earlier birth ",hz," shell=",shell_mode);quit()
