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
  if not b.quiet_root() and not b.portable_motion():return {}
  rows[id]={"position":_vec(b.global_position),"size":b.current_size,"goal":b.requested_size,"spring":b.spring_speed,"hue":b.hue}
  if b.rig_active:
   var f:RefCounted=b.gait.living_face
   rows[id].motion={"alive":b.alive,"anchor":_vec(b.anchor),"heading":b.heading,"age":b.alive_time,"reorient":b.reorient_timer,"velocity":_vec(b.velocity),"speed":b.gait_speed,"blend":b.gait.blend,"phase":b.gait.phase,"direction":_vec(b.gait.direction),"face":{"gaze":[f.gaze.x,f.gaze.y],"clock":f.clock,"awake":f.awake_clock,"next":f.next_blink,"start":f.blink_start,"was_alive":f.alive_before}}

 return rows
static func _number(x:Variant,low:float,high:float)->bool:return (x is int or x is float) and is_finite(float(x)) and float(x)>=low and float(x)<=high
static func valid(world:Node,rows:Variant)->bool:
 if not rows is Dictionary or rows.size()!=world.maples.size() or not rows.keys().all(func(k):return world.maples.has(k)):return false
 for id:String in rows:
  var r:Variant=rows[id]
  if not r is Dictionary or r.size() not in [5,6] or (r.size()==6 and not r.has("motion")) or not _number(r.get("goal"),.7,1.3) or not _number(r.get("hue"),0.,1.):return false
  var p:=_pt(r.get("position"))
  if not p.is_finite() or p.x>20. or p.y< -2. or p.y>20.:return false
  if r.has("motion"):
   if not _number(r.get("size"),.68,1.32) or not _number(r.get("spring"),-20.,20.) or not _motion_valid(r.motion,p):return false
  elif not _number(r.get("size"),.6998,1.3002) or absf(float(r.size)-float(r.goal))>=.0001 or not _number(r.get("spring"),-.001,.001):return false
 return true
static func _motion_valid(m:Variant,p:Vector3)->bool:
 if not m is Dictionary or m.size()!=11 or not m.get("alive") is bool or m.get("heading") not in [-1.,1.] or not _number(m.get("age"),0.,1.e9) or not _number(m.get("reorient"),0.,.5) or not _number(m.get("speed"),0.,20.) or not _number(m.get("blend"),0.,1.) or not _number(m.get("phase"),0.,.9999999999999999):return false
 if not m.alive and float(m.blend)<=0.:return false
 var a:=_pt(m.get("anchor"));var v:=_pt(m.get("velocity"));var d:=_pt(m.get("direction"))
 if not a.is_finite() or a.x>20. or a.distance_to(p)>5. or not v.is_finite() or absf(v.x)>10. or absf(v.y)>2. or absf(v.z)>5. or not d.is_finite() or absf(d.y)>.001 or absf(d.z)>.001 or d.length()>1.001:return false
 var f:Variant=m.get("face")
 if not f is Dictionary or f.size()!=6 or not f.get("was_alive") is bool or not f.get("gaze") is Array or f.gaze.size()!=2 or not _number(f.gaze[0],-1.,1.) or not _number(f.gaze[1],-1.,1.) or not _number(f.get("clock"),0.,1.e9) or not _number(f.get("awake"),0.,1.e9) or not _number(f.get("next"),0.,1.e9) or not _number(f.get("start"),-10.,1.e9):return false
 return float(f.next)>=float(f.clock) and float(f.start)<=float(f.clock) and f.was_alive==m.alive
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
  if r.has("motion"):b.restore_motion_staging(r.motion)
 return true
