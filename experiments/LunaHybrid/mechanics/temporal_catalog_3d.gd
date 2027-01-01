extends RefCounted
## In-world Catalog observations/ordinary physical print history. Disk
## profiles have independent logical staging; no arbitrary raw roster edit.
const Stable=preload("res://mechanics/temporal_luna_motion_3d.gd")
const Dose=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
static func _canon(v:Variant)->String:return Stable._canon(v)
static func native(g:Node,b:RigidBody3D)->Array:
 if not is_instance_valid(b) or b.is_queued_for_deletion() or b.get_parent()!=g or not is_instance_valid(b.model) or not is_instance_valid(b.collider) or b.model.get_parent()!=b or b.collider.get_parent()!=b or b.model.is_queued_for_deletion() or b.collider.is_queued_for_deletion() or b.record.id!=b.entity_id:return []
 return [str(b.get_instance_id()),str(b.get_rid().get_id()),str(b.model.get_instance_id()),str(b.collider.get_instance_id()),b.species]
static func note_print(g:Node,b:RigidBody3D,serial:int):
 var ids:=native(g,b)
 if not ids.is_empty():b.set_meta(&"catalog_history_birth",[serial,ids[0],ids[1],b.species])
static func mark(g:Node,b:RigidBody3D)->Array:
 var ids:=native(g,b);var receipt:Variant=b.get_meta(&"catalog_history_birth",[])
 if ids.is_empty() or not receipt is Array:return []
 return [ids,receipt.duplicate(true)]
static func _receipt_valid(data:Variant,known:Dictionary)->bool:
 if not data is Dictionary:return false
 for kind in data:
  var r:Variant=data[kind]
  if not known.has(kind) or not r is Array or r.size()!=4 or not r[0] is String or r[0].is_empty() or not r[1] is String or not r[1].is_valid_int() or not r[2] is String or not r[2].is_valid_int() or not (r[3] is int or r[3] is float) or not is_finite(float(r[3])) or r[3]<0.:return false
 return true
static func capture(g:Node)->Dictionary:
 var marks:Dictionary={};var c:Node=g.catalog
 for id:String in g.foxes:
  var b:RigidBody3D=g.foxes[id]
  if not b.get_meta(&"catalog_printed",false):continue
  var m:=mark(g,b)
  if m.is_empty() or b.entity_id!=id:return {}
  marks[id]=m
 var known:Dictionary=c.known.duplicate(true);var observations:Dictionary=c.discovery_receipts.duplicate(true)
 if not _receipt_valid(observations,known):return {}
 return {"known":known,"observations":observations,"marks":marks}
static func _passport(raw:Dictionary,data:Dictionary)->Dictionary:
 var rows:Dictionary={}
 for id in raw.get("fauna",{}):
  var row:Variant=raw.fauna[id]
  if row is Dictionary and row.get("catalog_printed",false):rows[id]=row
 return {"catalog":data,"rows":rows,"serial":raw.get("serial"),"last":raw.get("catalog_last_id"),"known":raw.get("extensions",{}).get("catalog")}
static func witness(g:Node,core:RefCounted)->Array:
 var data:=capture(g)
 if data.is_empty():return []
 var rows:Dictionary={}
 for id:String in data.marks:rows[id]=core._fauna_snapshot(g.foxes[id])
 return [_canon(_passport({"fauna":rows,"serial":g.serial,"catalog_last_id":g.catalog.last_id,"extensions":{"catalog":g.catalog.known}},data)).sha256_text()]
static func verifies(raw:Dictionary,w:Variant)->bool:
 var data:Variant=raw.get("temporal_catalog")
 return data is Dictionary and data.size()==3 and data.get("marks") is Dictionary and data.get("known") is Dictionary and data.get("observations") is Dictionary and w is Array and w.size()==1 and w[0]==_canon(_passport(raw,data)).sha256_text()
static func _valid_birth(id:String,m:Array,lower:int,upper:int)->bool:
 var n:Array=m[0];var r:Variant=m[1]
 return r is Array and r.size()==4 and Dose.whole_in_range(r[0],lower,upper) and r[1]==n[0] and r[2]==n[1] and r[3]==n[4] and id=="MEADOWS_%s_%d"%[str(n[4]).to_upper(),int(r[0])]
static func plan(g:Node,raw:Dictionary,historical:bool,witness_value:Array)->Dictionary:
 var current:=capture(g);var target:Variant=raw.get("temporal_catalog");var trusted:=historical and not witness_value.is_empty()
 if current.is_empty() or not Dose.whole_in_range(raw.get("serial"),0,2147483647):return {}
 if trusted:
  if not verifies(raw,witness_value):return {}
 elif not target is Dictionary or _canon(target)!=_canon(current) or int(raw.serial)!=g.serial or raw.get("catalog_last_id")!=g.catalog.last_id:return {}
 if not _receipt_valid(target.observations,target.known) or _canon(raw.get("extensions",{}).get("catalog"))!=_canon(target.known):return {}
 # Discovery is one-way in ordinary forward play; only immutable genuine
 # older encounters may remove later observations. No re-observe on apply.
 for kind in target.known:
  if not g.catalog.FORMS.has(kind) or target.known[kind]!=true or not current.known.has(kind) or _canon(target.observations.get(kind,[]))!=_canon(current.observations.get(kind,[])):return {}
 for kind in current.known:
  if not target.known.has(kind) and (not trusted or not current.observations.has(kind)):return {}
 var members:Dictionary={};var creating:Dictionary={};var removing:Dictionary={}
 for id:String in raw.fauna:
  var row:Variant=raw.fauna[id]
  if not row is Dictionary or not row.get("catalog_printed",false):continue
  if not target.marks.has(id) or not target.known.has(row.get("species")):return {}
  var m:Variant=target.marks[id]
  if not m is Array or m.size()!=2 or not m[0] is Array or m[0].size()!=5 or not m[1] is Array or row.get("instance")!=m[0][0] or row.get("species")!=m[0][4]:return {}
  if current.marks.has(id):
   if _canon(current.marks[id])!=_canon(m):return {}
  elif trusted and not g.foxes.has(id):creating[id]=true
  else:return {}
  members[id]=m
 if members.size()!=target.marks.size():return {}
 for id:String in current.marks:
  if members.has(id):continue
  var b:RigidBody3D=g.foxes[id]
  if not trusted or raw.fauna.has(id) or not _valid_birth(id,current.marks[id],int(raw.serial)+1,g.serial) or b.stored or b.held or b.hand_carried or b.mounted or b.portal_pending() or not b.visible or b.freeze or b.collision_layer!=4:return {}
  removing[id]=true
 return {"members":members,"creating":creating,"removing":removing,"known":target.known.duplicate(true),"observations":target.observations.duplicate(true)}
static func install(g:Node,plan:Dictionary):
 g.catalog.known=plan.known.duplicate(true);g.catalog.discovery_receipts=plan.observations.duplicate(true)
static func adopt_recreated(g:Node,b:RigidBody3D,old_mark:Array):
 # Existing F6 logical reconstruction of a genuinely observed, missing
 # ordinary print allocates a fresh native model; it is not a surviving
 # body's old RID. Keep birth serial lineage only if it actually existed.
 if old_mark[1].size()==4:note_print(g,b,int(old_mark[1][0]))
static func matches(g:Node,plan:Dictionary)->bool:
 var current:=capture(g)
 if current.is_empty() or _canon(current.known)!=_canon(plan.known) or _canon(current.observations)!=_canon(plan.observations) or current.marks.size()!=plan.members.size():return false
 for id:String in plan.members:
  if not current.marks.has(id):return false
  if plan.creating.has(id) and not plan.get("retained",{}).has(id):
   var old:Array=plan.members[id];var fresh:Array=current.marks[id]
   if fresh[0][0]==old[0][0] or fresh[0][1]==old[0][1] or fresh[0][2]==old[0][2] or fresh[0][3]==old[0][3]:return false
   if old[1].is_empty():
    if not fresh[1].is_empty():return false
   elif not _valid_birth(id,fresh,int(old[1][0]),int(old[1][0])):return false
  elif _canon(current.marks[id])!=_canon(plan.members[id]):return false
 return true
