extends RefCounted
## Finite authored module custody, independent immutable process receipt.
## No new token, innate ability, Stamp lease, or missing body reconstruction.
## Actual deleted module-bearing Catalog bodies may revive only from
## their bounded, retained native destruction lifetime.
## Genuine later module-bearing Catalog births may be discarded, not synthesized.
const Stable=preload("res://mechanics/temporal_luna_motion_3d.gd")
const CatalogHistory=preload("res://mechanics/temporal_catalog_3d.gd")
const Components=preload("res://scripts/core/component_registry.gd")
const TOKEN:="MEADOWS_AXOLOTL_REGENERATION"
const CANONICAL:={TOKEN:{"ability_id":"REGENERATION","enabled":true,"protected":false}}
static func canon(v:Variant)->String:return Stable._canon(v)
static func capture(g:Node)->Array:
 var bank:RefCounted=g.module_bank;var owner:Array=bank.history_owner();var receipt:Array=bank.history_receipt
 if owner.is_empty() or owner[0]=="STAMP" or receipt.size()!=3 or receipt[1]!=owner[0] or receipt[2]!=owner[1]:return []
 return receipt.duplicate(true)
static func _sets(raw:Dictionary)->Dictionary:
 var sets:Dictionary={}
 for id:String in raw.get("fauna",{}):
  var row:Variant=raw.fauna[id]
  if row is Dictionary and row.get("components") is Dictionary and row.components.has("ABILITY_SET"):
   sets[id]={"instance":row.get("instance"),"ability":row.components.ABILITY_SET}
 return sets
static func _passport(raw:Dictionary)->Dictionary:
 return {"receipt":raw.get("temporal_modules"),"stock":raw.get("module_stock"),"phases":raw.get("module_phases"),"sets":_sets(raw)}
static func witness(g:Node,core:RefCounted)->Array:
 var receipt:=capture(g)
 if receipt.is_empty():return []
 var rows:Dictionary={}
 for id:String in g.foxes:
  var b:RigidBody3D=g.foxes[id]
  rows[id]={"instance":str(b.get_instance_id()),"components":b.record.get_components()}
 return [canon(_passport({"temporal_modules":receipt,"module_stock":g.module_bank.stock(),"module_phases":g.module_bank.phases,"fauna":rows})).sha256_text()]
static func verifies(raw:Dictionary,w:Variant)->bool:
 var receipt:Variant=raw.get("temporal_modules")
 return receipt is Array and receipt.size()==3 and w is Array and w.size()==1 and w[0]==canon(_passport(raw)).sha256_text()
static func _native(g:Node,b:RigidBody3D)->Array:
 if not is_instance_valid(b) or not is_instance_valid(b.model) or not is_instance_valid(b.collider) or b.is_queued_for_deletion() or b.model.is_queued_for_deletion() or b.collider.is_queued_for_deletion() or b.get_parent()!=g or b.model.get_parent()!=b or b.collider.get_parent()!=b:return []
 return [str(b.get_instance_id()),str(b.get_rid().get_id()),str(b.model.get_instance_id()),str(b.collider.get_instance_id())]
static func _set_ok(set:Variant)->bool:
 return set is Dictionary and set.size()==2 and set.get("ids")==[] and set.get("instances") is Dictionary and Components.validate("ABILITY_SET",set).ok
# Issued only after the actual Catalog's native body registration and
# authorized selected-token installation both succeeded.
static func note_catalog_birth(g:Node,b:RigidBody3D,selected:Dictionary):
 if selected!=CANONICAL or g.module_bank.instances(b)!=CANONICAL:return
 var receipt:=capture(g);var print_mark:=CatalogHistory.mark(g,b)
 if receipt.size()!=3 or receipt[1]!=b.entity_id or receipt[2]!=_native(g,b) or print_mark.is_empty():return
 b.set_meta(&"module_catalog_birth",[TOKEN,receipt.duplicate(true),print_mark.duplicate(true)])
static func _later_module_print(g:Node,b:RigidBody3D,target:Array,current:Array)->bool:
 var birth:Variant=b.get_meta(&"module_catalog_birth",[])
 if not birth is Array or birth.size()!=3 or birth[0]!=TOKEN or not birth[1] is Array or birth[1].size()!=3 or not (birth[1][0] is int or birth[1][0] is float) or not is_finite(float(birth[1][0])) or float(birth[1][0])!=floorf(float(birth[1][0])) or birth[1][0]<=target[0] or birth[1][0]>current[0] or birth[1][1]!=b.entity_id or birth[1][2]!=_native(g,b) or canon(birth[2])!=canon(CatalogHistory.mark(g,b)):return false
 var components:Dictionary=b.record.get_components()
 if components.size()!=1 or not _set_ok(components.get("ABILITY_SET")):return false
 # At the birth revision this was the actual new token owner. Later
 # ordinary Scanner extraction may have moved the same token again.
 if current[0]==birth[1][0] and canon(current)!=canon(birth[1]):return false
 return true
static func plan(g:Node,raw:Dictionary,historical:bool,witness_value:Array,catalog_plan:Dictionary={})->Dictionary:
 var current:=capture(g);var target:Variant=raw.get("temporal_modules");var trusted:=historical and not witness_value.is_empty()
 if current.is_empty() or not target is Array or target.size()!=3 or not (target[0] is int or target[0] is float) or not is_finite(float(target[0])) or float(target[0])!=floorf(float(target[0])) or target[0]<0 or target[0]>current[0] or not target[1] is String or not target[2] is Array:return {}
 if trusted:
  if not verifies(raw,witness_value):return {}
 elif canon(target)!=canon(current) or canon(raw.module_stock)!=canon(g.module_bank.stock()) or canon(raw.module_phases)!=canon(g.module_bank.phases):return {}
 var holder:="BANK" if raw.module_stock.has(TOKEN) else "";var assignments:Dictionary={};var changes:Dictionary={};var retiring:Dictionary={};var recovering:Dictionary={};var consume_death:=false
 var death:Dictionary={}
 if current[1]=="DESTROYED" and target[1]!="DESTROYED":
  if not trusted or target[0]>=current[0]:return {}
  death=g.module_bank.retained_death()
  if death.is_empty():return {}
  consume_death=true
  var dead_id:String=death.descriptor[0]
  if raw.fauna.has(dead_id):
   var row:Variant=raw.fauna[dead_id]
   if not row is Dictionary or row.get("stored",true) or not catalog_plan.get("creating",{}).has(dead_id) or canon(catalog_plan.members.get(dead_id))!=canon(death.descriptor[2]) or row.get("instance")!=death.descriptor[1][0]:return {}
   recovering[dead_id]=death.body
  elif not CatalogHistory._valid_birth(dead_id,death.descriptor[2],int(raw.serial)+1,g.serial):return {}
 elif target[1]=="DESTROYED" and (current[1]!="DESTROYED" or canon(target)!=canon(current)):return {}
 for id:String in raw.fauna:
  var row:Variant=raw.fauna[id]
  if not row is Dictionary or not row.get("components") is Dictionary:return {}
  var desired:Dictionary=row.components.duplicate(true)
  var b:RigidBody3D=g.foxes.get(id,recovering.get(id))
  if not is_instance_valid(b):
   # Do not widen structural history: missing native module carriers,
   # including printed creatures, cannot be synthesized by this slice.
   if desired.has("ABILITY_SET"):return {}
   continue
  var actual:Dictionary=b.record.get_components()
  if not Components.validate_collection(desired):return {}
  var desired_set:Variant=desired.get("ABILITY_SET",null)
  var actual_set:Variant=actual.get("ABILITY_SET",null)
  if desired_set!=null:
   if not _set_ok(desired_set):return {}
   if desired_set.instances.has(TOKEN):
    if not holder.is_empty():return {}
    holder=id
  if canon(desired)!=canon(actual):
   if not trusted or (desired_set!=null and not _set_ok(desired_set)) or (actual_set!=null and not _set_ok(actual_set)) or row.instance!=str(b.get_instance_id()) or b.stored or b.held or b.hand_carried or b.mounted or b.portal_pending() or row.get("stored",true):return {}
   var old_other:=actual.duplicate(true);old_other.erase("ABILITY_SET")
   var new_other:=desired.duplicate(true);new_other.erase("ABILITY_SET")
   if canon(old_other)!=canon(new_other):return {}
   changes[id]=true
  assignments[id]=desired
 if not g.module_bank.valid_history_partition(raw.module_stock,assignments,target[1]=="DESTROYED"):return {}
 if target[1]=="DESTROYED" and holder.is_empty():holder="DESTROYED"
 if holder.is_empty() or holder!=target[1]:return {}
 for id:String in g.foxes:
  if raw.fauna.has(id):continue
  var b:RigidBody3D=g.foxes[id]
  if b.record.get_components().is_empty():continue
  if not trusted or not catalog_plan.get("removing",{}).has(id) or not _later_module_print(g,b,target,current):return {}
  retiring[id]=true
 if current[1] not in ["BANK","DESTROYED"] and not raw.fauna.has(current[1]) and not retiring.has(current[1]):return {}
 if holder=="BANK":
  if target[2]!=[str(g.module_bank.get_instance_id())]:return {}
 elif holder=="DESTROYED":
  if not raw.module_phases.is_empty() or canon(target)!=canon(current):return {}
 else:
  if not assignments.has(holder) or target[2]!=_native(g,g.foxes.get(holder,recovering.get(holder))) or raw.fauna[holder].instance!=target[2][0]:return {}
 if canon(current)!=canon(target) and not trusted:return {}
 if target[0]==current[0] and canon(current)!=canon(target):return {}
 # Only the actual living holder may carry a fractional regeneration phase.
 for id:String in raw.module_phases:
  var value:Variant=raw.module_phases[id]
  if id!=holder or holder in ["BANK","DESTROYED"] or not (value is int or value is float) or not is_finite(float(value)) or float(value)<=0. or float(value)>=2.:return {}
  var row:Dictionary=raw.fauna[id]
  if not row.get("parameters") is Dictionary or row.parameters.get("alive")!=true or not (row.get("hp") is float or row.get("hp") is int) or not (row.parameters.get("max_health") is float or row.parameters.get("max_health") is int) or row.hp<=0 or row.hp>=row.parameters.max_health:return {}
 return {"receipt":target.duplicate(true),"stock":raw.module_stock.duplicate(true),"phases":raw.module_phases.duplicate(true),"assignments":assignments,"changes":changes,"retiring":retiring,"recovering":recovering,"consume_death":consume_death}
static func matches(g:Node,plan:Dictionary)->bool:
 for id:String in plan.retiring:
  if g.foxes.has(id):return false
 return canon(capture(g))==canon(plan.receipt) and canon(g.module_bank.stock())==canon(plan.stock) and canon(g.module_bank.phases)==canon(plan.phases) and g.module_bank._count(TOKEN)==(0 if plan.receipt[1]=="DESTROYED" else 1)
