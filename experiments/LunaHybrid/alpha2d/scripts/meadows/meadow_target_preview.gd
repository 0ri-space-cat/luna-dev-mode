extends Node2D
## Independent layer: no recoloring or filtering changes to the creature itself.
const OutlineShader = preload("res://alpha2d/assets/meadows_slice/fx/target_preview.gdshader")
const FoxShader = preload("res://alpha2d/assets/meadows_slice/characters/fox/secondary_motion.gdshader")
const STROKE_BASE_PX := 4.8
const STROKE_MAX_PX := 16.0

var _ink := ShaderMaterial.new()
var _bounds := Rect2()


func _init() -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ink.shader = OutlineShader
	material = _ink
	hide()


func present(art: Sprite2D, color: Color, body_scale: float) -> void:
	present_fixed(art, color, stroke_width(body_scale))


func present_spectral(art:Sprite2D,body_scale:float=1.0) -> void:
	_ink.set_shader_parameter(&"spectral_mode",true)
	present_fixed(art,Color.WHITE,clampf(4.0*sqrt(maxf(.1,body_scale)),1.4,4.0),.13)


func present_glow(art: Sprite2D, body_scale: float, night: float = 0.0) -> void:
	# A restrained emissive seam only. Real world illumination comes from
	# the physical lamp-style PointLight2D, not expansion of this contour.
	_ink.set_shader_parameter(&"glow_mode",true)
	var radius := clampf(3.8 * pow(maxf(.5,body_scale),.25),2.5,6.0)
	var alpha := lerpf(.35,.52,night)
	present_fixed(art,Color(1.0,.95,.75,alpha),radius,.28)


func present_fixed(art: Sprite2D, color: Color, radius: float, edge_softness := .15) -> void:
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture == null:
		hide()
		return
	if get_parent() != art:
		reparent(art, false)
	var bounds := art.get_rect()
	# Leave space outside the sprite for the stroke even when it is tightly cropped.
	var canvas := art.get_global_transform_with_canvas().affine_inverse()
	_ink.set_shader_parameter(&"stroke_width_px", radius)
	_ink.set_shader_parameter(&"edge_softness", edge_softness)
	var margin := (radius + 1.4) * maxf(canvas.x.length(), canvas.y.length())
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
	_ink.set_shader_parameter(&"ink", color)
	var painted := art.material as ShaderMaterial
	var animated := painted != null and painted.shader == FoxShader
	_ink.set_shader_parameter(&"fox_motion", animated)
	if animated:
		var phase: Variant = painted.get_shader_parameter(&"tail_phase")
		var amount: Variant = painted.get_shader_parameter(&"tail_amount")
		var sniff: Variant = painted.get_shader_parameter(&"sniff")
		_ink.set_shader_parameter(&"motion", Vector3(
			float(phase) if phase != null else 0.0, float(amount) if amount != null else 1.0,
			float(sniff) if sniff != null else 0.0))
	show()



static func stroke_width(body_scale: float) -> float:
	# Pixel-space width; larger creatures get a bolder line, not a halo.
	return minf(STROKE_MAX_PX, STROKE_BASE_PX * pow(maxf(1.0, body_scale), .56))


func _draw() -> void:
	if _bounds.has_area():
		draw_rect(_bounds, Color.WHITE)
