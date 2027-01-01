extends RefCounted
## Analytic underdamped spring. Keeping velocity on retarget makes slider
## scrubbing continuous, and render rate cannot change the path it follows.
const MASS := 1.0
const STIFFNESS := 310.0
const DAMPING := 22.0

var value: float
var goal: float
var velocity := 0.0


func _init(initial: float) -> void:
	value = initial
	goal = initial


func step(delta: float) -> bool:
	var decay := DAMPING / (2.0 * MASS)
	var frequency := sqrt(STIFFNESS / MASS - decay * decay)
	var error := value - goal
	var phase := frequency * maxf(0.0, delta)
	var envelope := exp(-decay * maxf(0.0, delta))
	var cosine := cos(phase)
	var sine := sin(phase)
	value = goal + envelope * (error * cosine + (velocity + decay * error) / frequency * sine)
	velocity = envelope * (velocity * cosine - (decay * velocity + STIFFNESS / MASS * error) / frequency * sine)
	if absf(value - goal) > .0005 or absf(velocity) > .006:
		return false
	value = goal
	velocity = 0.0
	return true
