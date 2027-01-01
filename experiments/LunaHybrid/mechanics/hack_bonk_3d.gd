extends RefCounted
## Physical wand tap and the projected system equivalent. Input remains
## immediate; an editor is committed only at the actual contact pose.
const RAISE:=.14
const SWING:=.13
const HIT:=RAISE+SWING
const MAX_APPROACH:=.78
const CONTACT_TOLERANCE:=.115
var game:Node
var pose:Dictionary={}
var hit_distance:=INF
var hit_point:=Vector3.INF
var active:=false
var age:=0.
var approach_age:=0.
var near:=false
var hit_ready:=false
var hit_failed:=false
func setup(g:Node):game=g
func reset():
 pose.clear();hit_distance=INF;hit_point=Vector3.INF;active=false;age=0.;approach_age=0.;near=false;hit_ready=false;hit_failed=false
func physical(row:Dictionary)->bool:return row.get("kind","") in ["body","tool","food","door","wand_upgrade"]
func begin():
 reset();active=true
func _shape_point(c:CollisionShape3D,from:Vector3)->Vector3:
 var q:Vector3=c.to_local(from);var shape:Shape3D=c.shape;var p:=Vector3.ZERO
 if shape is CapsuleShape3D:
  var h:=maxf(0.,shape.height*.5-shape.radius)
  var center:=Vector3(0.,clampf(q.y,-h,h),0.)
  var dir:=center.direction_to(q)
  if dir.is_zero_approx():dir=Vector3.RIGHT
  p=center+dir*shape.radius
 elif shape is SphereShape3D:
  var dir:=q.normalized();p=(Vector3.RIGHT if dir.is_zero_approx() else dir)*shape.radius
 elif shape is BoxShape3D:
  var b:Vector3=shape.size*.5;p=q.clamp(-b,b)
 elif shape is CylinderShape3D:
  var plane:=Vector2(q.x,q.z).limit_length(shape.radius)
  p=Vector3(plane.x,clampf(q.y,-shape.height*.5,shape.height*.5),plane.y)
 else:return Vector3.INF
 return c.to_global(p)
func contact(row:Dictionary)->Vector3:
 var w:Node=game.world;var girl:Node3D=w.girl
 var kind:String=row.get("kind","")
 if kind in ["self_e","self_mouse"]:
  # The top of the right-hand side of the hat near the actual crown.
  var hat:Transform3D=girl.rig.get_bone_global_pose(girl.joints.HatRoot)
  return girl.to_global(hat.origin+hat.basis*Vector3(.18,.18,.015))
 if physical(row):
  var body:Node3D=row.get("body")
  if not is_instance_valid(body):return Vector3.INF
  var origin:Vector3=w.player.global_position+Vector3.UP*.52*w.physical_size
  var best:=Vector3.INF;var gap:=INF
  for c:CollisionShape3D in body.find_children("*","CollisionShape3D",true,false):
   if c.disabled or c.shape==null:continue
   var p:=_shape_point(c,origin)
   if p.is_finite() and p.distance_squared_to(origin)<gap:gap=p.distance_squared_to(origin);best=p
  return best
 if kind in ["cursor","hud"]:
  var point:Vector2=row.get("point",Vector2.INF)
  if not point.is_finite():return Vector3.INF
  var cam:Camera3D=w.camera
  var depth:float=-cam.to_local(girl.to_global(Vector3(.18,.88,.12))).z
  if kind=="cursor":
   # A cursor is a screen target, not a world-space plane. Pick the
   # visible ray's closest contact to the shoulder for high points.
   var shoulder:Vector3=girl.to_global(girl.rig.get_bone_global_pose(girl.joints.ShoulderR).origin)
   var ray:Vector3=cam.project_ray_normal(point)
   var at:Vector3=cam.project_position(point,depth)
   var nearest:=at+ray*ray.dot(shoulder-at)
   var nearest_depth:float=-cam.to_local(nearest).z
   var high:=smoothstep(.15,.43,at.y-shoulder.y)
   depth=lerpf(depth,nearest_depth,high)
  return cam.project_position(point,depth)
 return Vector3.INF
func drive(row:Dictionary,dt:float)->Vector2:
 if not active or not physical(row):return Vector2.ZERO
 if row.kind=="wand_upgrade" and float(row.elapsed)<float(row.duration)-.95:return Vector2.ZERO
 var p:=contact(row)
 if not p.is_finite():hit_failed=true;return Vector2.ZERO
 var origin:Vector3=game.world.player.global_position
 var offset:=Vector2(p.x-origin.x,p.z-origin.z)
 var threshold:float=.41*game.world.physical_size
 if offset.length()>threshold and approach_age<MAX_APPROACH:
  approach_age+=dt;near=false
  return offset.normalized()*clampf((offset.length()-threshold)*7.,.25,1.)
 near=true
 return Vector2.ZERO
func present(row:Dictionary,dt:float)->bool:
 if not active:return false
 var kind:String=row.get("kind","")
 var target:=contact(row)
 if not target.is_finite():hit_failed=true;return false
 hit_point=target
 var elapsed:float=row.get("elapsed",0.)+dt
 var duration:float=row.get("duration",0.)
 var raise_amount:=0.;var swing_amount:=0.
 if kind=="wand_upgrade":
  var lead:float=3. if row.get("first_secret",false) else .5
  if elapsed<lead:return false
  raise_amount=smoothstep(lead,duration-.35,elapsed);swing_amount=smoothstep(duration-SWING,duration,elapsed)
 elif physical(row):
  if not near:age=minf(RAISE,age+dt)
  else:age=minf(HIT,age+dt)
  raise_amount=smoothstep(0.,RAISE,age);swing_amount=smoothstep(RAISE,HIT,age)
 elif kind=="self_e" or kind=="self_mouse":
  var lead:float=3. if row.get("first_secret",false) else .50
  if elapsed<lead:return false
  var raise_end:float=duration-1.25
  raise_amount=smoothstep(lead,raise_end,elapsed)
  swing_amount=smoothstep(duration-.25,duration,elapsed)
 elif kind in ["hud","cursor"]:
  if elapsed<duration-HIT:return false
  raise_amount=smoothstep(duration-HIT,duration-SWING,elapsed)
  swing_amount=smoothstep(duration-SWING,duration,elapsed)
 else:return false
 if raise_amount<.001:return false
 # Turn to a readable camera-facing three-quarter stance; the actual
 # physical target remains in the allowed facing cone. Self-bonk faces
 # the player so the right-hand wand clears the hat silhouette.
 if kind in ["self_e","self_mouse"]:
  game.world.girl.rotation.y=lerp_angle(game.world.girl.rotation.y,0.,minf(1.,dt*8.))
 elif physical(row):
  var delta:Vector3=target-game.world.player.global_position
  var heading:=atan2(delta.x,delta.z)
  var camera_bias:=clampf(wrapf(-heading,-PI,PI),-.78,.78)
  game.world.girl.rotation.y=lerp_angle(game.world.girl.rotation.y,heading+camera_bias,minf(1.,dt*12.))
 target=contact(row);hit_point=target
 pose=game.grip.hack_bonk_pose(game.world.girl,target,raise_amount,swing_amount,kind in ["self_e","self_mouse"],kind=="cursor")
 game.tool_blend=raise_amount;game.tool_show=0.
 if pose.has("tip"):
  hit_distance=Vector3(pose.tip).distance_to(target)
  if physical(row) and ((kind!="wand_upgrade" and age>=HIT-.0001) or (kind=="wand_upgrade" and elapsed>=duration-.0001)):
   hit_ready=hit_distance<=CONTACT_TOLERANCE*game.world.physical_size
   if not hit_ready:hit_failed=true
  elif not physical(row) and elapsed>=duration-.0001:
   # System targets are a genuine screen contact (same projected surface).
   if kind in ["hud","cursor"]:
    var screen:Vector2=game.world.camera.unproject_position(pose.tip)
    hit_ready=screen.distance_to(row.point)<=7.
   else:hit_ready=hit_distance<=CONTACT_TOLERANCE*game.world.physical_size
   if not hit_ready:hit_failed=true
 return true
