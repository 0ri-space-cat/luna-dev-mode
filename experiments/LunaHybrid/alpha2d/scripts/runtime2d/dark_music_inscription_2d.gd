extends Node2D
## Existing flute notation painted on a physical surface with a luminous ink.
## Unlike a Prism inscription, its contrast depends on local illumination.
const Music = preload("res://alpha2d/scripts/runtime2d/flute_2d.gd")
const Light = preload("res://alpha2d/scripts/runtime2d/surface_illumination_2d.gd")
const SPACING := 15.0
const INK := Color("#a8f6ff")
const GLOW := Color("#54c6ff")
const DARK_BEGIN := .19
const DARK_END := .40

@export var melody_id := ""
@export var sight_offset := Vector2.ZERO
@export_range(.4, 2.0, .05) var glyph_scale := 1.0
var phrase := ""
var ink_alpha := PackedFloat32Array()

func _ready() -> void:
	phrase = str(Music.PHRASES.get(melody_id, "")).replace(" ", "")
	ink_alpha.resize(phrase.length())
	var luminous := CanvasItemMaterial.new()
	luminous.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = luminous
	hide()

func sight_point() -> Vector3:
	var planar := to_global(sight_offset)
	return Vector3(planar.x, planar.y, 8.0)

func glyph_position(index: int) -> Vector2:
	return Vector2((float(index) - (phrase.length() - 1) * .5) * SPACING, 0.0) * glyph_scale

func present(can_read: bool, ambient: float, sources: Array[Node], dt: float) -> void:
	if not can_read or phrase.is_empty():
		# Closed eyes, obstructed eyes or a different reality never show text.
		ink_alpha.fill(0.0)
		hide()
		return
	var any := false
	for i in phrase.length():
		var exposed := Light.sample(ambient, to_global(glyph_position(i)), sources)
		var target := 1.0 - smoothstep(DARK_BEGIN, DARK_END, exposed)
		ink_alpha[i] = move_toward(ink_alpha[i], target, dt * 5.0)
		any = any or ink_alpha[i] > .001
	visible = any
	if any: queue_redraw()

func _draw() -> void:
	for i in phrase.length():
		var a := ink_alpha[i]
		if a <= .001: continue
		var center := glyph_position(i)
		var dir: Vector2 = {"U":Vector2.UP,"D":Vector2.DOWN,"L":Vector2.LEFT,"R":Vector2.RIGHT}.get(phrase[i],Vector2.ZERO)
		var normal := Vector2(-dir.y,dir.x)
		var tip := center + dir * 5.6 * glyph_scale
		var base := center - dir * 4.8 * glyph_scale
		var corner := tip - dir * 4.1 * glyph_scale
		# Ink lies flat on the rock; a subtle optical fringe, no dark card,
		# floating UI plate, font hint or projection from the Prism.
		for width: float in [4.8, 3.0, 1.75]:
			var tint := Color(GLOW,.07*a) if width > 2.0 else Color(INK,.86*a)
			draw_line(base,tip,tint,width*glyph_scale,true)
			draw_polyline(PackedVector2Array([corner+normal*3.4*glyph_scale,tip,corner-normal*3.4*glyph_scale]),tint,width*glyph_scale,true)
