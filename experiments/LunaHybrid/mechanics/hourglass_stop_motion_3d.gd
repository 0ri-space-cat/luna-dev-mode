extends RefCounted
## A clock-owned physical hold distinct from magic stasis, capture or
## portal custody. The native collider remains present and its canonical
## linear/angular momentum is retained, not scaled through zero.
const KEY:=&"hourglass_stop_motion"
static func held(body:RigidBody3D)->bool:return body.has_meta(KEY)
static func owns(body:RigidBody3D)->bool:return held(body) and bool(body.get_meta(KEY).owned)
static func linear(body:RigidBody3D,pace:float)->Vector3:
 if held(body):return body.get_meta(KEY).linear
 return body.linear_velocity/pace if pace>0. else Vector3.ZERO
static func angular(body:RigidBody3D,pace:float)->Vector3:
 if held(body):return body.get_meta(KEY).angular
 return body.angular_velocity/pace if pace>0. else Vector3.ZERO
static func hold(body:RigidBody3D,old_pace:float):
 if held(body) and body.freeze:return
 # A separately released body (e.g. returned from a capsule during STOP)
 # obtains a fresh lease, not an earlier body's discarded momentum.
 var rate:=old_pace if old_pace>0. else 1.
 var was_free:=not body.freeze
 body.set_meta(KEY,{"linear":body.linear_velocity/rate,"angular":body.angular_velocity/rate,"owned":was_free})
 if was_free:
  body.freeze=true;body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
static func restore_stopped(body:RigidBody3D,v:Vector3,av:Vector3,can_own:bool):
 discard(body)
 body.set_meta(KEY,{"linear":v,"angular":av,"owned":can_own})
 if can_own:body.freeze=true
 body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
static func resume(body:RigidBody3D,pace:float,allow_ownership:=true):
 if not held(body):return
 var row:Dictionary=body.get_meta(KEY);discard(body)
 if row.owned and allow_ownership:
  body.freeze=false;body.sleeping=false
  body.linear_velocity=row.linear*pace;body.angular_velocity=row.angular*pace
static func discard(body:RigidBody3D):
 if held(body):body.remove_meta(KEY)
