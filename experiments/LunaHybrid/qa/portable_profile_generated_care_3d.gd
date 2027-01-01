extends "res://qa/tamagotchi_runtime_3d.gd"
var copy_id:=""
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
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
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_generated_care_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;tama=g.tama_runtime;shell=tama.shell
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func _quiet():
 for i in 150:
  var core:RefCounted=g.world_history.restore_core;var data:Dictionary=core.capture(true)
  if not data.is_empty() and not core._validate(data,true).is_empty():return
  await frames(1)
 assert(false,"portable quiet state failed: "+g.world_history.restore_core.last_rejection)
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.capsule
 witness={"id":b.entity_id,"rid":b.get_rid(),"model":b.model.get_instance_id(),"hp":b.hp,"care":sg.tama_runtime.meters(b),"stored":b.stored,"hidden":not b.visible,"collision":b.collision_layer,"linked":sg.tama_runtime.pet()==b,"isolation":sg.world.get_world_3d()!=w.get_world_3d()}
func _editor_copy(b:RigidBody3D)->RigidBody3D:
 g.select_tool("wand");await frames(3)
 if not g.ordinary_hack_reachable(b):
  for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
   var near:Vector3=g.floor_point(b.global_position+dir*.87)
   if not near.is_finite() or not w.stage.is_walkable(near) or w.stage.in_water(near):continue
   w.player.position=near+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
   if g.ordinary_hack_reachable(b):break
 assert(g.ordinary_hack_reachable(b))
 w.girl.rotation.y=atan2(b.global_position.x-w.player.global_position.x,b.global_position.z-w.player.global_position.z)
 tap(KEY_E);await frames(ceili(hz*2.7));assert(ui.editor.visible and ui.editor.id==b.entity_id)
 var copy_button:Button
 for child:Node in ui.editor.get_children():
  if child is Button and child.tooltip_text=="Копировать":copy_button=child;break
 assert(is_instance_valid(copy_button) and not copy_button.disabled)
 var before:Array=g.foxes.keys().duplicate();await click(copy_button.get_global_rect().get_center());await frames(3)
 assert(g.foxes.size()==before.size()+1 and not ui.editor.visible)
 for id:String in g.foxes:
  if not before.has(id):return g.foxes[id]
 assert(false);return null
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_CARE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var fox:RigidBody3D=await _editor_copy(g.foxes.MEADOWS_FOX);copy_id=fox.entity_id;assert(fox.get_meta(&"profile_spawn_origin")=="hack_copy");var source_rid:RID=fox.get_rid();var source_model:int=fox.model.get_instance_id();var player_rid:RID=w.player.get_rid()
 fox.damage(53);fox.begin_recolor(Color("c673e9"),.72);await frames(ceili(hz*1.5))
 await capture(fox);await select_handheld();await open_handheld()
 assert(Profile.new().capture(g).is_empty())
 await care("treat");await care("wash");await care("play");await care("sleep")
 assert(fox.hp==57 and tama.meters(fox).is_equal_approx(Vector2(1.,.96)))
 await shot("01-actual-care-before-save")
 tap(KEY_ENTER);await frames(3);assert(not shell.visible and fox.stored)
 await _quiet()
 path="user://luna_hybrid_profile_qa_generated_care_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path)
 assert(witness.isolation and witness.linked and witness.id==fox.entity_id and witness.hp==57 and witness.rid!=source_rid and witness.model!=source_model and witness.care.is_equal_approx(Vector2(1.,.96)) and witness.stored and witness.hidden and witness.collision==0)
 # More care is real gameplay, so the newer valid primary differs. A
 # checksum-valid impossible meter or forged provenance must fall back.
 await open_handheld();await care("play");tap(KEY_ENTER);await frames(4);assert(tama.meters(fox).y==1.)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path);var forged:Dictionary=newer.duplicate(true);forged.core.extensions.tama.pets[copy_id].care[0]=1.7
 assert(Profile.valid_payload(forged));_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved) and witness.care.is_equal_approx(Vector2(1.,.96)) and tama.meters(fox).y==1. and g.capsule==fox and fox.get_rid()==source_rid and w.player.get_rid()==player_rid)
 forged=newer.duplicate(true);forged.core.extensions.tama.pets[copy_id].has_care=false;_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved))
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,recovered),profile.last_rejection)
 var restored:RigidBody3D=g.foxes[copy_id];assert(restored.get_meta(&"profile_spawn_origin")=="hack_copy");assert(restored.get_rid()!=source_rid and restored.hp==57 and restored.stored and g.capsule==restored and tama.meters(restored).is_equal_approx(Vector2(1.,.96)))
 await frames(5);await select_handheld();await open_handheld()
 assert(is_equal_approx(shell._health,.57) and tama.preview_source_id==restored.entity_id and tama.preview_mesh_count>0)
 await shot("02-real-restored-care-and-pet")
 await care("treat");assert(restored.hp==67 and tama.meters(restored).is_equal_approx(Vector2(1.,.96)))
 await shot("03-real-resumed-care")
 tap(KEY_ENTER);await frames(3);await release(restored)
 assert(not restored.stored and g.capsule==null and restored.hp==67 and restored.get_meta(tama.CARED_META,false))
 for b:RigidBody3D in g.foxes.values():
  if b!=restored:assert(tama.meters(b).is_equal_approx(Vector2(.55,.66)))
 await shot("04-real-restored-pet-released")
 _cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual captured generated pet care, native independent staged body, exact health/energy/mood, forged meter fallback, fresh actual care and release ",hz," shell=",shell_mode)
 quit()
