extends RefCounted
## F6 balance threshold and timing, in personal simulation seconds.
## A pose belongs to the same grounded body. No life/role mutation.
const Stage=preload("res://world/hybrid_stage.gd")
const LENGTH:=1.12
const FALL_END:=.28
const RISE:=.32
var balance:=0.
var age:=0.
var remaining:=0.
var side:=1.
var yaw:=0.
var local_direction:=Vector3.RIGHT
func active()->bool:return remaining>.00001
func clear():
 balance=0.;age=0.;remaining=0.
func tick(dt:float):
 balance=move_toward(balance,0.,dt*115.)
 if not active():return
 age+=dt;remaining=maxf(0.,remaining-dt)
 if not active():age=0.
func _clear_side(body:PhysicsBody3D,model:Node3D,stage:Node3D,direction:Vector3)->bool:
 # The standing collider stays unchanged (original F6 rule); the chosen
 # visual landing must also fit real dry floor and static wall geometry.
 var axis:=Vector3(direction.x,0.,direction.z).normalized()
 var foot:=body.global_position
 var extent:=model.global_basis.x.length()*(1. if body is CharacterBody3D else .68)
 for offset:float in [-.63,0.,1.32]:
  var point:=foot+axis*offset*extent
  if not stage.is_walkable(point) or stage.in_water(point):return false
 for y:float in [.16,.38]:
  var a:=foot+Vector3.UP*y
  var q:=PhysicsRayQueryParameters3D.create(a-axis*.65*extent,a+axis*1.35*extent,1|8)
  q.exclude=[body.get_rid()]
  if not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty():return false
 return true
func add_shear(dv:Vector3,body:PhysicsBody3D,model:Node3D,stage:Node3D)->bool:
 if not is_instance_valid(body) or not is_instance_valid(model) or not is_instance_valid(stage):return false
 var shear:=Vector2(dv.x,dv.z).length()/Stage.UNIT
 balance=minf(200.,balance+maxf(0.,shear-24.)*.85)
 if active():
  if shear>70.:
   if remaining<RISE:age=FALL_END
   remaining=maxf(remaining,.72)
  return false
 var grounded:bool=body.is_on_floor() if body is CharacterBody3D else bool(body.get("grounded"))
 if not grounded or stage.in_water(body.global_position) or balance<=86. or shear<=38.:return false
 # Fall in the actual ground-plane impulse direction. The pelvis axis
 # must depend on world direction, not the current character yaw: a
 # sideways screen jolt must not be foreshortened into an upright pose.
 var direction:=Vector3(dv.x,0.,dv.z).normalized()
 if direction.is_zero_approx():return false
 if not _clear_side(body,model,stage,direction):
  direction=-direction
  if not _clear_side(body,model,stage,direction):return false
 local_direction=model.global_basis.orthonormalized().inverse()*direction
 local_direction.y=0.;local_direction=local_direction.normalized()
 var preferred:=signf(local_direction.x) if absf(local_direction.x)>.12 else signf(direction.x if absf(direction.x)>.03 else direction.z)
 side=1. if preferred==0. else preferred
 yaw=model.rotation.y;age=0.;remaining=LENGTH
 return true
func pose_weights()->Vector2:
 if not active():return Vector2.ZERO
 # x: sideways ground pose, y: knee/hand catch pose. The two
 # overlap smoothly, without flipping the model root or replacing art.
 if age<FALL_END:
  var fall:=smoothstep(.06,FALL_END,age)
  var catch_pose:=sin(PI*clampf(age/FALL_END,0.,1.))
  return Vector2(fall,catch_pose)
 if remaining>RISE:return Vector2(1.,0.)
 var rise:=1.-remaining/RISE
 return Vector2(1.-smoothstep(0.,.70,rise),sin(PI*clampf(rise,0.,1.)))
