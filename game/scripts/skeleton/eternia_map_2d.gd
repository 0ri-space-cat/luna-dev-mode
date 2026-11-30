extends Control
## A schematic of the ordinary travel network. Its diagram coordinates do not
## grant a destination in the simulation.
const INK := Color("#ece8ff")
const BORDER := Color("#695c8a")
const ROUTE := Color("#afa0cc")
const PLAYER := Color("#ffd994")

var miniature := false
var landmarks: Dictionary = {}
var routes: Array = []
var discovered: Array[String] = []
var current := ""
var dragged := Vector2.INF


func show_places(known: Array[String], region: String) -> void:
	if discovered == known and current == region:
		return
	discovered.assign(known)
	current = region
	queue_redraw()


func _draw() -> void:
	var panel := Rect2(Vector2.ZERO, size)
	draw_rect(panel, Color("#24203a"))
	draw_rect(panel, BORDER, false, 2.0)
	var font := ThemeDB.fallback_font
	var title := "M  ·  Карта" if miniature else "Карта Этернии"
	draw_string(font, Vector2(12, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15 if miniature else 19, INK)
	var chart := _chart()
	for route in routes:
		if route[0] in discovered and route[1] in discovered:
			draw_line(_pin(chart, route[0]), _pin(chart, route[1]), ROUTE, 2.0, true)
	for id in discovered:
		var point := _pin(chart, id)
		if id == current:
			draw_arc(point, 8.0, 0.0, TAU, 20, PLAYER, 2.0, true)
		draw_circle(point, 4.0, PLAYER if id == current else INK)
		if not miniature:
			var label: String = landmarks[id][1]
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x
			var x := clampf(point.x - width * 0.5, 12.0, size.x - width - 12.0)
			draw_string(font, Vector2(x, point.y + 26.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, INK)
	if dragged.is_finite():
		draw_circle(dragged, 5.0, PLAYER)
	if not miniature:
		draw_string(font, Vector2(12, size.y - 12), "M / Esc — закрыть", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, INK)


func _pin(chart: Rect2, id: String) -> Vector2:
	return chart.position + chart.size * (landmarks[id][0] as Vector2)


func point_for(region: String) -> Vector2:
	return _pin(_chart(), region) if region in discovered else Vector2.INF


func region_at(pointer: Vector2) -> String:
	var closest := ""
	var distance := 15.0
	for region in discovered:
		var gap := pointer.distance_to(point_for(region))
		if gap < distance:
			closest = region
			distance = gap
	return closest


func show_drag(pointer: Vector2) -> void:
	dragged = pointer
	queue_redraw()


func _chart() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow_individual(-14, -36, -14, -38)
