extends "res://alpha2d/scripts/skeleton/entity_body_2d.gd"
## This emot's breathing supplies the valley draft while it sleeps by the vent.

func can_edit_parameter(key: String) -> bool:
	return key == "asleep" or super.can_edit_parameter(key)
