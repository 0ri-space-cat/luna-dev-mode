extends Node2D
## Short transit and its interrupted route share the existing traveler and hub.

const Music = preload("res://alpha2d/scripts/runtime2d/flute_2d.gd")
const TRANSIT_SECONDS := 1.0
const WORLD_SECONDS := 6.0
const MELODY_SECONDS := 72.0

const SKY_FLASH_SECONDS := 0.42
const SKY_LANDING_SECONDS := 0.5
const SKY_DROP_HEIGHT := 44.0
const SKY_DESCENT_LIMIT := 2.5

enum Stage { IDLE, TRANSIT, DISCONNECTED, FALL, SKY_TRANSIT, SKY_DESCENT, SKY_LANDING }

var stage := Stage.IDLE
var elapsed := 0.0
var entry := Vector2.ZERO
var destination := Vector2.ZERO
var impulse := Vector2.ZERO
var source_portal := -1
var phrase := ""
var singing := false


func start(entry_point: Vector2, exit_point: Vector2, entry_impulse: Vector2, portal: int = -1) -> void:
	stage = Stage.TRANSIT
	elapsed = 0.0
	entry = entry_point
	destination = exit_point
	impulse = entry_impulse
	source_portal = portal


func disconnect_portals() -> void:
	if stage == Stage.TRANSIT:
		stage = Stage.DISCONNECTED
		elapsed = 0.0


func begin_fall(without_flute: bool) -> void:
	stage = Stage.FALL
	elapsed = 0.0
	phrase = ""
	singing = without_flute
	show()
	queue_redraw()


func reset() -> void:
	stage = Stage.IDLE
	elapsed = 0.0
	phrase = ""
	hide()


func enter_note(letter: String) -> bool:
	if stage != Stage.FALL or not Music.GLYPHS.has(letter):
		return false
	var melody: String = Music.PHRASES["M01"]
	phrase = (phrase + letter).right(melody.length())
	return elapsed >= MELODY_SECONDS and Music.resolve(phrase) == "M01"


func _draw() -> void:
	if stage != Stage.FALL:
		return
	var size := get_viewport_rect().size
	var darkness := clampf(elapsed / 1.2, 0.0, 1.0)
	var starlight := smoothstep(12.0, 54.0, elapsed)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.044, 0.13, darkness))
	for index in 58:
		var x := fposmod(index * 193.1, size.x)
		var y := fposmod(index * 83.7 - elapsed * (26.0 + index % 8), size.y)
		var brightness := starlight * (0.58 + 0.35 * sin(elapsed * 1.4 + index))
		draw_circle(Vector2(x, y), 1.0 + index % 4 * 0.35, Color(0.74, 0.68, 1.0, brightness))
	var luna := size * Vector2(0.5, 0.48) + Vector2(sin(elapsed * 1.6) * 16.0, cos(elapsed * 1.1) * 24.0)
	draw_circle(luna + Vector2(0, -15), 14.0, Color("#dfc8f7"))
	draw_polygon(PackedVector2Array([luna + Vector2(-17, -26), luna + Vector2(3, -48),
		luna + Vector2(16, -25), luna + Vector2(24, -22)]),
		PackedColorArray([Color("#9177c6")]))
	draw_line(luna + Vector2(-3, 2), luna + Vector2(4, 28), Color("#af8be9"), 14.0, true)
	draw_arc(luna + Vector2(2, -13 if elapsed < 54.0 else -11), 4.0,
		PI if elapsed < 54.0 else 0.0, TAU if elapsed < 54.0 else PI, 10, Color("#483266"), 1.5, true)
	var notes := Music.arrows(Music.PHRASES["M01"])
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(notes, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 31).x
	draw_string(font, Vector2((size.x - width) * 0.5, size.y * 0.14), notes,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 31, Color(0.76, 0.85, 1.0, smoothstep(42.0, MELODY_SECONDS, elapsed)))
