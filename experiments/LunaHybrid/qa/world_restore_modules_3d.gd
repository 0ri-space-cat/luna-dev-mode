extends "res://qa/scanner_transfer_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const Core=preload("res://mechanics/world_restore_3d.gd")
const Mod=preload("res://mechanics/temporal_modules_3d.gd")
class FaultCore extends Core:
 var fail_once:=true
 func _matches(plan:Dictionary)->bool:
  if fail_once:fail_once=false;return false
  return super._matches(plan)
var shell:=false
var host:Node
func _quiet():
 var h:Node=g.world_history
 for i in hz*4:
  var raw:Dictionary=h.restore_core.capture()
  if not raw.is_empty() and not h.restore_core._validate(raw).is_empty():return
  await frames(1)
 assert(false,"no quiet module frame: "+h.restore_core.last_rejection)
func _checkpoint()->Dictionary:
 await _quiet();var h:Node=g.world_history;var before:float=h.now
 for i in hz*4:
  await frames(1)
  var c:Dictionary=h.checkpoint(.1)
  if not c.is_empty() and c.stamp>=before and c.state.core_restore_ready:return c
 assert(false,"no genuine module checkpoint: "+h.restore_core.last_rejection);return {}
func _native(b:RigidBody3D)->Array:return [b.get_instance_id(),b.get_rid(),b.model.get_instance_id(),b.collider.get_instance_id()]
func _extract(b:RigidBody3D,shot_name:String):
 await open_body(b);assert(bank.instances(b).has(TOKEN) and bank._count(TOKEN)==1)
 await drag(tile(0),panel._bank_rows.get_child(0).get_global_rect().get_center())
 assert(bank.stock().has(TOKEN) and bank.instances(b).is_empty() and bank._count(TOKEN)==1)
 await shot(shot_name);await close_panel()
func _embed(b:RigidBody3D,shot_name:String):
 await open_body(b);assert(bank.stock().has(TOKEN) and bank._count(TOKEN)==1)
 await drag(tile(1),panel._target_rows.get_child(0).get_global_rect().get_center())
 assert(bank.stock().is_empty() and bank.instances(b).has(TOKEN) and bank._count(TOKEN)==1)
 await shot(shot_name);await close_panel()
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_MODULE_HISTORY_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_qa_module_history_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 g=w.gameplay;bank=g.module_bank;panel=g.scanner.panel
 var donor:RigidBody3D;var fox:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="axolotl":donor=b
  elif b.species=="fox":fox=b
 await frames(hz);await select_scanner();await frames(hz)
 assert(bank._count(TOKEN)==1 and bank.instances(donor).has(TOKEN))
 var native_d:=_native(donor);var native_f:=_native(fox);var h:Node=g.world_history
 donor.damage(22);var authored:=await _checkpoint();var original:Dictionary=authored.state.core
 assert(original.temporal_modules[1]==donor.entity_id and original.module_phases.has(donor.entity_id))
 await open_body(donor);await shot("01-real-authored-donor");await close_panel()
 await _extract(donor,"02-actual-donor-to-bank");var bank_only:=await _checkpoint()
 assert(bank_only.state.core.temporal_modules[1]=="BANK" and bank_only.state.core.module_phases.is_empty())
 await _embed(fox,"03-actual-bank-to-fox");fox.damage(24);var installed:=await _checkpoint();var saved:Dictionary=installed.state.core;var id:String=fox.entity_id
 assert(saved.temporal_modules[1]==id and saved.module_phases.has(id) and saved.module_phases[id]>0. and saved.module_phases[id]<2. and bank._count(TOKEN)==1)
 await frames(ceili((2.-float(saved.module_phases[id]))*hz)+4);assert(fox.hp>int(saved.fauna[id].hp));await shot("04-actual-recipient-healed")
 await _quiet();assert(h.restore_checkpoint(installed),h.last_restore_rejection)
 assert(_native(fox)==native_f and _native(donor)==native_d and fox.hp==int(saved.fauna[id].hp) and absf(float(bank.phases[id])-float(saved.module_phases[id]))<.00001 and bank._count(TOKEN)==1)
 await frames(2);await shot("05-same-native-holder-fraction-restored")
 authored.branch=h.branch;bank_only.branch=h.branch
 await _quiet()
 assert(not h.restore_core.restore(bank_only.state.core,false,true) and h.restore_core.last_rejection=="unsupported_module_or_mode_change")
 var forged:Dictionary=h.restore_core.capture();forged.module_stock=bank.instances(fox)
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="unsupported_module_or_mode_change")
 forged=h.restore_core.capture();forged.module_phases[id]=3.
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="unsupported_module_or_mode_change")
 forged=h.restore_core.capture();forged.fauna[id].components.ABILITY_SET.ids=["FLY"]
 assert(not h.restore_core.restore(forged) and h.restore_core.last_rejection=="unsupported_module_or_mode_change")
 var receipt:Array=bank.history_receipt.duplicate(true);bank.history_receipt=[]
 assert(not h.restore_checkpoint(bank_only) and h.last_restore_rejection=="unsupported_module_or_mode_change")
 bank.history_receipt=receipt
 for row:Dictionary in h._records:
  if row.stamp!=bank_only.stamp:continue
  var mark:Variant=row.witnesses["MODULE_CUSTODY"];row.witnesses["MODULE_CUSTODY"]=["forged"]
  assert(not h.restore_checkpoint(bank_only) and h.last_restore_rejection=="module_witness");row.witnesses["MODULE_CUSTODY"]=mark;break
 var branch:int=h.branch;var seconds:float=g.world_clock.world_seconds;var phase:Dictionary=bank.phases.duplicate(true);var hp:int=fox.hp
 var normal:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 assert(not h.restore_checkpoint(bank_only) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(h.branch==branch and absf(g.world_clock.world_seconds-seconds)<.00001 and bank.phases==phase and fox.hp==hp and bank.history_receipt==receipt and bank.instances(fox).has(TOKEN) and bank._count(TOKEN)==1 and _native(fox)==native_f and _native(donor)==native_d)
 h.restore_core=normal;await frames(3);await _quiet()
 assert(h.restore_checkpoint(bank_only),h.last_restore_rejection)
 assert(bank.stock().has(TOKEN) and bank.instances(donor).is_empty() and bank.instances(fox).is_empty() and bank.phases.is_empty() and bank._count(TOKEN)==1 and _native(fox)==native_f and _native(donor)==native_d)
 await frames(3);await open_body(fox);await shot("06-restored-bank-only");await close_panel()
 authored.branch=h.branch;await _quiet()
 assert(h.restore_checkpoint(authored),h.last_restore_rejection)
 assert(bank.instances(donor).has(TOKEN) and bank.instances(fox).is_empty() and bank.stock().is_empty() and bank._count(TOKEN)==1 and _native(fox)==native_f and _native(donor)==native_d and donor.hp==int(original.fauna[donor.entity_id].hp) and absf(float(bank.phases[donor.entity_id])-float(original.module_phases[donor.entity_id]))<.00001)
 await frames(3);await open_body(donor);await shot("07-restored-actual-donor");await close_panel()
 await _extract(donor,"08-real-repeat-extraction");await _embed(fox,"09-real-repeat-installation")
 assert(bank._count(TOKEN)==1 and bank.instances(fox).has(TOKEN) and bank.history_receipt[0]==saved.temporal_modules[0] and _native(fox)==native_f)
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable actual Scanner module transfers, same native bodies, one token, restore phases and heal, forged refusal, rollback and genuine repeat ",hz," shell=",shell);quit()
