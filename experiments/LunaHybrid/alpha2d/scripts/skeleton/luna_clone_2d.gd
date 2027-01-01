extends "res://alpha2d/scripts/skeleton/entity_body_2d.gd"
## A lake duplicate can die as a physical body. It owns no profile or wand.

const SUBMERSION_SECONDS := 2.0
var _submerged_seconds := 0.0


func can_edit_parameter(key: String) -> bool:
	return key == "alive" or super.can_edit_parameter(key)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not get_parameter("alive"):
		return
	var water := _current_water()
	if water == null or can_swim() or water.submerged_fraction(position, motion.elevation, body_height()) < 0.98:
		_submerged_seconds = 0.0
		return
	_submerged_seconds += delta
	if _submerged_seconds >= SUBMERSION_SECONDS:
		set_parameter("alive", false)
