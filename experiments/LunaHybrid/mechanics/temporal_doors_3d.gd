extends RefCounted
## Closed real thresholds. The immutable world snapshot authorizes a
## topology change, not a mutable dictionary or a copied scene.
const Profile=preload("res://mechanics/profile_door_state_3d.gd")
const Door=preload("res://mechanics/door_runtime_3d.gd")
static func empty_state(region:String)->Dictionary:return {"state":Profile.empty_state(region),"instances":{}}
static func capture(door:Node)->Dictionary:
 var state:=Profile.capture(door)
 if state.is_empty():return {}
 var instances:Dictionary={}
 for row:Dictionary in [door.root_row]+door.ends:
  if row.is_empty():continue
  if row.id==Door.ROOT:
   var artifact:Dictionary=door.inventory.records.get(Door.ID,{})
   if artifact.is_empty() or artifact.carried or row.body!=artifact.body or not row.body.freeze or artifact.model.get_parent()!=row.hinge:return {}
  elif row.body.get_parent()!=door or not row.body is StaticBody3D:return {}
  if row.body.global_position.distance_to(row.point)>.001:return {}
  instances[row.id]=str(row.body.get_instance_id())
 return {"state":state,"instances":instances}
static func _row_equal(a:Dictionary,b:Dictionary)->bool:
 return a.id==b.id and a.location==b.location and Profile._pt(a.point).distance_to(Profile._pt(b.point))<=.001
static func _topology_equal(a:Dictionary,b:Dictionary)->bool:
 if a.root.is_empty()!=b.root.is_empty() or a.ends.size()!=b.ends.size():return false
 var aa:Array=[a.root]+a.ends;var bb:Array=[b.root]+b.ends
 for i in aa.size():
  if aa[i].is_empty():continue
  if not _row_equal(aa[i],bb[i]):return false
 return true
static func _target_equal(a:Dictionary,b:Dictionary)->bool:
 if a.target!=b.target or a.known!=b.known or a.root.get("target")!=b.root.get("target"):return false
 for i in a.ends.size():
  if a.ends[i].target!=b.ends[i].target:return false
 return true
static func _native_row(row:Dictionary)->Dictionary:
 return {"id":row.id,"location":row.location,"point":Profile._pt(row.point),"target":row.target}
static func plan(door:Node,data:Variant,raw:Dictionary,historical:bool)->Dictionary:
 if not data is Dictionary or data.size()!=2 or not data.get("instances") is Dictionary or not Profile.validate(data.get("state"),raw):return {}
 var live:=capture(door)
 if live.is_empty():return {}
 var state:Dictionary=data.state;var ids:Dictionary=data.instances
 var rows:Dictionary={};var seen:Dictionary={}
 for row:Dictionary in [state.root]+state.ends:
  if row.is_empty():continue
  var id:String=row.id;var witness:Variant=ids.get(id)
  if rows.has(id) or not witness is String or not witness.is_valid_int() or witness.to_int()<=0 or str(witness.to_int())!=witness or seen.has(witness):return {}
  rows[id]=row;seen[witness]=true
 if ids.size()!=rows.size():return {}
 if not historical and (ids!=live.instances or not _topology_equal(state,live.state) or not _target_equal(state,live.state)):return {}
 # The portable root is always one actual lazily materialized artifact,
 # never replaced by a threshold. History may relocate its one body.
 if not state.root.is_empty():
  var r:Dictionary=door.inventory.records.get(Door.ID,{})
  if r.is_empty() or ids[Door.ROOT]!=str(r.body.get_instance_id()) or raw.artifacts.get(Door.ID,{}).get("instance")!=ids[Door.ROOT]:return {}
 # Earlier inventory could already possess the logical tool before it
 # had a native body. If the real door now exists, a historical restore
 # may park that exact body as a hidden carried cache (never a ground prop).
 var lazy_root:bool=not raw.artifacts.has(Door.ID) and door.inventory.records.has(Door.ID)
 if lazy_root and (not historical or not state.root.is_empty() or raw.active_tool==Door.ID):return {}
 if not live.state.root.is_empty() and not raw.artifacts.has(Door.ID) and not lazy_root:return {}
 var creating:Array[String]=[];var removing:Array[String]=[]
 for row:Dictionary in state.ends:
  var id:String=row.id
  var present:Dictionary=door._row(id)
  if not present.is_empty() and ids[id]==live.instances.get(id):
   if not _row_equal(row,Profile._row(present)):return {}
  else:
   if not historical:return {}
   # A recycled logical index really describes a different threshold.
   # The immutable historical witness allows reconstruction only.
   var child:Node=door.get_node_or_null(NodePath(id))
   if is_instance_valid(child) and (present.is_empty() or child!=present.body):return {}
   creating.append(id)
 for row:Dictionary in door.ends:
  if not rows.has(row.id) or ids[row.id]!=live.instances[row.id]:
   if not historical:return {}
   removing.append(row.id)
 return {"state":state.duplicate(true),"instances":ids.duplicate(true),"creating":creating,"removing":removing,"lazy_root":lazy_root}
static func prepare(door:Node,plan:Dictionary)->Dictionary:
 var made:Dictionary={}
 for row:Dictionary in plan.state.ends:
  if row.id not in plan.creating:continue
  var end:=_native_row(row)
  var body:StaticBody3D=door._build_end(end,row.target)
  if not is_instance_valid(body):
   for previous:Dictionary in made.values():previous.body.free()
   return {}
  made[row.id]=end
 var r:Dictionary=door.inventory.records.get(Door.ID,{})
 return {"made":made,"parked":{},"old_root":door.root_row.duplicate(),"old_ends":door.ends.duplicate(),"old_shape":r.collider.shape if not r.is_empty() else null,"old_col_pos":r.collider.position if not r.is_empty() else Vector3.ZERO,"parked_root":false,"new_root":false}
static func _park_root(door:Node,row:Dictionary):
 var r:Dictionary=door.inventory.records[Door.ID]
 r.model.reparent(r.body,false);r.model.transform=r.floor_transform
 row.body.remove_child(row.art)
 for col:CollisionShape3D in row.rails:row.body.remove_child(col)
static func _attach_root(door:Node,row:Dictionary):
 var r:Dictionary=door.inventory.records[Door.ID]
 row.body.add_child(row.art)
 for col:CollisionShape3D in row.rails:row.body.add_child(col)
 r.model.reparent(row.hinge,false)
 r.model.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*Door.SCALE),Vector3(.40,.12*Door.SCALE,0.));r.model.show()
static func install(door:Node,plan:Dictionary,tx:Dictionary):
 var state:Dictionary=plan.state
 # Caller retired held models only after preflight; it must not park a
 # tool out of the hinge after we install an anchored root.
 if not door.root_row.is_empty() and state.root.is_empty():
  _park_root(door,door.root_row);tx.parked_root=true;door.root_row={}
 elif door.root_row.is_empty() and not state.root.is_empty():
  var r:Dictionary=door.inventory.records[Door.ID]
  if r.model.get_parent()!=r.body:r.model.reparent(r.body,false)
  r.collider.shape=BoxShape3D.new();r.collider.shape.size=Vector3(.89,1.30,.20);r.collider.position=Vector3.UP*.65
  door.root_row=_native_row(state.root);door.root_row.body=r.body
  door._model(door.root_row,r.model);tx.new_root=true
 elif not door.root_row.is_empty() and not state.root.is_empty():
  door.root_row=door.root_row.duplicate()
  door.root_row.location=state.root.location;door.root_row.point=Profile._pt(state.root.point)
 var ends:Dictionary={}
 for row:Dictionary in door.ends:
  if row.id not in plan.removing:ends[row.id]=row;continue
  tx.parked[row.id]=row;door.remove_child(row.body)
 for id:String in plan.creating:
  var row:Dictionary=tx.made[id];door.add_child(row.body);row.body.global_position=row.point;ends[id]=row
 door.ends.clear()
 for row:Dictionary in state.ends:door.ends.append(ends[row.id])
static func apply(door:Node,data:Dictionary):
 var state:Dictionary=data.state;door.known=state.known.duplicate(true);door.target=state.target
 if not state.root.is_empty():door.root_row.target=state.root.target
 for i in state.ends.size():door.ends[i].target=state.ends[i].target
static func matches(door:Node,data:Dictionary)->bool:
 var live:=capture(door)
 if live.is_empty() or not _topology_equal(live.state,data.state) or not _target_equal(live.state,data.state) or live.instances.size()!=data.instances.size():return false
 for id:String in data.instances:
  if not live.instances.has(id):return false
  if (live.instances[id]==data.instances[id])==(id in data.creating):return false
 return true
static func rollback(door:Node,tx:Dictionary):
 if tx.new_root:
  var new_row:Dictionary=door.root_row
  _park_root(door,new_row)
  new_row.art.free()
  for col:CollisionShape3D in new_row.rails:col.free()
 if tx.parked_root:_attach_root(door,tx.old_root)
 door.root_row=tx.old_root
 if tx.old_shape!=null:
  var r:Dictionary=door.inventory.records[Door.ID];r.collider.shape=tx.old_shape;r.collider.position=tx.old_col_pos
 for row:Dictionary in tx.made.values():
  door.remove_child(row.body);row.body.free()
 for row:Dictionary in tx.parked.values():
  door.add_child(row.body);row.body.global_position=row.point
 door.ends.assign(tx.old_ends)
static func finish(tx:Dictionary):
 if tx.parked_root:
  tx.old_root.art.free()
  for col:CollisionShape3D in tx.old_root.rails:col.free()
 for row:Dictionary in tx.parked.values():row.body.free()
