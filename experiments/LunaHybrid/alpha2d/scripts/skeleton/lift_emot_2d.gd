extends "res://alpha2d/scripts/skeleton/entity_body_2d.gd"
## Natural flight for the platform carrier. A disabled pilot falls under the
## same gravity as other bodies, including changes made by the wand.

var piloting := false
var destination_height := 0.0


func can_fly() -> bool:
	return true


func _air_gravity(gravity: float) -> float:
	if not piloting or not _can_act():
		return super._air_gravity(gravity)
	var climb := clampf((destination_height - motion.elevation) * 3.0, -26.0, 26.0)
	return clampf((climb - motion.vertical_speed) * 9.0, -180.0, 175.0) * movement_multiplier()
