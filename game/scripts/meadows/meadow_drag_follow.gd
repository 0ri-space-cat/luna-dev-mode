extends RefCounted
## Screen-space counterweight. Target is still the actual pointer; only
## presentation trails it. Bounded even if the pointer skips across the view.
const MAX_LAG := 13.0
const MAX_TILT := .13

var current := Vector2.ZERO
var target := Vector2.ZERO
var tilt := 0.0


func begin(at: Vector2) -> void:
	current = at
	target = at
	tilt = 0.0


func retarget(at: Vector2, scale: float) -> void:
	target = at
	current = target+(current-target).limit_length(MAX_LAG*scale)


func advance(dt: float, scale: float) -> void:
	var lag := current-target
	var lean := clampf(-lag.x/maxf(1.0,scale)*.011,-MAX_TILT,MAX_TILT)
	tilt = lerpf(tilt,lean,1.0-exp(-dt*20.0))
	current = current.lerp(target,1.0-exp(-dt*27.0))
