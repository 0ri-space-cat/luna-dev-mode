extends "res://qa/world_restore_catalog_module_birth_3d.gd"
func _delete_carrier(b:RigidBody3D,shot_name:String):
 await _near_body(b);await _select("wand")
 assert(g.ordinary_hack_reachable(b))
 w.girl.rotation.y=atan2(b.global_position.x-w.player.global_position.x,b.global_position.z-w.player.global_position.z)
 tap(KEY_E);await frames(ceili(hz*2.7));assert(g.hud.editor.visible and g.hud.editor.id==b.entity_id)
 var button:Button
 for child:Node in g.hud.editor.get_children():
  if child is Button and child.tooltip_text=="Удалить":button=child;break
 assert(is_instance_valid(button));await shot(shot_name)
 click(button.get_global_rect().get_center());await frames(3)
 assert(not g.foxes.has(b.entity_id) and is_instance_valid(b) and not b.is_queued_for_deletion() and not b.visible and b.freeze and b.collision_layer==0 and b.collision_mask==0 and b.process_mode==Node.PROCESS_MODE_DISABLED)
 assert(bank._count(TOKEN)==0 and bank.stock().is_empty() and bank.stamp_slot().is_empty() and bank.phases.is_empty() and bank.instances(b).is_empty() and bank.catalog_death.body==b and bank.history_receipt[1]=="DESTROYED")
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CATALOG_MODULE_DEATH_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_qa_catalog_module_death_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 g=w.gameplay;bank=g.module_bank;panel=g.scanner.panel
 var donor:RigidBody3D;var ordinary:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="axolotl":donor=b
  elif b.species=="fox":ordinary=b
 await frames(hz);await _select("wand");await frames(3);await select_scanner();await frames(hz)
 var native_d:=_native(donor);var native_o:=_native(ordinary);var h:Node=g.world_history
 await _extract(donor,"01-genuine-donor-to-bank")
 var before_birth:=await _checkpoint();var body:=await _print_module("02-actual-selected-module-print")
 var id:String=body.entity_id;var body_ids:=_native(body);var print_mark:=CatalogHistory.mark(g,body)
 body.damage(30);var before_delete:=await _checkpoint();var saved:Dictionary=before_delete.state.core
 assert(saved.temporal_modules[1]==id and saved.module_phases.has(id) and saved.module_phases[id]>0. and saved.module_phases[id]<2.)
 await shot("03-real-carrier-before-delete")
 await _delete_carrier(body,"04-actual-editor-delete")
 var dead_before:=await _checkpoint();var dead:Dictionary=dead_before.state.core
 assert(dead.temporal_modules[1]=="DESTROYED" and not dead.fauna.has(id) and dead.module_stock.is_empty() and dead.module_phases.is_empty())
 var death:Dictionary=bank.catalog_death.duplicate();var receipt:Array=bank.history_receipt.duplicate(true)
 await shot("05-live-world-deleted-no-token")
 await _select("scanner");await open_body(donor);assert(not is_instance_valid(tile(0)) and not is_instance_valid(tile(1)));await shot("06-actual-bank-empty-after-delete");await close_panel()
 await _quiet()
 assert(h.restore_checkpoint(dead_before),h.last_restore_rejection)
 assert(bank._count(TOKEN)==0 and bank.stock().is_empty() and bank.catalog_death.body==body and bank.history_receipt==receipt and not g.foxes.has(id) and _native(body)==body_ids)
 await frames(3);await shot("07-rewound-absent-state-still-destroyed")
 before_delete.branch=h.branch;before_birth.branch=h.branch
 await _quiet()
 assert(not h.restore_core.restore(before_delete.state.core,false,true) and not g.foxes.has(id) and bank._count(TOKEN)==0)
 var mark:Array=bank.history_receipt.duplicate(true);bank.history_receipt[2]=["forged"]
 assert(not h.restore_checkpoint(before_delete) and not g.foxes.has(id) and bank._count(TOKEN)==0)
 bank.history_receipt=mark
 var owner:Array=bank.catalog_death.owner.duplicate(true);bank.catalog_death.owner[0]=int(owner[0])+1
 assert(not h.restore_checkpoint(before_delete) and not g.foxes.has(id) and bank._count(TOKEN)==0)
 bank.catalog_death.owner=owner
 for row:Dictionary in h._records:
  if row.stamp!=before_delete.stamp:continue
  var old:Variant=row.witnesses["MODULE_CUSTODY"];row.witnesses["MODULE_CUSTODY"]=["forged"]
  assert(not h.restore_checkpoint(before_delete) and h.last_restore_rejection=="module_witness");row.witnesses["MODULE_CUSTODY"]=old;break
 # A real native obstacle at historical pose prevents revival, before
 # consuming the one retained destruction lifetime.
 var at:Vector3=h.restore_core.read_vec(saved.fauna[id].position)
 var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;w.add_child(wall)
 var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.32,.65,.32);col.shape=box;wall.add_child(col);wall.global_position=at+Vector3.UP*.30
 await frames(2);assert(not h.restore_checkpoint(before_delete) and h.last_restore_rejection=="fauna_geometry",h.last_restore_rejection)
 assert(not g.foxes.has(id) and bank.catalog_death.body==body and bank._count(TOKEN)==0)
 wall.queue_free();await frames(3);await _quiet()
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds;var tombstone:Dictionary=h.restore_core._fauna_snapshot(body)
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(before_delete) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.00001 and not g.foxes.has(id) and bank._count(TOKEN)==0 and bank.catalog_death.body==body and bank.history_receipt==receipt and _native(body)==body_ids and not body.visible and body.freeze and Mod.canon(h.restore_core._fauna_snapshot(body))==Mod.canon(tombstone))
 h.restore_core=normal;await frames(3);await _quiet()
 assert(h.restore_checkpoint(before_delete),h.last_restore_rejection)
 assert(g.foxes[id]==body and _native(body)==body_ids and CatalogHistory.mark(g,body)==print_mark and body.visible and not body.freeze and bank.instances(body).has(TOKEN) and bank._count(TOKEN)==1 and bank.catalog_death.is_empty() and body.hp==int(saved.fauna[id].hp) and absf(float(bank.phases[id])-float(saved.module_phases[id]))<.00001 and _native(donor)==native_d and _native(ordinary)==native_o)
 await frames(3);await shot("08-revived-same-native-green-fox")
 await frames(ceili((2.-float(saved.module_phases[id]))*hz)+3);assert(body.hp>=int(saved.fauna[id].hp)+1);await shot("09-actual-revived-regeneration")
 # Genuine second Delete, then rewind before its actual birth: the sole
 # destroyed token is returned to its prior actual bank, not a refund.
 await _delete_carrier(body,"10-actual-second-delete")
 before_birth.branch=h.branch;await _quiet()
 assert(h.restore_checkpoint(before_birth),h.last_restore_rejection)
 assert(not g.foxes.has(id) and body.is_queued_for_deletion() and bank.catalog_death.is_empty() and bank.stock().has(TOKEN) and bank._count(TOKEN)==1)
 await frames(3);assert(not is_instance_valid(body));await open_body(donor);await shot("11-before-birth-bank-restored");await close_panel()
 var repeat:=await _print_module("12-real-repeat-selected-module");assert(repeat.entity_id==id and _native(repeat)!=body_ids)
 var expiry_before:=await _checkpoint();var old_catalog:Array=[];var old_module:Array=[]
 for row:Dictionary in h._records:
  if row.stamp!=expiry_before.stamp:continue
  old_catalog=row.witnesses["CATALOG"].duplicate(true);old_module=row.witnesses["MODULE_CUSTODY"].duplicate(true);break
 assert(not old_catalog.is_empty() and not old_module.is_empty())
 await _delete_carrier(repeat,"13-real-delete-before-expiry")
 var death_stamp:float=bank.catalog_death.descriptor[3];assert(g.world_clock.set_pace_scale(8.))
 # Real native simulation elapses, not wall-clock or manual timestamp.
 while g.world_clock.world_seconds<=death_stamp+bank.DEATH_RETENTION+.1:await physics_frame
 assert(g.world_clock.set_pace_scale(1.));await frames(hz)
 assert(bank.catalog_death.expired and not is_instance_valid(repeat) and bank._count(TOKEN)==0 and bank.stock().is_empty() and not g.foxes.has(id))
 await _quiet();assert(not h.restore_checkpoint(expiry_before) and h.last_restore_rejection=="missing_choice")
 # Even the actual old process witness retained by this QA cannot
 # authorize reconstructing a destroyed token after native expiry.
 var expired_catalog:=CatalogHistory.plan(g,expiry_before.state.core,true,old_catalog)
 assert(not expired_catalog.is_empty() and expired_catalog.creating.has(id) and Mod.plan(g,expiry_before.state.core,true,old_module,expired_catalog).is_empty())
 var now:=await _checkpoint();assert(now.state.core.temporal_modules[1]=="DESTROYED" and not now.state.core.fauna.has(id))
 await shot("14-actual-expired-destruction-lifetime")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable actual module-bearing Catalog deletion, zero live token, absent restore, same native revival and phase, forged and obstruction refusal, rollback, prior birth and genuine expired destruction ",hz," shell=",shell);quit()
