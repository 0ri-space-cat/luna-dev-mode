extends RefCounted
## Planar external magnetic impulse on the actual CharacterBody. It has
## its own physical drag, never a knockdown or a second actor.
const SPEED_LIMIT:=115.*.010625
var velocity:=Vector3.ZERO
var applied:=Vector3.ZERO
func active()->bool:return velocity.length_squared()>.0001 or applied.length_squared()>.0001
func add(dv:Vector3):
 if dv.is_finite():velocity=(velocity+Vector3(dv.x,0.,dv.z)).limit_length(maxf(SPEED_LIMIT,velocity.length()))
func before_drive(body:CharacterBody3D,dt:float):
 body.velocity-=applied;applied=Vector3.ZERO
 velocity*=exp(-(3. if body.is_on_floor() else .35)*dt)
 if velocity.length_squared()<.0001:velocity=Vector3.ZERO
func add_to_body(body:CharacterBody3D):
 applied=velocity;body.velocity+=applied
func after_sweep(body:CharacterBody3D):
 if applied.is_zero_approx():return
 var projected:=applied
 for i in body.get_slide_collision_count():
  var n:=body.get_slide_collision(i).get_normal()
  if absf(n.y)>.65:continue
  n.y=0.;n=n.normalized()
  if projected.dot(n)<0.:projected=projected.slide(n)
 applied=projected;velocity=projected
func clear(body:CharacterBody3D,preserve_total_velocity:=false):
 if not preserve_total_velocity:body.velocity-=applied
 velocity=Vector3.ZERO;applied=Vector3.ZERO
