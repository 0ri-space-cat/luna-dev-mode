extends "res://alpha2d/scripts/skeleton/fauna_body_2d.gd"


func can_edit_parameter(key: String) -> bool:
	return key == "asleep" or super.can_edit_parameter(key)
