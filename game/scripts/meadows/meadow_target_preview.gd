extends Node2D
## Independent layer: no recoloring or filtering changes to the creature itself.
const OutlineShader = preload("res://assets/meadows_slice/fx/target_preview.gdshader")
const FoxShader = preload("res://assets/meadows_slice/characters/fox/secondary_motion.gdshader")

var _ink := ShaderMaterial.new()
var _bounds := Rect2()


func _init() -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ink.shader = OutlineShader
	material = _ink
	hide()


func present(art: Sprite2D, color: Color) -> void:
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture == null:
		hide()
		return
	if get_parent() != art:
		reparent(art, false)
	var bounds := art.get_rect()
	# Leave space outside the sprite for the stroke even when it is tightly cropped.
	var canvas := art.get_global_transform_with_canvas().affine_inverse()
	var margin := 5.0 * maxf(canvas.x.length(), canvas.y.length())
	var paint := bounds.grow(margin)
	if paint != _bounds:
		_bounds = paint
		queue_redraw()
	var tex_rect := Rect2(Vector2.ZERO, art.texture.get_size())
	if art.region_enabled:
		tex_rect = art.region_rect
	elif art.hframes > 1 or art.vframes > 1:
		var frame_size := tex_rect.size / Vector2(art.hframes, art.vframes)
		tex_rect = Rect2(Vector2(art.frame_coords) * frame_size, frame_size)
	var size := art.texture.get_size()
	_ink.set_shader_parameter(&"pose", art.texture)
	_ink.set_shader_parameter(&"local_rect", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	_ink.set_shader_parameter(&"texture_rect", Vector4(tex_rect.position.x / size.x, tex_rect.position.y / size.y, tex_rect.size.x / size.x, tex_rect.size.y / size.y))
	_ink.set_shader_parameter(&"mirror_axes", Vector2(float(art.flip_h), float(art.flip_v)))
	_ink.set_shader_parameter(&"ink", comic_ink(color))
	var painted := art.material as ShaderMaterial
	var animated := painted != null and painted.shader == FoxShader
	_ink.set_shader_parameter(&"fox_motion", animated)
	if animated:
		_ink.set_shader_parameter(&"motion", Vector3(
			painted.get_shader_parameter(&"tail_phase"), painted.get_shader_parameter(&"tail_amount"),
			painted.get_shader_parameter(&"sniff")))
	show()


static func comic_ink(rain_color: Color) -> Color:
	# Keep the rain's hue and cadence, but use saturated ink instead of a glow.
	return Color.from_hsv(rain_color.h, lerpf(rain_color.s, 1.0, .66), .99)


func _draw() -> void:
	if _bounds.has_area():
		draw_rect(_bounds, Color.WHITE)
