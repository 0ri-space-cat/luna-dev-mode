extends RefCounted
## Shared, world-space exposure for information painted onto a surface.
## Only physical emitters belong here; the bearer's private lighting, HUD,
## hack outline, prism, and glyph emission are never counted as light sources.
const GROUP := &"surface_illumination"
const NIGHT_AMBIENT := .12

static func outdoor_ambient(night_mix: float) -> float:
	return lerpf(1.0, NIGHT_AMBIENT, clampf(night_mix / .82, 0.0, 1.0))

static func contribution(light: PointLight2D, point: Vector2) -> float:
	if not is_instance_valid(light) or not light.enabled or not light.is_visible_in_tree() or light.energy <= 0.0:
		return 0.0
	var texture := light.texture as GradientTexture2D
	if texture == null or texture.gradient == null or texture.fill != GradientTexture2D.FILL_RADIAL:
		return 0.0
	# This is the same gradient, transform and scale that render the world light.
	# Evaluate in texture pixels, not in screen pixels or at the creature's feet.
	var texture_point := (light.to_local(point) - light.offset) / maxf(light.texture_scale, .001)
	var uv := texture_point / texture.get_size() + Vector2(.5,.5)
	var radius := (texture.fill_to - texture.fill_from).length()
	if radius <= .0001:
		return 0.0
	var distance := uv.distance_to(texture.fill_from) / radius
	if distance >= 1.0:
		return 0.0
	var color := texture.gradient.sample(distance) * light.color
	return color.a * color.get_luminance() * light.energy

static func sample(ambient: float, point: Vector2, sources: Array[Node]) -> float:
	var exposure := ambient
	for node: Node in sources:
		if node is PointLight2D:
			exposure += contribution(node, point)
	return clampf(exposure, 0.0, 1.0)
