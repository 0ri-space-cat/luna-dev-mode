extends RefCounted
## The two authored physical maples are reconstructed by the actual scene;
## the portable contract can move/repaint/resize only a fully rooted one.
## Running/settling trees still refuse a checkpoint rather than lose state.
const Maple=preload("res://world/maple_organic.gd")
static func _pt(v:Variant)->Vector3:
 if not v is Array or v.size()!=3:return Vector3.INF
 for k in v:
  if not (k is int or k is float) or not is_finite(float(k)):return Vector3.INF
 return Vector3(v[0],v[1],v[2])
static func _vec(p:Vector3)->Array:return [p.x,p.y,p.z]
static func default_state(world:Node)->Dictionary:
 var rows:Dictionary={}
 for id:String in world.maples:
  var b:Node3D=world.maples[id];rows[id]={"position":_vec(b.authored_position),"size":1.,"goal":1.,"spring":0.,"hue":0.}
 return rows
static func capture(world:Node)->Dictionary:
 var rows:Dictionary={}
 for id:String in world.maples:
  var b:Node3D=world.maples[id]
  if not b.quiet_root():return {}
  rows[id]={"position":_vec(b.global_position),"size":b.current_size,"goal":b.requested_size,"spring":b.spring_speed,"hue":b.hue}
 return rows
static func _number(x:Variant,low:float,high:float)->bool:return (x is int or x is float) and is_finite(float(x)) and float(x)>=low and float(x)<=high
static func valid(world:Node,rows:Variant)->bool:
 if not rows is Dictionary or rows.size()!=world.maples.size() or not rows.keys().all(func(k):return world.maples.has(k)):return false
 for id:String in rows:
  var r:Variant=rows[id]
  if not r is Dictionary or r.size()!=5 or not _number(r.get("size"),.6998,1.3002) or not _number(r.get("goal"),.7,1.3) or absf(float(r.size)-float(r.goal))>=.0001 or not _number(r.get("spring"),-.001,.001) or not _number(r.get("hue"),0.,1.):return false
  var p:=_pt(r.get("position"))
  if not p.is_finite() or p.x>20. or p.y< -2. or p.y>20.:return false
 return true
static func geometry(core:RefCounted,rows:Dictionary,planned:Array[Dictionary],excluded:Array[RID])->bool:
 for id:String in rows:
  var b:Node3D=core.w.maples[id];var r:Dictionary=rows[id];var p:=_pt(r.position)
  var stage:Node3D=core.w.lake.meadow
  if not stage.is_walkable(p) or stage.in_water(p) or absf(stage.height_at(Vector2(p.x,p.z),-99.)-p.y)>.075:return false
  var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.15,p-Vector3.UP*.15,1);var hit:Dictionary=core.w.get_world_3d().direct_space_state.intersect_ray(ray)
  if hit.is_empty() or hit.normal.y<.7 or absf(float(hit.position.y)-p.y)>.075:return false
  var factor:=Maple.BASE_SCALE*float(r.size);var shape:=CapsuleShape3D.new();shape.radius=b.stem_radius*factor;shape.height=1.48*factor
  var center:=p+Vector3(.06,.74,0.)*factor+Vector3.UP*.018
  var bounds:=AABB(center-Vector3(shape.radius,shape.height*.5,shape.radius),Vector3(shape.radius*2.,shape.height,shape.radius*2.))
  if not core._add_geometry(planned,shape,Transform3D(Basis.IDENTITY,center),bounds,excluded):return false
 return true
static func restore_staging(world:Node,rows:Dictionary)->bool:
 if not world.gameplay.get_meta(&"profile_import_staging",false) or not valid(world,rows):return false
 for id:String in rows:
  var b:Node3D=world.maples[id];var r:Dictionary=rows[id]
  if not b.quiet_root():return false
  b.global_position=_pt(r.position);b.velocity=Vector3.ZERO;b.requested_size=float(r.goal);b.current_size=float(r.size);b.spring_speed=float(r.spring);b.set_tree_hue(float(r.hue));b._apply_size();b.reset_physics_interpolation()
 return true
