extends "res://qa/world_restore_structural_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const Lake=preload("res://world/lake_stage.gd")
var builder:Node
var store:RefCounted
var host:Node
var shell:=false
var witnessed:Dictionary={}
var path:=""

func _cleanup():
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func _write_forged(payload:Dictionary):
 var e:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(e,"",true,true));f.close()
func _witness():
 var sw:Node=builder.staging_world;var sg:Node=builder.staging_game;var bodies:Dictionary={}
 for id:String in sg.foxes:
  var b:RigidBody3D=sg.foxes[id]
  bodies[id]={"rid":b.get_rid(),"species":b.species,"position":b.global_position,"hp":b.hp,"size":b.size_current,"speed":b.get_parameter("speed"),"paint":b.paint_color.to_html(),"hue":b.remote_hue,"printed":bool(b.get_meta(&"catalog_printed",false)),"collision":b.collision_layer,"components":b.record.get_components(),"care":sg.tama_runtime.meters(b)}
 witnessed={"bodies":bodies,"order":sg.foxes.keys(),"known":sg.catalog.known.duplicate(true),"last":sg.catalog.last_id,"serial":sg.serial,"region":sg.camera_runtime.region(),"isolated":sw.get_world_3d()!=w.get_world_3d()}
func _assert_witness(payload:Dictionary)->bool:
 assert(witnessed.isolated and witnessed.region==payload.core.region and witnessed.order==payload.core.fauna_order and witnessed.last==payload.core.catalog_last_id and witnessed.serial==int(payload.core.serial))
 assert(Store._canonical(witnessed.known)==Store._canonical(payload.core.extensions.catalog))
 for id:String in payload.core.fauna:
  var row:Dictionary=payload.core.fauna[id];var b:Dictionary=witnessed.bodies[id];var original:RigidBody3D=g.foxes[id]
  assert(b.rid!=original.get_rid() and b.species==row.species and b.hp==int(row.hp) and b.paint==row.color and absf(float(b.hue)-float(row.hue))<.001 and absf(float(b.speed)-float(row.parameters.speed))<.001)
  assert(b.position.distance_to(g.world_history.restore_core.read_vec(row.position))<.004 and absf(float(b.size)-float(row.size))<.001 and b.printed==row.catalog_printed and b.collision==4 and Store._canonical(b.components)==Store._canonical(row.components),str([id,b,row]))
  assert(b.care.is_equal_approx(Vector2(.55,.66)))
 return true
func _ground(at:Vector3):
 w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);assert(w.player.is_on_floor())
func _travel():
 g.select_tool("wand");await frames(3);await _ground(w.lake.gate_point());assert(w.lake.near_gate());tap(KEY_E);await frames(hz);assert(w.player.is_on_floor())
func _wait_quiet():
 for i in 150:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func _print(kind:String,palette:int)->RigidBody3D:
 await open_catalog();await choose(kind)
 panel._size_slider.value=.9;panel._speed_slider.value=0.;panel._palette.value=palette
 await print_selected();var body:RigidBody3D=g.foxes.get(g.catalog.last_id)
 assert(is_instance_valid(body) and body.species==kind and bool(body.get_meta(&"catalog_printed",false)) and body.record.get_components().is_empty() and body.remote_hue>=0.)
 body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false)
 await frames(hz);return body

func _replace_with_saved(payload:Dictionary,expected_rids:Dictionary,label:String):
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3)
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_catalog_fresh_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;panel=g.catalog.panel
 if payload.core.region=="DUPLICATION_LAKE":await _travel()
 await _wait_quiet()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,payload),profile.last_rejection)
 for id:String in payload.core.fauna:
  var state:Dictionary=payload.core.fauna[id];var body:RigidBody3D=g.foxes[id]
  assert(body.get_rid()!=expected_rids[id] and body.paint_color.to_html()==state.color and body.hp==int(state.hp) and body.global_position.distance_to(g.world_history.restore_core.read_vec(state.position))<.004)
 # The independently restored game now actually runs and draws its
 # own reconstructed actors and world HUD, not the pre-restore frame.
 await frames(5);await shot(label)

func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_CATALOG_PROOF")
 shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_catalog_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;panel=g.catalog.panel
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false);b.capture();await frames(2)
  var at:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.3
  at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);assert(b.release_at(at));i+=1
 await frames(hz)
 assert(g.catalog.known.has("fox") and g.catalog.known.has("turtle"))
 var a:RigidBody3D=await _print("fox",4);a.damage(13);await frames(hz/2)
 var a_id:String=a.entity_id;var a_rid:RID=a.get_rid()
 await shot("01-real-meadow-print")
 await _travel();assert(w.lake.inside)
 await _ground(Lake.ground_point(Vector2(540.,665.)))
 var b:RigidBody3D=await _print("turtle",7);b.damage(7);await frames(hz)
 var b_id:String=b.entity_id;var b_rid:RID=b.get_rid();var player_rid:RID=w.player.get_rid();var serial:int=g.serial
 assert(a.global_position.x<20. and b.global_position.x>20. and a_id!=b_id and a_rid!=b_rid and w.lake.clones.is_empty())
 assert(g.catalog.last_id==b_id)
 await shot("02-real-lake-print")
 path="user://luna_hybrid_profile_qa_catalog_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(saved.core.fauna.size()==5 and saved.core.fauna[a_id].hp==87 and saved.core.fauna[b_id].hp==93)
 assert(_assert_witness(saved))
 assert(a.get_rid()==a_rid and b.get_rid()==b_rid and w.player.get_rid()==player_rid and g.serial==serial and w.lake.inside)
 # A new valid primary retains the earlier real disk save as backup.
 g.health=73.;await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path);assert(_assert_witness(newer))
 # No native identity is accepted from a file, and no invented/out of
 # range serial can create a creature merely by sharing its body schema.
 var forged:Dictionary=newer.duplicate(true);var fake_id:="MEADOWS_FOX_2147483647"
 forged.core.fauna[fake_id]=forged.core.fauna[a_id];forged.core.fauna.erase(a_id)
 forged.core.fauna_order[forged.core.fauna_order.find(a_id)]=fake_id
 forged.core.extensions.tama.pets[fake_id]=forged.core.extensions.tama.pets[a_id];forged.core.extensions.tama.pets.erase(a_id)
 assert(Profile.valid_payload(forged));_write_forged(forged)
 await _travel();assert(not w.lake.inside)
 witnessed.clear();var recovered:Dictionary=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_witness(recovered))
 assert(not w.lake.inside and w.player.get_rid()==player_rid and a.get_rid()==a_rid and b.get_rid()==b_rid and g.serial==serial and g.health==73. and not g.foxes.has(fake_id))
 # Catalog discovery is validated independently too. Unknown forms in a
 # correctly hashed disk envelope cannot become an available fiction.
 forged=saved.duplicate(true);forged.core.extensions.catalog["unknown_form"]=true
 assert(Profile.valid_payload(forged));_write_forged(forged)
 recovered=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_witness(recovered))
 # Save the same real cross-region population from the Meadow. Both
 # regions are reconstructed; the native witness now renders the fox.
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var from_meadow:Dictionary=store.read(Profile.valid_payload,path)
 assert(from_meadow.core.region=="MEADOWS");assert(_assert_witness(from_meadow))
 # A normal future print uses the preserved serial, no duplicate id or
 # free modules. Structural scope remains ordinary no-module catalog.
 await _ground(Stage.ground_point(Vector2(810.,420.)))
 var c:RigidBody3D=await _print("fox",2)
 assert(c.entity_id!=a_id and c.entity_id!=b_id and g.serial==serial+1)
 await shot("03-live-meadow-after-lake-load")
 # Native visual proof: load the validated portable data into independently
 # created actual playable scenes, let rendering and physics settle.
 var old_rids:Dictionary={}
 for id:String in from_meadow.core.fauna:old_rids[id]=g.foxes[id].get_rid()
 await _replace_with_saved(saved,old_rids,"04-restored-lake-actual-native")
 await _replace_with_saved(from_meadow,old_rids,"05-restored-meadow-actual-native")
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual Catalog prints in both worlds, portable isolated real body reconstruction, serial/known/care preserved, forged logical id fallback and unchanged live RIDs ",hz," shell=",shell)
 builder.queue_free();quit()
