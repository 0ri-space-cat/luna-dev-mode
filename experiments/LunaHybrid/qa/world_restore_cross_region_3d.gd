extends "res://qa/direct_hack_3d.gd"
const Restore=preload("res://mechanics/world_restore_3d.gd")
const Lake=preload("res://world/lake_stage.gd")
const Session=preload("res://shell/session_3d.tscn")
var host:Node
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
func _move(point:Vector3):
 w.player.global_position=point+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
func _wait_quiet():
 var core:RefCounted=g.world_history.restore_core
 for i in hz*4:
  var raw:Dictionary=core.capture()
  if not raw.is_empty() and not core._validate(raw).is_empty():return
  await frames(1)
 assert(false,core.last_rejection)
func _checkpoint()->Dictionary:
 await _wait_quiet();await frames(hz*2)
 var choice:Dictionary=g.world_history.checkpoint(.5)
 assert(not choice.is_empty() and choice.state.get("core_restore_ready",false))
 return choice
func _travel(to_lake:bool):
 await _move(w.lake.gate_point());assert(w.lake.near_gate())
 tap(KEY_E);await frames(hz/2)
 assert(w.lake.inside==to_lake)
 # Traverse the same real authored gate, then use the real physical
 # camera to release the cave's initial opening-shot lock.
 if g.camera_runtime.mode=="LOCKED":
  if to_lake:await _move(Lake.ground_point(Vector2(430.,665.)))
  assert(not w.lake.near_gate())
  g.select_tool("camera");await frames(3);tap(KEY_E);await frames(4);assert(g.camera_runtime.mode=="FOLLOW")
 g.select_tool("time-button");await frames(hz/2);await _wait_quiet()
func check_region(id:String):
 assert(g.camera_runtime.region()==id and g.hud._location_id==id and w.stage==(w.lake.cave if id=="DUPLICATION_LAKE" else w.lake.meadow),str([g.camera_runtime.region(),g.hud._location_id,w.stage.name,id]))
 assert(g.camera_runtime.previous_region==id and g.camera_runtime.mode=="FOLLOW")
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CROSS_REWIND_PROOF")
 var shell_mode:bool=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_qa_cross_rewind_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 await _move(Stage.ground_point(Vector2(640,455)))
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 g.select_tool("time-button");await frames(hz)
 var h:Node=g.world_history;var hero:CharacterBody3D=w.player;var hero_rid:RID=hero.get_rid();var model:Node3D=w.girl
 var initial:Dictionary=await _checkpoint()
 var source:Vector3=h.restore_core.read_vec(initial.state.core.player.position)
 var before_time:float=initial.state.core.clock.seconds
 var world_rids:Dictionary={}
 for b:RigidBody3D in g.foxes.values():world_rids[b.entity_id]=b.get_rid()
 var tool:RigidBody3D=g.inventory.records["time-button"].body
 await _travel(true);check_region("DUPLICATION_LAKE");assert(w.lake.clones.is_empty())
 var branch:int=h.branch;var reset:int=w.reset_count;var lake_pos:Vector3=hero.global_position
 var camera:Transform3D=w.camera.global_transform;var camera_size:float=w.camera.size;var clock:float=g.world_clock.world_seconds
 # A supplied arbitrary raw cross-region state is not itself authority.
 assert(not h.restore_core.restore(initial.state.core) and h.restore_core.last_rejection=="region_or_schema")
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(initial) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 check_region("DUPLICATION_LAKE")
 assert(hero.global_position.distance_to(lake_pos)<.004 and w.reset_count==reset and h.branch==branch and absf(g.world_clock.world_seconds-clock)<.0001)
 assert(w.camera.global_transform.is_equal_approx(camera) and is_equal_approx(w.camera.size,camera_size))
 h.restore_core=normal;await frames(4);await _wait_quiet()
 assert(h.restore_checkpoint(initial),h.last_restore_rejection)
 check_region("MEADOWS")
 assert(hero.get_rid()==hero_rid and w.girl==model and hero.global_position.distance_to(source)<.004 and absf(g.world_clock.world_seconds-before_time)<.001 and h.branch==branch+1 and w.reset_count==reset+1)
 await frames(4);check_region("MEADOWS");await screenshot("01-cross-rewind-meadow")
 assert(not h.restore_checkpoint(initial) and h.last_restore_rejection=="stale_choice")
 await _travel(true);check_region("DUPLICATION_LAKE")
 var lake_choice:Dictionary=await _checkpoint();var lake_saved:Vector3=h.restore_core.read_vec(lake_choice.state.core.player.position)
 await _travel(false);check_region("MEADOWS")
 branch=h.branch;reset=w.reset_count
 assert(h.restore_checkpoint(lake_choice),h.last_restore_rejection)
 check_region("DUPLICATION_LAKE")
 assert(hero.get_rid()==hero_rid and w.girl==model and hero.global_position.distance_to(lake_saved)<.004 and g.inventory.records["time-button"].body==tool and h.branch==branch+1 and w.reset_count==reset+1)
 for id:String in world_rids:assert(g.foxes[id].get_rid()==world_rids[id])
 await frames(4);check_region("DUPLICATION_LAKE");await screenshot("02-cross-rewind-lake")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable cross-region rewind both directions, same actors and timer, exact clock, camera/stage/HUD, forced atomic rollback ",hz," shell=",shell_mode)
 quit()
