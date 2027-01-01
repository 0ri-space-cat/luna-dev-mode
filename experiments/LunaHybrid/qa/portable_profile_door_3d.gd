extends "res://qa/address_door_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const DoorProfile=preload("res://mechanics/profile_door_state_3d.gd")
var host:Node
var shell_mode:=false
var builder:Node
var store:RefCounted
var witness:Dictionary={}
var path:=""
func _cleanup():
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func _forged(payload:Dictionary):
 var e:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(e,"",true,true));f.close()
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_door_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;door=g.door_runtime
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func _travel():
 await walk_to(w.lake.gate_point());tap(KEY_E);await frames(hz/2)
func _witness():
 var sg:Node=builder.staging_game;var sd:Node=sg.door_runtime;var r:Dictionary=sg.inventory.records.get("luna-door",{})
 witness={"profile":DoorProfile.capture(sd),"isolation":sg.world.get_world_3d()!=w.get_world_3d(),"root_rid":r.body.get_rid() if not r.is_empty() else RID(),"model":r.model.get_instance_id() if not r.is_empty() else -1,"ends":sd.ends.size(),"end_rid":sd.ends[0].body.get_rid() if not sd.ends.is_empty() else RID(),"lake":sg.world.lake.inside,"anchored":not sd.root_row.is_empty() and r.body.freeze and r.body.collision_layer==4 and sd.root_row.hinge==r.model.get_parent() and not sd.root_row.closed_collider.disabled}
func _quiet():
 for i in 150:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_DOOR_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 await _travel();assert(w.lake.inside and door.known.has("DUPLICATION_LAKE"));await _travel();assert(not w.lake.inside)
 await walk_to(Stage.ground_point(Vector2(745,490)));g.select_tool("luna-door");await frames(3)
 var record:Dictionary=g.inventory.record("luna-door");var root_rid:RID=record.body.get_rid();var model_id:int=record.model.get_instance_id()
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
 var point:=aim_door(door.root_row);move(point);w.girl.rotation.y=atan2(door.root_row.body.global_position.x-w.player.global_position.x,door.root_row.body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
 assert(g.hud.editor.visible and g.hud.editor.id==door.ROOT and door.commit(door.ROOT,{"TARGET_LOCATION":"DUPLICATION_LAKE"}))
 await frames(5);await shot("01-real-root-destination-before-save")
 await _quiet();path="user://luna_hybrid_profile_qa_door_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var single:Dictionary=store.read(Profile.valid_payload,path);assert(witness.isolation and witness.anchored and witness.root_rid!=root_rid and witness.model!=model_id and witness.ends==0 and witness.profile.target=="DUPLICATION_LAKE")
 move(point);tap(KEY_F);await frames(3);assert(door.busy() and Profile.new().capture(g).is_empty())
 await frames(ceili(hz*2.0));assert(not door.busy() and w.lake.inside and door.ends.size()==1)
 await frames(5);var end_rid:RID=door.ends[0].body.get_rid();await shot("02-real-lake-threshold-before-save")
 await _quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var linked:Dictionary=store.read(Profile.valid_payload,path);assert(witness.isolation and witness.anchored and witness.lake and witness.ends==1 and witness.end_rid!=end_rid and witness.root_rid!=root_rid)
 var forged:Dictionary=linked.duplicate(true);forged.core.profile_door.ends[0].id="LUNA_TEMP_DOOR_7";_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(single))
 forged=linked.duplicate(true);forged.core.profile_door.ends[0].point=[1000.,0.,0.];_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(single) and door.ends[0].body.get_rid()==end_rid and record.body.get_rid()==root_rid)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();await _travel();assert(w.lake.inside)
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,linked),profile.last_rejection)
 assert(door.ends.size()==1 and door.ends[0].body.get_rid()!=end_rid and door.root_row.body.get_rid()!=root_rid and door.root_row.body.freeze and door.root_row.target=="DUPLICATION_LAKE")
 await frames(5);await shot("03-real-fresh-lake-threshold")
 move(aim_door(door.ends[0]));tap(KEY_F);await frames(ceili(hz*2.1));assert(not door.busy() and not w.lake.inside and door.ends.size()==1)
 await shot("04-real-restored-return-through-door")
 var restored_rid:RID=door.root_row.body.get_rid();var restored_model:int=g.inventory.records["luna-door"].model.get_instance_id()
 tap(KEY_X);await frames(3);assert(door.ends.is_empty() and not door.root_row.is_empty());tap(KEY_X);await frames(3)
 assert(door.root_row.is_empty() and g.inventory.carried("luna-door") and g.inventory.records["luna-door"].body.get_rid()==restored_rid and g.held_mesh.get_instance_id()==restored_model and door.target=="DUPLICATION_LAKE")
 await frames(5);await shot("05-real-restored-root-retrieved")
 await _quiet();builder=StageBuilder.new();root.add_child(builder);store=Store.new()
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var carried:Dictionary=store.read(Profile.valid_payload,path);assert(carried.core.profile_door.root.is_empty() and carried.core.profile_door.ends.is_empty() and carried.core.profile_door.target=="DUPLICATION_LAKE" and carried.core.profile_door.known.has("DUPLICATION_LAKE"))
 builder.queue_free();_cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual deployed root and live linked Lake threshold, isolated disk stage, malformed ID/ground fallback, fresh physical return, collapse and retained address ",hz," shell=",shell_mode)
 quit()
