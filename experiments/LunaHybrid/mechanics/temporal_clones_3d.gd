extends RefCounted
## Actual live clone registry for immutable world history, distinct from
## portable logical-only snapshots. Preserve surviving body/model identities.
const Profile=preload("res://mechanics/profile_clone_state_3d.gd")
const Clone=preload("res://mechanics/luna_clone.gd")
static func empty_state()->Dictionary:return {"state":Profile.empty_state(),"instances":{}}
static func capture(w:Node)->Dictionary:
 var state:=Profile.capture(w)
 if state.is_empty():return {}
 var instances:Dictionary={}
 for id:String in state.order:instances[id]=str(w.lake.clones[id].get_instance_id())
 return {"state":state,"instances":instances}
static func _index(id:String)->int:
 if id=="LUNA_LAKE_COPY":return 1
 return Profile._serial(id,"LUNA_PORTAL_COPY_" if id.begins_with("LUNA_PORTAL_COPY_") else "LUNA_LAKE_COPY_")
static func plan(w:Node,raw:Variant,lake_serial:Variant,historical:bool)->Dictionary:
 if not raw is Dictionary or raw.size()!=2 or not raw.get("instances") is Dictionary or not Profile.validate(raw.get("state"),lake_serial,w.lake.MAX_LUNA):return {}
 var state:Dictionary=raw.state;var instances:Dictionary=raw.instances
 if instances.size()!=state.rows.size() or not instances.keys().all(func(k):return state.rows.has(k)):return {}
 var seen:Dictionary={};var creating:Array[String]=[];var removing:Array[String]=[]
 for id:String in state.order:
  var witness:Variant=instances[id]
  if not witness is String or not witness.is_valid_int() or witness.to_int()<=0 or str(witness.to_int())!=witness or seen.has(witness):return {}
  seen[witness]=true
  var b:Node3D=w.lake.clones.get(id)
  if not is_instance_valid(b):
   if not historical or is_instance_valid(w.get_node_or_null(NodePath(id))):return {}
   creating.append(id)
  elif str(b.get_instance_id())!=witness or b.entity_id!=id or not Profile.calm(b):return {}
 for id:String in w.lake.clones:
  if state.rows.has(id):continue
  # Only an actual later birth is erased by rewind. No arbitrary roster
  # deletion or reuse of a logical ID from an unrelated timeline.
  var index:=_index(id)
  var limit:int=int(state.portal_serial) if id.begins_with("LUNA_PORTAL_COPY_") else int(lake_serial)
  if not historical or index<=limit:return {}
  removing.append(id)
 if not historical and (int(state.portal_serial)!=w.lake.portal_serial or state.order!=w.lake.clones.keys()):return {}
 return {"state":state.duplicate(true),"instances":instances.duplicate(true),"creating":creating,"removing":removing}
static func prepare(w:Node,plan:Dictionary)->Dictionary:
 var made:Dictionary={}
 for id:String in plan.creating:
  if is_instance_valid(w.get_node_or_null(NodePath(id))):
   for b:Node in made.values():b.free()
   return {}
  var r:Dictionary=plan.state.rows[id];var b:=Clone.new()
  b.setup(id,Profile.vec(r.position),Profile.vec(r.birth_exit),float(r.size),{"speed":float(r.speed),"gravity":float(r.gravity),"color":Color.html(r.color),"strength":float(r.strength)})
  b.process_mode=Node.PROCESS_MODE_DISABLED;made[id]=b
 return {"made":made,"parked":{},"order":w.lake.clones.keys().duplicate()}
static func _order(w:Node,order:Array):
 var rows:Dictionary={}
 for id:String in order:rows[id]=w.lake.clones[id]
 w.lake.clones=rows
static func install(w:Node,plan:Dictionary,tx:Dictionary):
 for id:String in plan.removing:
  var b:Node3D=w.lake.clones[id]
  tx.parked[id]={"body":b,"process":b.process_mode,"layer":b.collision_layer,"mask":b.collision_mask,"visible":b.visible}
  b.process_mode=Node.PROCESS_MODE_DISABLED;b.collision_layer=0;b.collision_mask=0;b.hide();w.lake.clones.erase(id)
 for id:String in plan.creating:
  var b:Node3D=tx.made[id];w.add_child(b);w.lake.clones[id]=b;b.process_mode=Node.PROCESS_MODE_INHERIT
 _order(w,plan.state.order)
static func apply(w:Node,plan:Dictionary):
 for id:String in plan.state.order:Profile.apply_row(w.lake.clones[id],plan.state.rows[id])
 w.lake.portal_serial=int(plan.state.portal_serial)
static func matches(w:Node,plan:Dictionary)->bool:
 if w.lake.clones.keys()!=plan.state.order or w.lake.portal_serial!=int(plan.state.portal_serial):return false
 for id:String in plan.state.order:
  var b:Node3D=w.lake.clones[id]
  if not is_instance_valid(b) or b.entity_id!=id or b.get_parent()!=w:return false
  if (str(b.get_instance_id())==plan.instances[id])==(id in plan.creating):return false
  if not Profile._matches(b,plan.state.rows[id]):return false
 return true
static func rollback(w:Node,tx:Dictionary):
 for id:String in tx.made:
  var b:Node3D=tx.made[id];w.lake.clones.erase(id);b.process_mode=Node.PROCESS_MODE_DISABLED;b.collision_layer=0;b.collision_mask=0;b.hide();b.queue_free()
 for id:String in tx.parked:
  var row:Dictionary=tx.parked[id];var b:Node3D=row.body
  w.lake.clones[id]=b;b.process_mode=row.process;b.collision_layer=row.layer;b.collision_mask=row.mask;b.visible=row.visible
 _order(w,tx.order)
static func finish(w:Node,tx:Dictionary):
 for row:Dictionary in tx.parked.values():
  var b:Node3D=row.body
  if is_instance_valid(b):
   w.gameplay.portals.locks.erase(b.get_instance_id());b.queue_free()
