extends "res://qa/world_restore_door_route_3d.gd"
func _saved()->Dictionary:
 await _history_quiet();await frames(hz*2)
 var h:Node=g.world_history
 var past:Dictionary=h.checkpoint(.5)
 assert(past.state.core_restore_ready)
 return past
func _force_follow():
 if g.camera_runtime.mode=="LOCKED":
  var end:Dictionary=door.ends[0] if not door.ends.is_empty() else {}
  for px:Vector2 in [Vector2(900.,680.),Vector2(330.,680.),Vector2(800.,620.),Vector2(430.,665.)]:
   var safe:=Lake.ground_point(px)
   if (end.is_empty() or safe.distance_to(end.point)>door.REACH+.35) and safe.distance_to(w.lake.gate_point())>1.5 and w.stage.is_walkable(safe):
    await walk_to(safe);break
  assert(door.nearest().is_empty() and not w.lake.near_gate())
  g.select_tool("camera");await frames(3);tap(KEY_E);await frames(4)
  assert(g.camera_runtime.mode=="FOLLOW");g.select_tool("wand");await frames(3)
func _fault(past:Dictionary):
 var h:Node=g.world_history;var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(past) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.0001)
 h.restore_core=normal
func _deploy():
 var p:=Vector3.INF
 for rz in [-.9,-1.2,-1.4]:
  for x in [0.,.6,-.6,1.,-1.]:
   var q:Vector3=door._floor(w.stage,w.player.position+Vector3(x,0.,rz))
   if q.is_finite() and door._threshold(w.stage,q) and door._spaced("MEADOWS",q) and g.inventory._clear_line(q+Vector3.UP*.15):
    var hit:Dictionary=g.cursor_ray(w.camera.unproject_position(q),1|4)
    if not hit.is_empty() and hit.normal.y>.85 and (hit.position as Vector3).distance_to(q)<.06:p=q;break
  if p.is_finite():break
 assert(p.is_finite());move(w.camera.unproject_position(p));tap(KEY_E);await frames(3)
 assert(not door.root_row.is_empty())
func _enter(row:Dictionary,lake:bool):
 move(aim_door(row));tap(KEY_F);await frames(ceili(hz*2.1));assert(not door.busy() and w.lake.inside==lake)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DOOR_TOPOLOGY_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();await _travel();assert(w.lake.inside);await _travel();assert(not w.lake.inside)
 await walk_to(Stage.ground_point(Vector2(745,490)));g.select_tool("luna-door");await frames(4)
 var r:Dictionary=g.inventory.record("luna-door");var root_rid:RID=r.body.get_rid();var model:Node3D=r.model
 var h:Node=g.world_history
 var carried:=await _saved();assert(carried.state.core.artifacts["luna-door"].carried)
 await _deploy();await walk_to(door.root_row.point+Vector3.BACK*.68);g.select_tool("wand");await frames(3)
 await _edit(door.root_row,"DUPLICATION_LAKE")
 var root_art:Node3D=door.root_row.art;var hinge:Node3D=door.root_row.hinge
 var placed:=await _saved();assert(placed.state.core.temporal_doors.state.ends.is_empty())
 await shot("01-real-root-before-first-entry")
 await _enter(door.root_row,true);await _force_follow()
 var end:Dictionary=door.ends[0];var end_body:StaticBody3D=end.body;var end_rid:RID=end_body.get_rid()
 await walk_to(end.point+Vector3.BACK*.68);await _history_quiet()
 # Cannot use a mutable raw snapshot to erase the real threshold.
 assert(not h.restore_core.restore(placed.state.core) and h.restore_core.last_rejection in ["region_or_schema","temporal_door_topology"])
 await _fault(placed)
 assert(door.ends.size()==1 and door.ends[0].body==end_body and end_body.get_rid()==end_rid and door.root_row.art==root_art and model.get_parent()==hinge and r.body.get_rid()==root_rid)
 await frames(4);await _history_quiet()
 assert(h.restore_checkpoint(placed),h.last_restore_rejection)
 assert(not w.lake.inside and door.ends.is_empty() and r.body.get_rid()==root_rid and door.root_row.art==root_art and model.get_parent()==hinge and not is_instance_valid(end_body))
 await frames(4);await shot("02-rewound-before-real-end-birth")
 # Re-enter and preserve the new actual linked chain in a new branch.
 await _enter(door.root_row,true);await _force_follow()
 end=door.ends[0];end_body=end.body;end_rid=end_body.get_rid()
 await walk_to(end.point+Vector3.BACK*.68)
 var linked:=await _saved();assert(linked.state.core.temporal_doors.state.ends.size()==1)
 await shot("03-real-linked-chain-before-collapse")
 # X removes a real generated threshold. Return via ordinary gate,
 # then pick up the actual same physical root without creating a copy.
 tap(KEY_X);await frames(4);assert(door.ends.is_empty() and not is_instance_valid(end_body))
 await _travel();assert(not w.lake.inside)
 await walk_to(door.root_row.point+Vector3.BACK*.68);tap(KEY_X);await frames(4)
 assert(door.root_row.is_empty() and r.carried and r.body.get_rid()==root_rid and r.model==model and not is_instance_valid(root_art))
 await _history_quiet();await shot("04-real-root-in-hand-after-collapse")
 await _fault(linked)
 assert(not w.lake.inside and door.root_row.is_empty() and door.ends.is_empty() and r.carried and r.body.get_rid()==root_rid and r.model==model)
 await frames(4);await _history_quiet()
 assert(h.restore_checkpoint(linked),h.last_restore_rejection)
 assert(w.lake.inside and not r.carried and door.ends.size()==1 and r.body.get_rid()==root_rid and r.model==model and model.get_parent()==door.root_row.hinge and r.body.freeze and door.ends[0].body.get_rid()!=end_rid)
 await frames(4);await shot("05-reconstructed-real-hinge-and-threshold")
 end=door.ends[0];await _enter(end,false)
 assert(r.body.get_rid()==root_rid and door.ends.size()==1)
 await shot("06-restored-real-traversal")
 # Earlier before deployment is still in immutable history, but caller
 # must obtain a fresh current-branch selection.
 var age:float=h.now-float(carried.stamp)-.001
 assert(age>0. and age<60.)
 var prior:Dictionary=h.checkpoint(age);assert(prior.stamp==carried.stamp)
 var previous_art:Node3D=door.root_row.art;var previous_end:Node3D=door.ends[0].body
 await _history_quiet();await _fault(prior)
 assert(door.root_row.art==previous_art and door.ends[0].body==previous_end and model.get_parent()==door.root_row.hinge and not r.carried)
 await frames(4);await _history_quiet();assert(h.restore_checkpoint(prior),h.last_restore_rejection)
 assert(door.root_row.is_empty() and door.ends.is_empty() and r.carried and r.body.get_rid()==root_rid and r.model==model and not is_instance_valid(previous_art) and not is_instance_valid(previous_end))
 await frames(4);await shot("07-rewound-original-carried-door")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable real door topology, birth removal, collapse and pickup reconstruction, physical root identity, atomic fault rollback and restored traversal ",hz," shell=",shell_mode);quit()
