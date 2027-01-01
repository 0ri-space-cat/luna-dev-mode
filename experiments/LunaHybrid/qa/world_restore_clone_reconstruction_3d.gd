extends "res://qa/world_restore_clones_3d.gd"
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 var shell_mode:bool=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_qa_clone_reconstruct_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 await _move(Stage.ground_point(Vector2(640,455)))
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 g.select_tool("time-button");await frames(hz);await _travel(true)
 var b:Node3D=await _birth_one(610.,"LUNA_LAKE_COPY");var id:String=b.entity_id
 b.position=Lake.ground_point(Vector2(780.,650.))+Vector3.UP*.08;b.velocity=Vector3.ZERO;b.resize(1.20)
 await frames(hz*2);await _wait_quiet()
 var h:Node=g.world_history;var past:Dictionary=await _checkpoint();var rid:RID=b.get_rid();var model_id:int=b.girl.get_instance_id()
 # QA-only removal of a genuine historical clone. The present game does
 # not advertise an avatar delete command; this exercises the immutable
 # past-body reconstruction contract, not an ordinary player action.
 w.lake.clones.erase(id);b.queue_free();await frames(4);assert(not is_instance_valid(b))
 await _wait_quiet();assert(not h.restore_core.restore(past.state.core) and h.restore_core.last_rejection=="temporal_clone_identity")
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 assert(not h.restore_checkpoint(past) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(w.lake.clones.is_empty() and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001)
 h.restore_core=normal;await frames(4);await _wait_quiet()
 assert(h.restore_checkpoint(past),h.last_restore_rejection)
 var fresh:Node3D=w.lake.clones[id];var want:Dictionary=past.state.core.temporal_clones.state.rows[id].duplicate(true)
 want.epoch=int(want.epoch)+1
 assert(fresh.get_rid()!=rid and fresh.girl.get_instance_id()!=model_id and CP._matches(fresh,want) and w.lake.serial==1 and h.branch==branch+1)
 await frames(4);assert(fresh.is_on_floor())
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable known clone re-materialization, raw bypass rejected, failed construction commit restores missing roster, fresh real RID/mesh ",hz," shell=",shell_mode);quit()
