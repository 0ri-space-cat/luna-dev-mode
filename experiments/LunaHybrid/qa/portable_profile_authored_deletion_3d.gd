extends "res://qa/portable_profile_clones_3d.gd"
## The actual editor Delete of ordinary authored fauna is irreversible
## in game and gets a narrowly scoped logical tombstone. No missing row
## alone can erase a previously authored entity in a portable scene.
var registry:Dictionary={}
func _witness_deletion():
 var sw:Node=builder.staging_world;var sg:Node=builder.staging_game;var bodies:Dictionary={}
 for id:String in sg.foxes:
  var b:RigidBody3D=sg.foxes[id];bodies[id]={"rid":b.get_rid(),"species":b.species,"position":b.global_position,"physical":b.collision_layer==4 and b.model.visible}
 registry={"bodies":bodies,"order":sg.foxes.keys(),"deleted":sg.profile_deleted_authored.duplicate(true),"authored":sg.profile_authored_fauna.duplicate(true),"isolated":sw.get_world_3d()!=w.get_world_3d(),"root_rid":sw.player.get_rid()}
func _assert_deletion(payload:Dictionary)->bool:
 var raw:Dictionary=payload.core
 assert(registry.isolated and registry.root_rid!=w.player.get_rid() and registry.order==raw.fauna_order and Store._canonical(registry.deleted)==Store._canonical(raw.deleted_authored))
 for id:String in raw.deleted_authored:assert(not registry.bodies.has(id) and registry.authored.has(id))
 for id:String in raw.fauna_order:
  var r:Dictionary=registry.bodies[id];var want:Dictionary=raw.fauna[id]
  assert(r.physical and r.species==want.species and r.position.distance_to(g.world_history.restore_core.read_vec(want.position))<.004)
  if g.foxes.has(id):assert(r.rid!=g.foxes[id].get_rid())
 return true
func _editor_delete(id:String):
 var b:RigidBody3D=g.foxes[id];g.select_tool("wand");await frames(3)
 if not g.ordinary_hack_reachable(b):
  for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
   var near:Vector3=g.floor_point(b.global_position+dir*.87)
   if not near.is_finite() or not w.stage.is_walkable(near) or w.stage.in_water(near):continue
   await _ground(near)
   if g.ordinary_hack_reachable(b):break
 assert(g.ordinary_hack_reachable(b));face(b.global_position-w.player.global_position);motion(target(b));await frames(3)
 tap(KEY_E);await frames(ceili(hz*2.7));assert(ui.editor.visible and ui.editor.id==id)
 var erase:Button
 for child:Node in ui.editor.get_children():
  if child is Button and child.tooltip_text=="Удалить":erase=child;break
 assert(is_instance_valid(erase) and not erase.disabled)
 click(erase.get_global_rect().get_center());await frames(4)
 assert(not g.foxes.has(id) and not is_instance_valid(b) and not ui.editor.visible)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_AUTHORED_DELETION_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var fox_id:="MEADOWS_FOX";var turtle_id:="";var axo_id:=""
 for id:String in g.foxes:
  if g.foxes[id].species=="turtle":turtle_id=id
  elif g.foxes[id].species=="axolotl":axo_id=id
 assert(not turtle_id.is_empty() and not axo_id.is_empty() and g.profile_authored_ordinary.has(fox_id) and g.profile_authored_ordinary.has(turtle_id) and not g.profile_authored_ordinary.has(axo_id),str([g.profile_authored_fauna,g.profile_authored_ordinary]))
 var live_rid:RID=w.player.get_rid();var original_serial:int=g.serial
 await _wait_quiet();var history_before:Dictionary=g.world_history.restore_core.capture();assert(not history_before.is_empty())
 await _editor_delete(fox_id);assert(g.profile_deleted_authored=={fox_id:"fox"})
 # The old temporal checkpoint still cannot reconstruct an authored actor.
 assert(not g.world_history.restore_core.restore(history_before) and not g.foxes.has(fox_id))
 await _wait_quiet();await screenshot("01-real-authored-fox-deleted")
 path="user://luna_hybrid_profile_qa_authored_delete_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness_deletion)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(saved.core.deleted_authored=={fox_id:"fox"} and saved.core.fauna.size()==2);assert(_assert_deletion(saved))
 await _editor_delete(turtle_id);assert(g.profile_deleted_authored.size()==2);await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path);assert(newer.core.fauna.size()==1);assert(_assert_deletion(newer));await screenshot("02-actual-second-authored-deletion")
 # Missing body without its true tombstone does not authorize a deletion.
 var forged:Dictionary=newer.duplicate(true);forged.core.deleted_authored.erase(turtle_id);assert(Profile.valid_payload(forged));_write_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_deletion(recovered))
 assert(w.player.get_rid()==live_rid and not g.foxes.has(fox_id) and not g.foxes.has(turtle_id) and g.foxes.has(axo_id) and g.serial==original_serial)
 # The seeded special-module creature is not silently discarded even by
 # a checksum-valid invented authored tombstone and matching empty row.
 forged=saved.duplicate(true);forged.core.fauna.erase(axo_id);forged.core.fauna_order.erase(axo_id);forged.core.extensions.tama.pets.erase(axo_id);forged.core.deleted_authored[axo_id]="axolotl";_write_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_deletion(recovered))
 builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,recovered),profile.last_rejection)
 assert(not g.foxes.has(fox_id) and g.foxes.has(turtle_id) and g.foxes.has(axo_id) and g.profile_deleted_authored=={fox_id:"fox"} and g.serial==original_serial)
 await frames(hz/2);await screenshot("03-fresh-real-save-with-fox-absent")
 # Actual gameplay resumes, later deletion adds to the same portable set.
 await _editor_delete(turtle_id);await _wait_quiet();assert(g.profile_deleted_authored.size()==2)
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness_deletion)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var final:Dictionary=store.read(Profile.valid_payload,path);assert(final.core.deleted_authored.size()==2 and final.core.fauna_order==[axo_id]);assert(_assert_deletion(final))
 await screenshot("04-fresh-resumed-and-deleted-turtle")
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual authored ordinary Delete tombstones, true independent stage and disk, missing/unallowed tombstone fails, temporal refusal, resumed real second deletion ",hz," shell=",shell)
 builder.queue_free();quit()
