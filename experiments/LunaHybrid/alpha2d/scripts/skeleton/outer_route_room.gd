extends "res://alpha2d/scripts/skeleton/address_room.gd"
## In-world supports, movement bounds and physical interaction zones.

@export var travel_bounds: Rect2
@export var action_bounds: Rect2
@export var ghost_bounds: Rect2
@export var record_bounds: Rect2
@export var vortex_door_bounds: Rect2
var vortex_door_visible := false
@export var other_floors: Array[Rect2] = []


func support_surfaces() -> Array[Dictionary]:
	var supports := super.support_surfaces()
	for bounds in other_floors:
		supports.append({"bounds": bounds, "height": floor_height})
	return supports


func _draw() -> void:
	super._draw()
	if not vortex_door_visible or not vortex_door_bounds.has_area():
		return
	var feet := vortex_door_bounds.get_center()
	var frame := Rect2(feet - Vector2(16, 55), Vector2(32, 55))
	draw_rect(frame, Color("#353045"))
	draw_rect(frame, Color("#a6cbd5"), false, 2.0)
	draw_circle(frame.position + Vector2(25, 31), 2.0, Color("#f4d6a0"))
