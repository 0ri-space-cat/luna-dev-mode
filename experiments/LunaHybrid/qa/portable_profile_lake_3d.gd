extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const CameraProfile=preload("res://shell/profile_camera_3d.gd")
const Lake=preload("res://world/lake_stage.gd")
var staged:Dictionary={}
var host:Node
var builder:Node
var store:RefCounted
var shell:=false
var path:=""
var meadow_path:=""

func _cleanup_file(file:String):
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
func _write_forged(file:String,payload:Dictionary):
 var data:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(file,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(data,"",true,true));f.close()
func _witness():
 var sw:Node=builder.staging_world;var sg:Node=builder.staging_game
 staged={"region":sg.camera_runtime.region(),"camera":CameraProfile.capture(sg),"transform":sw.camera.global_transform,"size":sw.camera.size,"rid":sw.player.get_rid(),"isolated":sw.get_world_3d()!=w.get_world_3d(),"position":sw.player.global_position,"hp":sg.health,"stage":sw.stage==sw.lake.cave,"hud":sg.hud.utility_artifacts.camera_locked}
func _matches(payload:Dictionary,expected_transform:Transform3D,expected_size:float)->bool:
 if staged.is_empty() or not staged.isolated or staged.rid==w.player.get_rid() or staged.region!=payload.core.region or staged.stage!=(payload.core.region=="DUPLICATION_LAKE") or staged.hp!=payload.core.player.health or staged.hud!=(payload.camera.mode=="LOCKED"):return false
 if staged.position.distance_to(g.world_history.restore_core.read_vec(payload.core.player.position))>.004:return false
 if staged.camera.mode!=payload.camera.mode or absf(float(staged.camera.view_ratio)-float(payload.camera.view_ratio))>.0001:return false
 if payload.camera.mode=="LOCKED":return staged.transform.is_equal_approx(expected_transform) and absf(float(staged.size)-expected_size)<.001 and Vector2(float(staged.camera.offset[0]),float(staged.camera.offset[1])).distance_to(Vector2(float(payload.camera.offset[0]),float(payload.camera.offset[1])))<.001
 return true
func _go_to(at:Vector3):
 w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
 assert(w.player.is_on_floor())
func _travel():
 g.select_tool("wand");await frames(3)
 await _go_to(w.lake.gate_point());assert(w.lake.near_gate())
 tap(KEY_E);await frames(hz)
 assert(w.player.is_on_floor())
func _camera():
 g.select_tool("camera");await frames(3);assert(g.active_tool=="camera" and g.tool_is_carried("camera"))
func _wait_quiet():
 for i in range(120):
  var raw:Dictionary=g.world_history.restore_core.capture(true)
  if not raw.is_empty() and not g.world_history.restore_core._validate(raw,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet checkpoint did not settle: "+g.world_history.restore_core.last_rejection)

func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_LAKE_PROOF")
 shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_lake_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
  root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 await _go_to(Stage.ground_point(Vector2(640.,455.)))
 var i:=0
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,w.player.global_position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.25)
  i+=1
 builder=StageBuilder.new();root.add_child(builder);store=Store.new()
 builder.staging_restored.connect(_witness)
 path="user://luna_hybrid_profile_qa_lake_%s_%s.json"%["shell" if shell else "world",hz]
 meadow_path=path.trim_suffix(".json")+"_meadow.json"
 _cleanup_file(path);_cleanup_file(meadow_path)
 var rid:RID=w.player.get_rid();var live_world:World3D=w.get_world_3d();var cam:Node=g.camera_runtime;var core:RefCounted=g.world_history.restore_core
 # Actual camera input and custom close framing on the meadow. History is
 # still forbidden for a locked camera; only the disk adapter can capture.
 await _camera();tap(KEY_2);await frames(hz*2);tap(KEY_E);await frames(4)
 assert(cam.mode=="LOCKED" and absf(w.camera.size-Stage.HEIGHT*.72)<.01 and core.capture().is_empty())
 assert(not core.restore(core.capture(true),true) and core.last_rejection=="profile_camera_not_staging")
 var meadow_lock:Transform3D=w.camera.global_transform;var meadow_size:float=w.camera.size
 await screenshot("01-meadow-custom-lock")
 await _wait_quiet();assert(await builder.validate_and_save(g,store,meadow_path),builder.last_rejection)
 var meadow:Dictionary=store.read(Profile.valid_payload,meadow_path)
 assert(_matches(meadow,meadow_lock,meadow_size) and cam.lock_transform.is_equal_approx(meadow_lock) and w.player.get_rid()==rid)
 # A tracked subject (even with LOCKED) is deliberately not yet a
 # portable camera target. No silent loss of that observation binding.
 assert(cam.configure("LOCKED","MEADOWS_FOX"));assert(Profile.new().capture(g).is_empty());assert(cam.configure("LOCKED",""))
 tap(KEY_E);await frames(4);assert(cam.mode=="FOLLOW")
 tap(KEY_1);await frames(hz)
 # Native gate arrival sets the authentic static cave opening shot.
 await _travel();assert(w.lake.inside and cam.mode=="LOCKED" and core.capture().is_empty() and w.lake.clones.is_empty())
 g.health=83.
 var lake_lock:Transform3D=w.camera.global_transform;var lake_size:float=w.camera.size
 var live:Vector3=w.player.global_position;var cave:Node3D=w.stage
 await screenshot("02-lake-authored-lock")
 await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var raw:Dictionary=store.read(Profile.valid_payload,path)
 assert(raw.core.region=="DUPLICATION_LAKE" and raw.camera.mode=="LOCKED" and _matches(raw,lake_lock,lake_size))
 assert(w.player.get_rid()==rid and w.stage==cave and w.player.global_position.distance_to(live)<.04 and g.health==83. and cam.lock_transform.is_equal_approx(lake_lock))
 # Unlock by actual E after approaching a dry spot away from the gate,
 # preserve a player-follow camera at the new close zoom, then lock it.
 await _go_to(Lake.ground_point(Vector2(420.,665.)))
 assert(not w.lake.near_gate() and not w.stage.in_water(w.player.position))
 await _camera();tap(KEY_E);await frames(hz*2);assert(cam.mode=="FOLLOW")
 tap(KEY_2);await frames(hz*2)
 g.health=76.;await _wait_quiet()
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var follow:Dictionary=store.read(Profile.valid_payload,path)
 assert(follow.camera.mode=="FOLLOW" and absf(float(follow.camera.view_ratio)-.72)<.0001 and _matches(follow,Transform3D.IDENTITY,0.))
 await screenshot("03-lake-follow-close")
 tap(KEY_E);await frames(5);assert(cam.mode=="LOCKED")
 var custom:Transform3D=w.camera.global_transform;var close_size:float=w.camera.size
 assert(not custom.is_equal_approx(lake_lock) and absf(close_size-Stage.HEIGHT*.72)<.01)
 g.health=69.;await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var close:Dictionary=store.read(Profile.valid_payload,path)
 assert(_matches(close,custom,close_size) and close.camera.mode=="LOCKED")
 await screenshot("04-lake-custom-lock")
 # A Lake save can be verified while the live player is back in a wholly
 # different region; its position, native RID, clock, camera stay live.
 await _travel();assert(not w.lake.inside and cam.mode=="FOLLOW")
 var before:Vector3=w.player.global_position;var before_health:float=g.health
 staged.clear();var restored:Dictionary=await builder.validate_disk(g,store,path)
 assert(not restored.is_empty() and _matches(restored,custom,close_size) and w.player.get_rid()==rid and w.get_world_3d()==live_world and not w.lake.inside and cam.mode=="FOLLOW" and w.player.global_position.distance_to(before)<.04 and g.health==before_health)
 # Even a correct checksum cannot authorize invalid camera offsets.
 var forged:Dictionary=close.duplicate(true);forged.camera.offset=[9000.,0.]
 assert(not Profile.valid_payload(forged));_write_forged(path,forged)
 staged.clear();restored=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and restored.camera.mode=="FOLLOW" and restored.core.player.health==76. and _matches(restored,Transform3D.IDENTITY,0.))
 # Reverse case: restore the true saved Meadow scene while live Lake is
 # different, and continue reading schema-1 pre-camera records.
 await _travel();assert(w.lake.inside)
 staged.clear();restored=await builder.validate_disk(g,store,meadow_path)
 assert(_matches(restored,meadow_lock,meadow_size) and w.lake.inside and w.player.get_rid()==rid)
 var old:Dictionary=meadow.duplicate(true);old.erase("camera");assert(Profile.valid_payload(old));_write_forged(meadow_path,old)
 staged.clear();restored=await builder.validate_disk(g,store,meadow_path)
 assert(not restored.is_empty() and not restored.has("camera") and staged.region=="MEADOWS" and staged.camera.mode=="FOLLOW" and w.lake.inside and w.player.get_rid()==rid)
 await screenshot("05-live-lake-after-other-region-restore")
 _cleanup_file(path);_cleanup_file(meadow_path)
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual gate-backed portable Meadow/Lake camera profile, locked frame exact, follow zoom, legacy read and invalid-camera backup; source identity and strict history unchanged ",hz," shell=",shell)
 builder.queue_free();quit()
