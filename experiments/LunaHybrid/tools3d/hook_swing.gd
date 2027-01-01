extends RefCounted
## A damped angular pendulum. Pointer owns its pivot exactly; only the
## suspended presentation has inertia. No frame-rate-dependent position lag.
var pointer:=Vector2.ZERO
var impulse:=Vector2.ZERO
var angle:=Vector2.ZERO
var velocity:=Vector2.ZERO
func begin(at:Vector2):
 pointer=at;impulse=Vector2.ZERO;angle=Vector2.ZERO;velocity=Vector2.ZERO
func retarget(at:Vector2):
 if not at.is_finite():return
 var d:=at-pointer;pointer=at
 impulse+=Vector2(-d.y,d.x)*.032
 impulse=impulse.limit_length(9.)
func tick(dt:float):
 velocity=(velocity+impulse).limit_length(10.);impulse=Vector2.ZERO
 var elapsed:=minf(dt,.10)
 var count:=maxi(1,ceili(elapsed*120.));var step:=elapsed/float(count)
 for i in count:
  velocity+=(-angle*148.-velocity*13.)*step
  angle+=velocity*step
  angle=angle.clamp(Vector2(-.45,-.58),Vector2(.45,.58))
func rotation_in(camera_basis:Basis)->Basis:
 return camera_basis*Basis.from_euler(Vector3(angle.x,0.,-angle.y))*camera_basis.inverse()
