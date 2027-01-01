extends RefCounted
## Canonical planar impulse of a CharacterBody. Walking and the external
## impulse are independently damped, but the actual collision solver moves
## the single body with their sum. No camera movement, velocity debt or
## post-physics position modification.
const DECEL:=6.4
const MAX_SPEED:=2.8
var velocity:=Vector3.ZERO
var applied:=Vector3.ZERO
var knockdown:=preload("res://mechanics/window_knockdown_3d.gd").new()
func active()->bool:return velocity.length_squared()>.0001 or applied.length_squared()>.0001 or knockdown.active()
func transient_active()->bool:return active() or knockdown.balance>.01
func add(delta_v:Vector3,body:CharacterBody3D=null,model:Node3D=null,stage:Node3D=null)->bool:
 if not delta_v.is_finite():return false
 var dv:=Vector3(delta_v.x,0.,delta_v.z)
 var toppled:=knockdown.add_shear(dv,body,model,stage)
 if toppled or knockdown.active():velocity=(velocity+dv).limit_length(maxf(MAX_SPEED,velocity.length()))
 return toppled
func before_drive(body:CharacterBody3D,dt:float):
 # Remove only the previous contribution before the normal walk controller.
 # The remaining body velocity already includes the ordinary slide solve.
 body.velocity-=applied
 knockdown.tick(dt)
 applied=Vector3.ZERO
 velocity*=exp(-DECEL*dt)
 if velocity.length_squared()<.0001:velocity=Vector3.ZERO
func add_to_body(body:CharacterBody3D):
 applied=velocity
 body.velocity+=applied
func after_sweep(body:CharacterBody3D):
 # Keep real wall tangents, remove only the blocked component. Never
 # preserve a hidden push into a wall for the next physical step.
 if applied.is_zero_approx():return
 var projected:=applied
 for i in body.get_slide_collision_count():
  var normal:=body.get_slide_collision(i).get_normal()
  if absf(normal.y)>.65:continue
  normal.y=0.;normal=normal.normalized()
  if projected.dot(normal)<0.:projected=projected.slide(normal)
 applied=projected;velocity=projected
func clear(body:CharacterBody3D,preserve_total_velocity:=false):
 if not preserve_total_velocity:body.velocity-=applied
 velocity=Vector3.ZERO;applied=Vector3.ZERO;knockdown.clear()
