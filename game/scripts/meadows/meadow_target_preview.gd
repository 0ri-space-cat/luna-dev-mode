extends Node2D
## Independent layer: no recoloring or filtering changes to the creature itself.
const OutlineShader = preload("res://assets/meadows_slice/fx/target_preview.gdshader")
const BloomShader = preload("res://assets/meadows_slice/fx/creature_glow_bloom.gdshader")
const GlowDistance = preload("res://scripts/meadows/meadow_glow_distance.gd")
const FoxShader = preload("res://assets/meadows_slice/characters/fox/secondary_motion.gdshader")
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


func present_glow(art: Sprite2D, body_scale: float) -> void:
	# Pixel-space glow follows the same exact pose registration as the
	# selection contour, including flipped cels, region bounds and tail motion.
	_ink.set_shader_parameter(&"glow_mode",true)
	var radius := clampf(11.8 * pow(maxf(.5,body_scale),.34),8.5,23.0)
	present_fixed(art,Color("#fff1b7"),radius,.28)


func present_bloom(art: Sprite2D, body_scale: float, darkness: float) -> void:
	if _ink.shader != BloomShader: _ink.shader = BloomShader
	var night := smoothstep(.03,.82,darkness)
	var spread := lerpf(14.0,43.0,night)
	var radius := clampf(spread * pow(maxf(.5,body_scale),.38),10.0,76.0)
	var canvas_bounds: Rect2=art.get_global_transform_with_canvas()*art.get_rect()
	radius=minf(radius,maxf(2.0,minf(canvas_bounds.size.x,canvas_bounds.size.y)*.72))
	# Daylight keeps its palette; at night the silhouette emits visible,
	# soft warm light into the immediate scenery around it.
	var strength := lerpf(.16,.96,night)
	present_fixed(art,Color(1.0,.9,.6,strength),radius,.28)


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
	if _ink.shader == BloomShader:
		var field:=GlowDistance.for_pose(art.texture,tex_rect)
		if field.is_empty():
			hide()
			return
		_ink.set_shader_parameter(&"distance_field",field.texture)
		_ink.set_shader_parameter(&"field_rect",field.uv_rect)
		_ink.set_shader_parameter(&"field_source_size",field.source_size)
		_ink.set_shader_parameter(&"distance_limit",field.distance_limit)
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
