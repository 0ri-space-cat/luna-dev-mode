extends RefCounted
## K1 high dry viewpoint and K5 optional personal-observation crossing.
const SHELF_STEPS := [
	{"bounds": Rect2(2415, 875, 65, 60), "height": 6.0, "walk_up": true},
	{"bounds": Rect2(2415, 825, 65, 65), "height": 12.0, "walk_up": true},
	{"bounds": Rect2(2350, 795, 130, 45), "height": 18.0, "walk_up": true},
]
const HIGH_VIEW := Vector2(2385, 818)
# Fixed shell fragment on the dry exterior K3 bank, separate from collectable shells.
const M06_SHELL := Vector2(2734, 730)
const BRIDGE_ID := "BRIDGE_II_COAST_GROTTO"
const BRIDGE := {"bounds": Rect2(3035, 865, 90, 55), "height": 0.0, "safe": false, "feature_id": BRIDGE_ID}
const LOWER := {"bounds": Rect2(3010, 850, 145, 85), "height": -18.0, "safe": false}
const LANDING := Rect2(3115, 845, 80, 95)
const VIEW := Vector2(3160, 895)


static func grotto_contains(point: Vector2) -> bool:
	return BRIDGE["bounds"].has_point(point) or LOWER["bounds"].has_point(point) or LANDING.has_point(point)


static func shelf_contains(point: Vector2) -> bool:
	for surface in SHELF_STEPS:
		if surface["bounds"].has_point(point):
			return true
	return false


static func draw_on(canvas: Node2D) -> void:
	for surface in SHELF_STEPS:
		canvas.draw_rect(surface["bounds"], Color("b1a491"))
		canvas.draw_rect(surface["bounds"], Color("827f78"), false, 1.5)
	canvas.draw_rect(LOWER["bounds"], Color("566c77"))
	canvas.draw_rect(LANDING, Color("91a3a2"))
	for point in [Vector2(3038, 867), Vector2(3038, 917), Vector2(3120, 867), Vector2(3120, 917)]:
		canvas.draw_circle(point, 3.0, Color("d6e6df"))
	canvas.draw_string(ThemeDB.fallback_font, HIGH_VIEW + Vector2(-22, 5), "Полка")


static func draw_m06_on(canvas: Node2D, reading: String) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([M06_SHELL + Vector2(-10, 4), M06_SHELL + Vector2(-8, -6),
		M06_SHELL + Vector2(0, -12), M06_SHELL + Vector2(9, -7), M06_SHELL + Vector2(12, 4)]), Color("c2b5a2"))
	for index in 4:
		canvas.draw_line(M06_SHELL + Vector2(-7 + index * 4, -4), M06_SHELL + Vector2(1, 4),
			Color("9b8e86"), 1.0, true)
	if not reading.is_empty():
		canvas.draw_string(ThemeDB.fallback_font, M06_SHELL + Vector2(-36, -22), reading,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("a3e0ff"))
		canvas.draw_circle(M06_SHELL + Vector2(0, -16), 2.5, Color("a3e0ff"))
		canvas.draw_line(M06_SHELL + Vector2(2, -16), M06_SHELL + Vector2(2, -24), Color("a3e0ff"), 1.3, true)
