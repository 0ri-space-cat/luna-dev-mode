extends RefCounted
## Ordinary physical Lake birth navigation only. All floor samples and
## clearance queries are made against the actual resident scene. Never
## move a body by transform, change the collider, or drive through blockers.
const STEP:=.19
const MAX_SLOPE:=.68
const LOOKAHEAD:=.34
const MAX_ACCEL:=55.
const MAX_ROUTE_PROBES:=180
const MAX_BIRTH_PROBES:=280
static func _floor(cave:Node3D,at:Vector3)->Dictionary:
 if not at.is_finite() or not cave.is_walkable(at):return {}
 var q:=PhysicsRayQueryParameters3D.create(Vector3(at.x,1.8,at.z),Vector3(at.x,-2.,at.z),1)
 var hit:=cave.get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or not cave.collision_bodies.has(hit.collider) or (hit.normal as Vector3).y<MAX_SLOPE:return {}
 return hit
static func wet_support(cave:Node3D,at:Vector3)->bool:
 if not at.is_finite() or not cave.is_walkable(at):return false
 var floor_y:float=cave.height_at(Vector2(at.x,at.z),-99.)
 return floor_y> -2. and cave.in_water(Vector3(at.x,floor_y,at.z))
static func probe(cave:Node3D,at:Vector3,shape:CapsuleShape3D,exclude:Array[RID])->Dictionary:
 var hit:=_floor(cave,at)
 if hit.is_empty():return {}
 var foot:Vector3=hit.position;var normal:Vector3=hit.normal
 # A capsule cannot walk with half of its support outside the authored
 # bank or over a vertical discontinuity. Check its footprint as well.
 for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
  var side:=_floor(cave,foot+dir*shape.radius*.80)
  if side.is_empty() or absf(float(side.position.y)-foot.y)>shape.radius*.75+.045:return {}
 var lift:=.055+shape.radius*(1.-normal.y)/maxf(normal.y,.6)
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,foot+Vector3.UP*(shape.height*.5+lift));q.collision_mask=2|4|8;q.exclude=exclude;q.margin=.008
 if not cave.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return {}
 return {"foot":foot,"normal":normal}
static func _segment(cave:Node3D,from:Vector3,to:Vector3,shape:CapsuleShape3D,exclude:Array[RID],include_start:=true,budget:Dictionary={})->Array[Vector3]:
 var path:Array[Vector3]=[];var distance:=Vector2(from.x-to.x,from.z-to.z).length()
 var count:=maxi(1,ceili(distance/minf(STEP,maxf(.075,shape.radius*.65))))
 if count>96:return []
 var prior:=Vector3.INF
 for i in range(0 if include_start else 1,count+1):
  if not budget.is_empty():
   if int(budget.left)<=0:return []
   budget.left-=1
  var row:=probe(cave,from.lerp(to,float(i)/float(count)),shape,exclude)
  if row.is_empty():return []
  var foot:Vector3=row.foot
  if prior.is_finite() and absf(foot.y-prior.y)>maxf(.065,Vector2(foot.x-prior.x,foot.z-prior.z).length()*.84):return []
  path.append(foot);prior=foot
 return path
static func route(cave:Node3D,start:Vector3,exit:Vector3,shape:CapsuleShape3D,exclude:Array[RID],budget:Dictionary={})->Array[Vector3]:
 if budget.is_empty():budget={"left":MAX_ROUTE_PROBES}
 # Deterministic bounded direct and dogleg alternatives, always validated
 # along the entire actual floor, not just the two endpoints.
 for offset:float in [0.,.48,-.48,.96,-.96,1.44,-1.44]:
  if int(budget.left)<=0:return []
  budget.left-=1
  var end:=exit+Vector3.RIGHT*offset
  var goal:=probe(cave,end,shape,exclude)
  if goal.is_empty() or wet_support(cave,goal.foot):continue
  var direct:=_segment(cave,start,goal.foot,shape,exclude,true,budget)
  if not direct.is_empty():return direct
  for bend:float in [.54,-.54,1.08,-1.08]:
   var middle:=start.lerp(goal.foot,.5)+Vector3.RIGHT*bend
   if int(budget.left)<=0:return []
   var first:=_segment(cave,start,middle,shape,exclude,true,budget)
   if first.is_empty():continue
   var second:=_segment(cave,first.back(),goal.foot,shape,exclude,false,budget)
   if not second.is_empty():first.append_array(second);return first
 return []
static func intercepted(b:RigidBody3D,game:Node)->bool:
 return b.held or b.hand_carried or b.mounted or b.freeze or b.in_stasis() or b.earth_encased or b.frozen>0. or not bool(b.get_parameter("alive")) or bool(b.get_parameter("asleep")) or b.get_parameter("control_source")!="NONE" or b.has_meta("flora_rooted") or b.has_meta("alchemy_rooted") or b.has_meta("water_bubble") or b.has_meta("alchemy_sink_active") or b.has_meta("alchemy_ghost_active") or game.direct_hack.dragging_subject(b)
static func _flat(v:Vector3)->Vector3:return Vector3(v.x,0.,v.z)
static func _brake(b:RigidBody3D):
 b.sim_force(-_flat(b.sim_velocity()).limit_length(2.)*b.mass*18.)
static func drive(cave:Node3D,state:Dictionary,b:RigidBody3D,dt:float):
 var shape:CapsuleShape3D=b.collider.shape
 var exclude:Array[RID]=[b.get_rid()]
 var path:Array=state.get("route",[]);var index:int=state.get("index",0)
 state.retry=maxf(0.,float(state.get("retry",0.))-dt)
 state.probe_due=maxf(0.,float(state.get("probe_due",0.))-dt)
 while index<path.size() and _flat(b.global_position-path[index]).length()<.24:index+=1
 if index>=path.size():path=[]
 if path.is_empty():
  if state.retry>0.:_brake(b);return
  path=route(cave,b.global_position,state.exit,shape,exclude);index=0;state.retry=.35
  if path.is_empty():state.route=[];state.index=0;_brake(b);return
  while index<path.size()-1 and _flat(b.global_position-path[index]).length()<.24:index+=1
  state.probe_due=0.
 state.route=path;state.index=index
 var goal:Vector3=path[index]
 # Look ahead a small, still physically sampled distance; avoid a
 # stop/start at every closely spaced node. Never skip a blocked bend.
 for i in range(index+1,path.size()):
  if _flat(b.global_position-path[i]).length()>LOOKAHEAD:break
  goal=path[i]
 if state.probe_due<=0.:
  # The born body may have been resized or another body moved into its
  # corridor after birth. Revalidate actual next segment before driving.
  if _segment(cave,b.global_position,goal,shape,exclude).is_empty():
   state.route=[];state.index=0;state.retry=.12;_brake(b);return
  state.probe_due=.08
 var heading:=_flat(goal-b.global_position).normalized()
 if heading.is_zero_approx():_brake(b);return
 var velocity:=_flat(b.sim_velocity());var speed:=clampf(float(b.drive_speed())*.9,.78,1.65)
 var forward:=velocity.dot(heading)
 state.stall=clampf(float(state.get("stall",0.))+(dt if forward<.20 else -dt*2.),0.,.8)
 var support:=_floor(cave,b.global_position)
 if support.is_empty():return
 var n:Vector3=support.normal
 # Bounded physical acceleration over a real traversable grade. The
 # adaptive component offsets measured static drag and uphill load only
 # when progress is slow. It cannot change gravity, collision or pose.
 var grav:=float(ProjectSettings.get_setting("physics/3d/default_gravity",19.))*absf(float(b.get_parameter("gravity_scale"))*b.gravity_multiplier)
 var grade:=maxf(0.,-_flat(n).dot(heading)/maxf(n.y,.6))
 var friction:=b.physics_material_override.friction if b.physics_material_override!=null else .5
 var traction:=minf(24.,grav*(friction+grade)*smoothstep(.10,.48,float(state.stall)))
 var acceleration:Vector3=(heading*speed-velocity)*30.+heading*traction
 b.sim_force(acceleration.limit_length(MAX_ACCEL)*b.mass)
