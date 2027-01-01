extends "res://qa/world_restore_catalog_module_death_3d.gd"
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const DeathProfile=preload("res://mechanics/profile_module_death_3d.gd")
var builder:Node
var store:RefCounted
var path:=""
var dead_id:=""
var donor_id:=""
var ordinary_id:=""
var witness:Dictionary={}
func _cleanup():
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func _forged(payload:Dictionary):
 var envelope:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":payload,"sha256":Store._canonical(payload).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(envelope,"",true,true));f.close()
func _fresh_world():
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_qa_portable_module_death_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 g=w.gameplay;bank=g.module_bank;panel=g.scanner.panel
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="axolotl":donor_id=b.entity_id
  elif b.species=="fox":ordinary_id=b.entity_id
 await frames(hz)
func _witness():
 var sg:Node=builder.staging_game;var sb:RefCounted=sg.module_bank;var d:RigidBody3D=sg.foxes[donor_id]
 witness={"isolation":sg.world.get_world_3d()!=w.get_world_3d(),"count":sb._count(TOKEN),"stock":sb.stock(),"donor":sb.instances(d),"donor_rid":d.get_rid(),"phases":sb.phases.duplicate(true),"missing":not sg.foxes.has(dead_id) and not is_instance_valid(sg.get_node_or_null(NodePath(dead_id))),"native_tombstone":not sb.catalog_death.is_empty(),"logical":sb.portable_death.duplicate(true),"receipt":sb.history_receipt.duplicate(true),"history":sg.world_history.count()}
func _valid_zero(payload:Dictionary,d_rid:RID):
 assert(not payload.is_empty() and payload.core.has("profile_module_death") and DeathProfile.valid(payload.core,payload.core.profile_module_death))
 assert(not payload.core.has("temporal_modules") and not payload.core.has("temporal_catalog") and not payload.core.fauna.has(dead_id) and payload.core.module_stock.is_empty() and payload.core.module_phases.is_empty())
 assert(witness.isolation and witness.count==0 and witness.stock.is_empty() and witness.donor.is_empty() and witness.phases.is_empty() and witness.missing and not witness.native_tombstone and witness.donor_rid!=d_rid and Store._canonical(witness.logical)==Store._canonical(payload.core.profile_module_death) and witness.receipt[1]=="DESTROYED" and witness.receipt[2][0]=="PORTABLE" and witness.history==0)
func _backup_refusal(forged:Dictionary,expected:Dictionary):
 _forged(forged)
 var loaded:Dictionary=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and Store._canonical(loaded)==Store._canonical(expected) and bank._count(TOKEN)==0 and bank.stock().is_empty() and not g.foxes.has(dead_id),builder.last_rejection)
func _print_without_module()->RigidBody3D:
 await _select("catalog");tap(KEY_ENTER);await frames(3)
 var c:Control=g.catalog.panel;assert(c.visible and paused);await frames(9)
 for i in 4:
  if c._selected.get("id","")=="fox":break
  c._step(1)
 assert(c._selected.id=="fox")
 click(c._open_card.get_global_rect().get_center());await process_frame
 assert(c._configuring and c._abilities.get_child_count()==0 and c._tokens.is_empty())
 c._speed_slider.value=0.;c._size_slider.value=1.15;c._palette.value=2
 await shot("10-loaded-catalog-no-module-available")
 click(c._summon.get_global_rect().get_center());await process_frame;assert(not paused and not g.catalog.pending.is_empty());await frames(ceili(.85*hz))
 var b:RigidBody3D=g.foxes.get(g.catalog.last_id)
 assert(is_instance_valid(b) and b.entity_id!=dead_id and b.get_meta(&"catalog_printed",false) and bank.instances(b).is_empty() and bank._count(TOKEN)==0)
 b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz);await _reveal_print(b);return b
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_MODULE_DEATH_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh_world();var donor:RigidBody3D=g.foxes[donor_id];var d_rid:=donor.get_rid();var h:Node=g.world_history
 await _select("wand");await frames(3);await select_scanner();await frames(hz)
 assert(bank._count(TOKEN)==1 and bank.instances(donor).has(TOKEN))
 await _extract(donor,"01-genuine-donor-to-bank")
 var body:=await _print_module("02-actual-selected-module-print");dead_id=body.entity_id
 var native_ids:=_native(body);var serial:int=g.serial
 body.damage(30);var before_delete:=await _checkpoint();var before_row:Dictionary=before_delete.state.core.fauna[dead_id].duplicate(true)
 await shot("03-real-carrier-prior-to-delete")
 await _delete_carrier(body,"04-actual-editor-delete")
 await _select("scanner");await open_body(donor);assert(not is_instance_valid(tile(0)) and not is_instance_valid(tile(1)));await shot("05-live-bank-empty-before-save");await close_panel()
 path="user://luna_hybrid_profile_qa_module_death_%s_%s.json"%["shell" if shell else "world",hz];_cleanup();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 await _quiet()
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var first:Dictionary=store.read(Profile.valid_payload,path);_valid_zero(first,d_rid)
 assert(bank.catalog_death.body==body and _native(body)==native_ids and bank._count(TOKEN)==0 and not body.visible and not g.foxes.has(dead_id))
 # A verified save has no side effect on the still-running native scene.
 # Its genuine in-memory tombstone can still be rewound in this process.
 assert(h.restore_checkpoint(before_delete),h.last_restore_rejection)
 assert(g.foxes[dead_id]==body and _native(body)==native_ids and bank.instances(body).has(TOKEN) and bank._count(TOKEN)==1)
 await frames(3);await shot("06-source-in-memory-native-rewind-after-save")
 await _delete_carrier(body,"07-actual-second-delete")
 # The second real save proves the logical certificate still exists
 # after the actual retained native body has expired and been freed.
 var death_stamp:float=bank.catalog_death.descriptor[3];assert(g.world_clock.set_pace_scale(8.))
 while g.world_clock.world_seconds<=death_stamp+bank.DEATH_RETENTION+.1:await physics_frame
 assert(g.world_clock.set_pace_scale(1.));await frames(hz)
 assert(bank.catalog_death.expired and not is_instance_valid(body) and bank._count(TOKEN)==0 and bank.stock().is_empty())
 await shot("07a-actual-expired-source-before-save")
 await _quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var second:Dictionary=store.read(Profile.valid_payload,path);_valid_zero(second,d_rid)
 # Valid envelope checksums alone must not grant an absent token or
 # permit a fake retired ID/serial/timestamp/carrying creature.
 var forged:Dictionary=second.duplicate(true);forged.core.erase("profile_module_death");await _backup_refusal(forged,first)
 forged=second.duplicate(true);forged.core.module_stock={TOKEN:{"ability_id":"REGENERATION","enabled":true,"protected":false}};await _backup_refusal(forged,first)
 forged=second.duplicate(true);var cert:Dictionary=forged.core.profile_module_death
 forged.core.profile_module_death=DeathProfile.make(cert.carrier,cert.species,int(cert.print_serial),int(cert.destruction_revision),ceili(float(forged.core.clock.seconds)*1000.)+100000);await _backup_refusal(forged,first)
 forged=second.duplicate(true);var fake_row:=before_row.duplicate(true);fake_row.erase("instance")
 forged.core.fauna[dead_id]=fake_row;forged.core.fauna_order.append(dead_id);await _backup_refusal(forged,first)
 forged=second.duplicate(true);forged.core.profile_module_death.digest="forged";await _backup_refusal(forged,first)
 # Recreate the primary only from actual already-verified saved data.
 assert(store.write(second,Profile.valid_payload,path),store.last_error)
 var actual:Dictionary=await builder.validate_disk(g,store,path);assert(not store.recovered_backup and Store._canonical(actual)==Store._canonical(second));_valid_zero(actual,d_rid)
 builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);assert(not is_instance_valid(body))
 await _fresh_world();assert(bank._count(TOKEN)==1)
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new()
 assert(profile.restore_staging(g,actual),profile.last_rejection)
 var loaded_donor:RigidBody3D=g.foxes[donor_id];var loaded_ordinary:RigidBody3D=g.foxes[ordinary_id];h=g.world_history
 assert(loaded_donor.get_rid()!=d_rid and bank._count(TOKEN)==0 and bank.stock().is_empty() and bank.instances(loaded_donor).is_empty() and bank.instances(loaded_ordinary).is_empty() and bank.phases.is_empty() and bank.catalog_death.is_empty() and bank.retained_death().is_empty() and not g.foxes.has(dead_id) and not is_instance_valid(g.get_node_or_null(NodePath(dead_id))) and bank.history_receipt[2][0]=="PORTABLE" and h.count()==0)
 assert(Store._canonical(bank.portable_death)==Store._canonical(actual.core.profile_module_death) and not h.restore_checkpoint(before_delete))
 await frames(3);await shot("08-loaded-world-carrier-and-token-absent")
 assert(not bank.seed_authored_axolotl(loaded_donor) and bank.catalog_selection([TOKEN]).is_empty() and not bank.can_reserve_stamp(TOKEN))
 loaded_donor.damage(10);var hp:int=loaded_donor.hp;await frames(ceili(2.15*hz));assert(loaded_donor.hp==hp)
 await _near_body(loaded_donor);await open_body(loaded_donor);assert(not is_instance_valid(tile(0)) and not is_instance_valid(tile(1)));await shot("09-loaded-scanner-no-token");await close_panel()
 var absent:=await _checkpoint();var later:=await _print_without_module();assert(g.serial>serial and not bank.instances(later).has(TOKEN));await shot("11-real-new-print-without-module")
 # In the new process ordinary history still works, but no previous
 # process or newly printed form can conjure the destroyed token.
 await _quiet();assert(h.restore_checkpoint(absent),h.last_restore_rejection)
 assert(not g.foxes.has(later.entity_id) and later.is_queued_for_deletion() and bank._count(TOKEN)==0 and bank.stock().is_empty() and bank.catalog_death.is_empty());await frames(3)
 assert(not is_instance_valid(later))
 var new_print:=await _print_without_module();assert(bank._count(TOKEN)==0 and g.serial>serial and not bank.instances(new_print).has(TOKEN));await shot("12-real-repeat-no-module")
 builder=StageBuilder.new();root.add_child(builder);builder.staging_restored.connect(_witness);var new_rid:=loaded_donor.get_rid()
 await _quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var resaved:Dictionary=store.read(Profile.valid_payload,path);_valid_zero(resaved,new_rid)
 assert(Store._canonical(resaved.core.profile_module_death)==Store._canonical(actual.core.profile_module_death) and resaved.core.fauna.has(new_print.entity_id) and resaved.core.catalog_last_id==new_print.entity_id)
 await shot("13-resaved-zero-token-and-new-ordinary-print")
 builder.queue_free();_cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS genuine module-bearing Delete portable zero-token save reload, no native tombstone or seeded refund, actual old history retained, forged fallback, real Scanner/Catalog absence and repeat save ",hz," shell=",shell);quit()
