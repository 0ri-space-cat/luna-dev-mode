extends Node2D
## World-mounted, lens-only text. This node displays a parameter, it does not
## mutate it, register a console command, or reveal geometry.
const Runes = preload("res://scripts/runtime2d/latin_runes_2d.gd")
const INK := Color("ffe6a9")
const REVEAL_SECONDS := 0.32
const EDGE := Vector2(0.9, 0.0)
@export var parameter_id := ""
## A point on the accessible side of the supporting surface, in local planar
## coordinates. Unlike the artwork's height, this is in the occlusion plane.
@export var sight_offset := Vector2.ZERO
@export_range(0.35, 2.0, 0.05) var glyph_scale := 1.0
var _encoded := ""
var _age := 0.0


func _ready() -> void:
	hide()
	set_process(false)
	_encoded = Runes.encode(parameter_id)
	if _encoded.is_empty():
		push_warning("Missing or unsupported Prism inscription at %s" % get_path())


func sight_point() -> Vector3:
	var planar := to_global(sight_offset)
	return Vector3(planar.x, planar.y, 8.0)


func present(lens_active: bool, unobstructed: bool) -> void:
	var shown := lens_active and unobstructed and not _encoded.is_empty()
	if shown == visible:
		return
	if shown:
		_age = 0.0
	visible = shown
	set_process(shown)
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	if _encoded.is_empty():
		return
	var start := Vector2(-Runes.encoded_width(_encoded, glyph_scale) * .5, -14.0 * glyph_scale)
	var glow := 0.13 + 0.07 * (0.5 + 0.5 * sin((_age - REVEAL_SECONDS) * TAU / 2.8))
	if _age >= REVEAL_SECONDS:
		# The finished strokes do not flicker or move. Only their aura breathes.
		_draw_mark(_encoded, start, 1.0, glow)
		return
	var point := start
	var phase := _age / REVEAL_SECONDS
	for i in _encoded.length():
		var mark := _encoded[i]
		var charge := smoothstep(0.0, 0.20, phase - 0.70 * float(i) / maxf(1.0, float(_encoded.length() - 1)))
		if charge > 0.0:
			_draw_mark(mark, point, charge, glow + sin(charge * PI) * .22)
			# One short positional echo around the advancing sweep, no colored
			# fringes and no changing letters. Disable once the mark is readable.
			if charge > 0.20 and charge < 0.76 and i % 2 == 0:
				Runes.draw_encoded(self, mark, point + Vector2(2.2, -0.75) * glyph_scale,
					Color(INK, 0.16 * sin(charge * PI)), glyph_scale)
		point.x += Runes.encoded_width(mark, glyph_scale)


func _draw_mark(text: String, at: Vector2, alpha: float, glow: float) -> void:
	for offset: Vector2 in [EDGE, -EDGE, EDGE.orthogonal(), -EDGE.orthogonal()]:
		Runes.draw_encoded(self, text, at + offset, Color(INK, glow * alpha), glyph_scale)
	Runes.draw_encoded(self, text, at, Color(INK, alpha), glyph_scale)
