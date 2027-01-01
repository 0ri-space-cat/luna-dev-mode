extends "res://qa/world_restore_door_topology_3d.gd"
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DOOR_LAZY_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();await _travel();assert(w.lake.inside);await _travel();assert(not w.lake.inside)
 await walk_to(Stage.ground_point(Vector2(745,490)))
 var h:Node=g.world_history
 assert(not g.inventory.records.has("luna-door"))
 var before_materialization:=await _saved()
 assert(not before_materialization.state.core.artifacts.has("luna-door"))
 g.select_tool("luna-door");await frames(4)
 var r:Dictionary=g.inventory.record("luna-door");var root_rid:RID=r.body.get_rid();var model:Node3D=r.model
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
 # Deploy this same root again. Rewind to an earlier native-less history:
 # the logical inventory already owned the door; the exact physical root
 # is kept only as an invisible carried cache, not left in the world.
 await _deploy();await walk_to(door.root_row.point+Vector3.BACK*.68)
 await _history_quiet()
 var deployed_art:Node3D=door.root_row.art
 var old_age:float=h.now-float(before_materialization.stamp)-.001
 assert(old_age>0. and old_age<60.)
 var older:Dictionary=h.checkpoint(old_age)
 assert(older.stamp==before_materialization.stamp and not older.state.core.artifacts.has("luna-door"))
 await _fault(older)
 assert(door.root_row.art==deployed_art and not r.carried and model.get_parent()==door.root_row.hinge and r.body.get_rid()==root_rid)
 await frames(4);await _history_quiet()
 assert(h.restore_checkpoint(older),h.last_restore_rejection)
 assert(door.root_row.is_empty() and door.ends.is_empty() and r.carried and r.body.get_rid()==root_rid and r.model==model and not is_instance_valid(deployed_art))
 assert(r.body.freeze and r.body.collision_layer==0 and r.body.collision_mask==0 and not r.body.visible and not model.visible and model.get_parent()==r.body)
 assert(g.active_tool!="luna-door" and g.inventory.carried("luna-door"))
 await frames(4);await shot("08-real-hidden-cache-no-world-door")
 g.select_tool("luna-door");await frames(4)
 assert(g.held_mesh==model and r.body.get_rid()==root_rid)
 await shot("09-real-original-door-equipped-again")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable native-less logical inventory, exact hidden root cache, topology and rollback ",hz," shell=",shell_mode);quit()
