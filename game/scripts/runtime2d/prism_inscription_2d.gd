extends Node2D
## World-mounted, lens-only text. This node displays a parameter, it does not
## mutate it, register a console command, or reveal geometry.
const Runes = preload("res://scripts/runtime2d/latin_runes_2d.gd")
const Lens = preload("res://assets/meadows_slice/fx/prism_rune_mask.gdshader")
const PaneWindow = preload("res://assets/meadows_slice/fx/prism_lens_window.svg")
const INK := Color.WHITE
const LENS_OPEN_SECONDS := 0.19
const HALO_RADIUS := 0.82
@export var parameter_id := ""
## The accessible side of the supporting surface in the occlusion plane.
@export var sight_offset := Vector2.ZERO
@export_range(0.35, 2.0, 0.05) var glyph_scale := 1.0
var _encoded := ""
var _age := 0.0


func _ready() -> void:
	hide()
	set_process(false)
	var mask := ShaderMaterial.new()
	mask.shader = Lens
	mask.set_shader_parameter(&"pane_window", PaneWindow)
	material = mask
	_encoded = Runes.encode(parameter_id)
	if _encoded.is_empty():
		push_warning("Missing or unsupported Prism inscription at %s" % get_path())


func sight_point() -> Vector3:
	var planar := to_global(sight_offset)
	return Vector3(planar.x, planar.y, 8.0)


func present(lens_active: bool, unobstructed: bool, zoom: float, center: Vector2, tilt: float) -> void:
	if lens_active and unobstructed:
		material.set_shader_parameter(&"lens_zoom", zoom)
		material.set_shader_parameter(&"lens_center", center)
		material.set_shader_parameter(&"lens_tilt", tilt)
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
	var alpha := smoothstep(0.0, LENS_OPEN_SECONDS, _age)
	var wobble := Vector2(sin(_age * 13.0) * 0.36, cos(_age * 18.0) * 0.28)
	var phase := fposmod(_age, 1.71)
	var glitch := smoothstep(.83, .87, phase) * (1.0 - smoothstep(.92, .99, phase))
	var start := Vector2(-Runes.encoded_width(_encoded, glyph_scale) * .5, -14.0 * glyph_scale) + wobble
	var glow := alpha * (0.12 + 0.045 * (0.5 + 0.5 * sin(_age * TAU / 2.35)))
	for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		Runes.draw_encoded(self, _encoded, start + axis * HALO_RADIUS, Color(INK, glow), glyph_scale)
	if glitch > 0.0:
		# A brief sub-pixel double projection, white only. Text remains legible.
		Runes.draw_encoded(self, _encoded, start + Vector2(1.35, -0.65), Color(INK, glitch * alpha * .20), glyph_scale)
	Runes.draw_encoded(self, _encoded, start, Color(INK, alpha * (0.94 - glitch * .07)), glyph_scale)
