extends "res://qa/portable_profile_door_3d.gd"
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
func _history_quiet():
 var core:RefCounted=g.world_history.restore_core
 for i in hz*5:
  var raw:Dictionary=core.capture()
  if not raw.is_empty() and not core._validate(raw).is_empty():return
  await frames(1)
 assert(false,core.last_rejection)
func _edit(row:Dictionary,address:String):
 var point:=aim_door(row);move(point)
 w.girl.rotation.y=atan2(row.body.global_position.x-w.player.global_position.x,row.body.global_position.z-w.player.global_position.z)
 tap(KEY_E);await frames(ceili(hz*1.3));assert(g.hud.editor.visible and g.hud.editor.id==row.id)
 assert(door.commit(row.id,{"TARGET_LOCATION":address}));await frames(4)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DOOR_HISTORY_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();await _travel();assert(w.lake.inside);await _travel();assert(not w.lake.inside)
 await walk_to(Stage.ground_point(Vector2(745,490)));g.select_tool("luna-door");await frames(3)
 var record:Dictionary=g.inventory.record("luna-door");var root_rid:RID=record.body.get_rid();var model:Node3D=record.model
 var p:=Vector3.INF
 for rz in [-.9,-1.2,-1.4]:
  for x in [0.,.6,-.6,1.,-1.]:
   var q:Vector3=door._floor(w.stage,w.player.position+Vector3(x,0.,rz))
   if q.is_finite() and door._threshold(w.stage,q) and door._spaced("MEADOWS",q) and g.inventory._clear_line(q+Vector3.UP*.15):
    var hit:Dictionary=g.cursor_ray(w.camera.unproject_position(q),1|4)
    if not hit.is_empty() and hit.normal.y>.85 and (hit.position as Vector3).distance_to(q)<.06:p=q;break
  if p.is_finite():break
 assert(p.is_finite());move(w.camera.unproject_position(p));tap(KEY_E);await frames(3);assert(not door.root_row.is_empty() and record.body.freeze)
 await walk_to(door.root_row.point+Vector3.BACK*.68);g.select_tool("wand");await frames(3)
 await _edit(door.root_row,"DUPLICATION_LAKE")
 move(aim_door(door.root_row));tap(KEY_F);await frames(ceili(hz*2.0));assert(not door.busy() and w.lake.inside and door.ends.size()==1)
 var end:Dictionary=door.ends[0];var end_rid:RID=end.body.get_rid();var hinge:Node3D=door.root_row.hinge
 if g.camera_runtime.mode=="LOCKED":
  for px:Vector2 in [Vector2(900.,680.),Vector2(330.,680.),Vector2(800.,620.),Vector2(430.,665.)]:
   var safe:=Lake.ground_point(px)
   if safe.distance_to(end.point)>door.REACH+.35 and safe.distance_to(w.lake.gate_point())>1.5 and w.stage.is_walkable(safe):
    await walk_to(safe);break
  assert(door.nearest().is_empty() and not w.lake.near_gate())
  g.select_tool("camera");await frames(3);tap(KEY_E);await frames(4)
  assert(g.camera_runtime.mode=="FOLLOW",str([g.active_tool,g.camera_runtime.mode,w.player.position,door.nearest()]))
  g.select_tool("wand");await frames(3)
 await walk_to(end.point+Vector3.BACK*.68)
 await _history_quiet();await frames(hz*2)
 var h:Node=g.world_history;var past:Dictionary=h.checkpoint(.5)
 assert(past.state.core_restore_ready and past.state.core.temporal_doors.state.ends[0].target=="MEADOWS")
 await shot("01-real-closed-route-before")
 await _edit(end,"DUPLICATION_LAKE")
 assert(end.target=="DUPLICATION_LAKE");await _history_quiet()
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 assert(not h.restore_core.restore(past.state.core) and h.restore_core.last_rejection=="temporal_door_topology")
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(past) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(end.target=="DUPLICATION_LAKE" and record.body.get_rid()==root_rid and end.body.get_rid()==end_rid and h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001)
 h.restore_core=normal;await frames(4);await _history_quiet()
 assert(h.restore_checkpoint(past),h.last_restore_rejection)
 assert(door.ends.size()==1 and end.target=="MEADOWS" and door.root_row.target=="DUPLICATION_LAKE" and record.body.get_rid()==root_rid and end.body.get_rid()==end_rid and record.model==model and model.get_parent()==hinge and record.body.freeze)
 await frames(4);await shot("02-restored-actual-closed-route")
 move(aim_door(end));tap(KEY_F);await frames(ceili(hz*2.1));assert(not door.busy() and not w.lake.inside and door.ends.size()==1 and record.body.get_rid()==root_rid)
 await shot("03-real-restored-return-through-door")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable same-topology real door route, native root/hinge/end RIDs retained, rollback, restored F traversal ",hz," shell=",shell_mode);quit()
