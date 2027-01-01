extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const CloneProfile=preload("res://mechanics/profile_clone_state_3d.gd")
const Lake=preload("res://world/lake_stage.gd")
var host:Node
var shell:=false
var builder:Node
var store:RefCounted
var witnessed:Dictionary={}
var path:=""
func _cleanup():
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func _write_forged(payload:Dictionary):
 var e:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(e,"",true,true));f.close()
func _ground(at:Vector3):
 w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);assert(w.player.is_on_floor())
func _travel():
 g.select_tool("wand");await frames(3);await _ground(w.lake.gate_point());assert(w.lake.near_gate());tap(KEY_E);await frames(hz);assert(w.player.is_on_floor())
func _wait_quiet():
 for i in 200:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func _fresh():
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_clones_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var i:=0
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false);b.capture()
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,w.player.global_position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.3);i+=1
 await frames(hz)
func _witness():
 var sw:Node=builder.staging_world;var rows:Dictionary={}
 for id:String in sw.lake.clones:
  var b:Node3D=sw.lake.clones[id]
  rows[id]={"row":CloneProfile._row(b),"rid":b.get_rid(),"model":b.girl.get_instance_id(),"native":b.collider.shape is CapsuleShape3D and b.get_parent()==sw and b.collision_layer==4}
 witnessed={"rows":rows,"serial":sw.lake.serial,"portal_serial":sw.lake.portal_serial,"region":builder.staging_game.camera_runtime.region(),"isolated":sw.get_world_3d()!=w.get_world_3d()}
func _assert_witness(payload:Dictionary)->bool:
 var data:Dictionary=payload.core.profile_clones
 assert(witnessed.isolated and witnessed.region==payload.core.region and witnessed.serial==int(payload.core.lake_serial) and witnessed.portal_serial==int(data.portal_serial) and witnessed.rows.keys()==data.order)
 for id:String in data.order:
  var r:Dictionary=witnessed.rows[id];var b:Node3D=w.lake.clones[id];var want:Dictionary=data.rows[id]
  assert(r.rid!=b.get_rid() and r.model!=b.girl.get_instance_id() and r.native)
  assert(CloneProfile.vec(r.row.position).distance_to(CloneProfile.vec(want.position))<.003 and CloneProfile.vec(r.row.velocity).distance_to(CloneProfile.vec(want.velocity))<.003 and r.row.rng==want.rng and r.row.action==want.action and r.row.ai==want.ai and r.row.region==want.region and r.row.color==want.color and absf(float(r.row.age)-float(want.age))<.0001 and absf(float(r.row.size)-float(want.size))<.001)
 return true
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_CLONES_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();await _travel();assert(w.lake.inside)
 # Actual deep-water collision and real independent native birth.
 var x:=610.
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
 await frames(hz);assert(w.lake.clones.has("LUNA_LAKE_COPY"))
 var b:Node3D=w.lake.clones["LUNA_LAKE_COPY"];var clone_rid:RID=b.get_rid();var player_rid:RID=w.player.get_rid()
 assert(clone_rid!=player_rid and b.girl!=w.girl)
 await _ground(Lake.ground_point(Vector2(530.,665.)))
 # Wait for the ordinary birthing trajectory to finish; disabling AI and
 # resizing afterwards uses the actual clone fields, not a fake spawn.
 for i in hz*12:
  if not w.lake.births.has(b.entity_id) and b.action!="BIRTH" and b.is_on_floor():break
  await frames(1)
 assert(not w.lake.births.has(b.entity_id) and b.action!="BIRTH" and b.is_on_floor())
 b.ai_enabled=false;b.resize(1.22);await frames(hz*2)
 assert(absf(b.body_size-1.22)<.015 and CloneProfile.calm(b) and w.lake.clones.size()==1)
 await screenshot("01-real-lake-clone-before-save")
 await _wait_quiet()
 path="user://luna_hybrid_profile_qa_clones_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(saved.core.profile_clones.order==[b.entity_id]);assert(_assert_witness(saved))
 var old_health:float=g.health;g.health=84.;await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path)
 var forged:Dictionary=newer.duplicate(true);var id:String=b.entity_id
 # Same valid logical clone and checksum, but overlapping the real player.
 forged.core.profile_clones.rows[id].position=forged.core.player.position.duplicate()
 forged.core.profile_clones.rows[id].region=forged.core.region
 assert(Profile.valid_payload(forged));_write_forged(forged)
 await _travel();assert(not w.lake.inside and g.camera_runtime.mode=="FOLLOW")
 var temporal:Dictionary=g.world_history.restore_core.capture()
 assert(not temporal.is_empty() and temporal.temporal_clones.state.order==[id])
 var recovered:Dictionary=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_witness(recovered))
 assert(w.player.get_rid()==player_rid and b.get_rid()==clone_rid and g.health==84. and not w.lake.inside)
 # A fresh actual scene loads the same logical clone with a new body and
 # then allows normal physics to step it in the real renderer.
 builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();await _travel()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,recovered),profile.last_rejection)
 var fresh:Node3D=w.lake.clones[id];assert(fresh.get_rid()!=clone_rid and fresh.girl!=w.girl and fresh.ai_enabled==false)
 await frames(hz/2);assert(fresh.is_on_floor() and absf(fresh.body_size-1.22)<.015 and g.health==old_health)
 await screenshot("02-real-restored-lake-clone")
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual Lake-born quiet clone profile, independent model/body, logical ID and AI/size/RNG, invalid geometry fallback, same live RIDs, real fresh scene ",hz," shell=",shell)
 quit()
