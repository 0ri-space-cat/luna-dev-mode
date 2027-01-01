extends RefCounted
## A closed authored root and the ordered, real generated thresholds are
## portable independently of their process-local native RIDs. Active trips
## never belong to this contract. Ordinary time history stays unchanged.
const Store=preload("res://shell/profile_store_3d.gd")
const Door=preload("res://mechanics/door_runtime_3d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const REGIONS:=["MEADOWS","DUPLICATION_LAKE"]
static func empty_state(region:="MEADOWS")->Dictionary:
 var known:Dictionary={"MEADOWS":true}
 if region=="DUPLICATION_LAKE":known[region]=true
 return {"known":known,"target":"","root":{},"ends":[]}
static func _pt(v:Variant)->Vector3:
 if not v is Array or v.size()!=3:return Vector3.INF
 for k in v:
  if not (k is int or k is float) or not is_finite(float(k)):return Vector3.INF
 return Vector3(v[0],v[1],v[2])
static func _row(row:Dictionary)->Dictionary:
 var p:Vector3=row.point
 return {"id":row.id,"location":row.location,"point":[p.x,p.y,p.z],"target":row.target}
static func calm(door:Node)->bool:
 if door.busy() or door.ends.size()>door.MAX_ENDS:return false
 for row in [door.root_row]+door.ends:
  if row.is_empty():continue
  if not is_instance_valid(row.get("body")) or not is_instance_valid(row.get("art")) or row.body.is_queued_for_deletion() or not is_zero_approx(float(row.open)):return false
  if row.closed_collider.disabled or row.rails.any(func(c):return not c.disabled):return false
 return true
static func capture(door:Node)->Dictionary:
 if not calm(door):return {}
 var result:Dictionary={"known":door.known.duplicate(true),"target":door.target,"root":{},"ends":[]}
 if not door.root_row.is_empty():result.root=_row(door.root_row)
 for r in door.ends:result.ends.append(_row(r))
 return result
static func _valid_row(row:Variant,id:String)->bool:
 if not row is Dictionary or row.size()!=4 or row.get("id")!=id or row.get("location") not in REGIONS or not row.get("target") is String or row.target not in REGIONS+[""]:return false
 var p:=_pt(row.get("point"))
 return p.is_finite() and p.y>=-2. and p.y<20. and (p.x>20.)==(row.location=="DUPLICATION_LAKE")
static func validate(data:Variant,raw:Dictionary)->bool:
 if not data is Dictionary or data.size()!=4 or not data.get("known") is Dictionary or data.known.get("MEADOWS",false)!=true or not data.known.keys().all(func(k):return k in REGIONS and data.known[k] is bool and data.known[k]) or not data.known.has(raw.region) or data.get("target") not in REGIONS+[""] or not data.get("root") is Dictionary or not data.get("ends") is Array or data.ends.size()>Door.MAX_ENDS:return false
 var artifact:Variant=raw.artifacts.get(Door.ID,{})
 if not artifact is Dictionary:return false
 if data.root.is_empty():return data.ends.is_empty() and (artifact.is_empty() or artifact.get("carried")==true)
 if not _valid_row(data.root,Door.ROOT) or data.root.target!=data.target or not data.known.has(data.root.location) or artifact.get("carried")!=false or (not data.ends.is_empty() and data.target.is_empty()):return false
 if _pt(artifact.get("position")).distance_to(_pt(data.root.point))>.002 or not _pt(artifact.get("rotation")).is_zero_approx() or not _pt(artifact.get("velocity")).is_zero_approx() or not _pt(artifact.get("angular")).is_zero_approx():return false
 for i in data.ends.size():
  var row:Variant=data.ends[i]
  if not _valid_row(row,Door.PREFIX+str(i+1)) or not data.known.has(row.location) or row.target.is_empty():return false
  var previous:Dictionary=data.root if i==0 else data.ends[i-1]
  if i+1<data.ends.size():
   var following:Variant=data.ends[i+1]
   if not following is Dictionary or row.target not in [previous.location,following.get("location")]:return false
 return true
static func geometry(core:RefCounted,data:Dictionary,planned:Array[Dictionary],excluded:Array[RID])->bool:
 var door:Node=core.g.door_runtime
 var accepted:Array[Dictionary]=[]
 for row:Dictionary in [data.root]+data.ends:
  if row.is_empty():continue
  var p:=_pt(row.point);var stage:Node3D=door._stage(row.location)
  if not is_instance_valid(stage):return false
  var gate:=Lake.ground_point(Lake.GATE) if row.location=="DUPLICATION_LAKE" else Stage.ground_point(core.w.lake.MEADOW_GATE)
  if p.distance_to(gate)<1.85:return false
  for prev:Dictionary in accepted:
   if prev.location==row.location and p.distance_to(_pt(prev.point))<1.40:return false
  for x:float in [-Door.HALF_WIDTH,0.,Door.HALF_WIDTH]:
   for z:float in [-.12,0.,.12]:
    var f:Vector3=door._floor(stage,p+Vector3(x,0.,z))
    if not f.is_finite() or absf(f.y-p.y)>.055:return false
  # Same real upright box as placement; conservative native envelope. A
  # blocked approach may be saved, but actual passage still rechecks it.
  var box:=BoxShape3D.new();box.size=Vector3(.89,1.24,.24)
  var center:=p+Vector3.UP*.66
  var bounds:=AABB(p-Vector3(.445,0.,.12),Vector3(.89,1.30,.24))
  if not core._add_geometry(planned,box,Transform3D(Basis.IDENTITY,center),bounds,excluded):return false
  accepted.append(row)
 return true
static func restore_staging(door:Node,data:Dictionary)->bool:
 if not door.gameplay.get_meta(&"profile_import_staging",false) or not door.root_row.is_empty() or not door.ends.is_empty() or door.busy():return false
 door.known=data.known.duplicate(true);door.target=data.target
 if not data.root.is_empty():
  var r:Dictionary=door.inventory.records.get(Door.ID,{})
  if r.is_empty() or r.carried:return false
  var b:RigidBody3D=r.body;var at:=_pt(data.root.point)
  b.freeze=true;b.global_transform=Transform3D(Basis.IDENTITY,at);b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO;b.show()
  r.collider.shape=BoxShape3D.new();r.collider.shape.size=Vector3(.89,1.30,.20);r.collider.position=Vector3.UP*.65
  b.collision_layer=4;b.collision_mask=1|2|4|8
  door.root_row={"id":Door.ROOT,"location":data.root.location,"point":at,"body":b,"target":data.target}
  door._model(door.root_row,r.model)
  for row:Dictionary in data.ends:
   door._mount({"id":row.id,"location":row.location,"point":_pt(row.point)},row.target)
 var actual:=capture(door)
 return not actual.is_empty() and Store._canonical(actual)==Store._canonical(data)
