extends RefCounted
## Perception, not illumination or existence. This contract is reusable for
## emots, monuments and later interdimensional dinosaurs at any location.
const REVEAL_RANGE := 290.0

static func perceived(eyes_open: bool, channel: bool, same_location: bool, distance: float, line_clear: bool, ordinary_view: bool = true) -> bool:
	return eyes_open and channel and same_location and distance <= REVEAL_RANGE and line_clear and ordinary_view

# A dinosaur recognizes actual perception, not an ordinary eye-open state,
# the camera, or a GLOW module. Its caller owns pathing, contact and damage.
# Losing sight ends directed pursuit; the physical body never disappears.
class DinosaurAttention:
	var pursuing := false
	var last_known := Vector2.INF
	func sample(perception: bool, hero: Vector2) -> void:
		pursuing = perception
		if perception:
			last_known = hero
		else:
			last_known = Vector2.INF
