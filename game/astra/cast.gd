extends "res://scripts/meadows/meadow_fire_cast.gd"

func _show_cast_pose(world:Node,slot:int)->Vector2:
 var previous=super._show_cast_pose(world,slot)
 if not world.stage.visible or not world.stage.wand.visible:return previous
 world.stage.aim(_projected_aim)
 var point=world.stage.project(world.stage.star.global_position)
 return point-world.actor.position+Vector2(0,world.actor.motion.elevation)
