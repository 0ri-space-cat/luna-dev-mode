extends RefCounted
## In-process Lake-born ordinary fauna. Native witnesses are independent
## of the serialized entity rows; this adapter never reconstructs a body.
const Stable=preload("res://mechanics/temporal_luna_motion_3d.gd")
const Dose=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
static func _canon(v:Variant)->String:return Stable._canon(v)
static func mark(g:Node,b:RigidBody3D)->Array:
 if not is_instance_valid(b) or b.is_queued_for_deletion() or b.get_parent()!=g or not is_instance_valid(b.model) or not is_instance_valid(b.collider) or b.model.get_parent()!=b or b.collider.get_parent()!=b or b.model.is_queued_for_deletion() or b.collider.is_queued_for_deletion() or b.record.id!=b.entity_id:return []
 var receipt:Variant=b.get_meta(&"lake_history_birth",[])
 if not receipt is Array:return []
 return [str(b.get_instance_id()),str(b.get_rid().get_id()),str(b.model.get_instance_id()),str(b.collider.get_instance_id()),b.species,str(b.get_meta(&"profile_spawn_parent","")),int(b.get_meta(&"profile_lake_copy_index",0)),receipt.duplicate(true)]
static func capture(g:Node)->Dictionary:
 var marks:Dictionary={};var seen:Dictionary={}
 for id:String in g.foxes:
  var b:RigidBody3D=g.foxes[id]
  if b.get_meta(&"profile_spawn_origin","")!="lake_copy":continue
  var row:=mark(g,b)
  if row.is_empty() or b.entity_id!=id or row[6]<=0 or row[6]>g.world.lake.fauna_count or seen.has(row[6]):return {}
  seen[row[6]]=true;marks[id]=row
 return {"marks":marks}
static func _passport(raw:Dictionary,data:Dictionary)->Dictionary:
 var rows:Dictionary={}
 for id in raw.get("fauna",{}):
  var row:Variant=raw.fauna[id]
  if row is Dictionary and row.get("spawn_origin")=="lake_copy":rows[id]=row
 return {"native":data,"rows":rows,"serial":raw.get("serial"),"count":raw.get("lake_fauna_count"),"rng":raw.get("lake_rng"),"cooldowns":raw.get("lake_cooldowns"),"global_cooldown":raw.get("lake_global_cooldown")}
static func witness(g:Node,core:RefCounted)->Array:
 var data:=capture(g)
 if data.is_empty():return []
 var rows:Dictionary={}
 for id:String in data.marks:rows[id]=core._fauna_snapshot(g.foxes[id])
 var lake:Node=g.world.lake
 return [_canon(_passport({"fauna":rows,"serial":g.serial,"lake_fauna_count":lake.fauna_count,"lake_rng":str(lake.rng.state),"lake_cooldowns":lake.cooldowns,"lake_global_cooldown":lake.global_cooldown},data)).sha256_text()]
static func verifies(raw:Dictionary,w:Variant)->bool:
 var data:Variant=raw.get("temporal_lake_fauna")
 return data is Dictionary and data.size()==1 and data.get("marks") is Dictionary and w is Array and w.size()==1 and w[0]==_canon(_passport(raw,data)).sha256_text()
static func plan(g:Node,raw:Dictionary,historical:bool,witness_value:Array)->Dictionary:
 var current:=capture(g);var lake:Node=g.world.lake
 if current.is_empty() or not Dose.whole_in_range(raw.get("lake_fauna_count"),0,lake.MAX_FAUNA) or not Dose.whole_in_range(raw.get("serial"),0,2147483647):return {}
 var target:Variant=raw.get("temporal_lake_fauna");var trusted:=historical and not witness_value.is_empty()
 if trusted:
  if not verifies(raw,witness_value):return {}
 elif not target is Dictionary or _canon(target)!=_canon(current) or int(raw.lake_fauna_count)!=lake.fauna_count:return {}
 var members:Dictionary={};var ordinals:Dictionary={}
 for id:String in raw.fauna:
  var row:Variant=raw.fauna[id]
  if not row is Dictionary or row.get("spawn_origin")!="lake_copy":continue
  if not target.marks.has(id) or not current.marks.has(id) or _canon(target.marks[id])!=_canon(current.marks[id]):return {}
  var m:Array=current.marks[id]
  if row.get("instance")!=m[0] or row.get("species")!=m[4] or row.get("spawn_parent")!=m[5] or row.get("lake_copy_index")!=m[6] or m[6]>int(raw.lake_fauna_count) or ordinals.has(m[6]):return {}
  ordinals[m[6]]=true;members[id]=true
 if members.size()!=target.marks.size():return {}
 var removing:Dictionary={};var births:Dictionary={}
 if int(raw.lake_fauna_count)>lake.fauna_count:return {}
 for id:String in current.marks:
  if members.has(id):continue
  # Genuine receipt exists only on an actual successful in-process birth;
  # a staged profile or direct factory cannot manufacture it. Full later
  # ordinal interval must be present, no missing/disappeared identities.
  var m:Array=current.marks[id];var receipt:Variant=m[7];var parent:RigidBody3D=g.foxes.get(m[5]);var b:RigidBody3D=g.foxes[id]
  if not trusted or raw.fauna.has(id) or m[6]<=int(raw.lake_fauna_count) or births.has(m[6]) or not receipt is Array or receipt.size()!=3 or not is_instance_valid(parent) or parent.species!=b.species or receipt[0]!=str(parent.get_instance_id()) or receipt[1]!=m[6] or not Dose.whole_in_range(receipt[2],int(raw.serial)+1,g.serial):return {}
  if id!="MEADOWS_%s_%d"%[b.species.to_upper(),int(receipt[2])] or b.has_meta(&"lake_birth_active") or b.stored or b.held or b.mounted or b.hand_carried or b.portal_pending() or not b.visible or b.freeze or b.collision_layer!=4 or b.collision_mask!=(1|2|4|8):return {}
  births[m[6]]=true;removing[id]=true
 if births.size()!=lake.fauna_count-int(raw.lake_fauna_count):return {}
 return {"members":target.marks.duplicate(true),"removing":removing}
static func matches(g:Node,plan:Dictionary)->bool:
 var current:=capture(g)
 return not current.is_empty() and _canon(current.marks)==_canon(plan.members)
