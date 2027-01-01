extends RefCounted
## F6 ecd0804: simulation-tick acceleration, independent of pointer event rate.
const SPEED_CAP:=3200.
const JOLT_CAP:=240.
static func sample(speed:Vector2,motion:Vector2,dt:float)->Vector2:
 return speed.lerp((motion/maxf(.001,dt)).limit_length(SPEED_CAP),1.-exp(-dt*24.))
static func jolt(before:Vector2,after:Vector2)->Vector2:return (before-after)*.78
