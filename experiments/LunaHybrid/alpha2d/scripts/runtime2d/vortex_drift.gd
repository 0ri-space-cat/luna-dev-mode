extends RefCounted
## P06 motion shared by Adventure and the temporary Meadows pocket.
static func advance(current: Vector2, input: Vector2, brake: bool, delta: float) -> Vector2:
	var target := Vector2.ZERO if brake else input.limit_length()
	var rate := 10.0 if brake else (2.6 if input.is_zero_approx() else 4.8)
	return current.lerp(target, 1.0 - exp(-rate * delta))
