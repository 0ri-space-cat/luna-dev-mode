shader_type canvas_item;
render_mode unshaded;

// The plate and the world-space glyphs share the same screen aperture.
// Pixel distance keeps the glass bevel even on viewports of different ratios.
uniform bool glass_plate = false;
uniform float lens_strength : hint_range(0.0, 1.0) = 1.0;

float edge_distance(vec2 a, vec2 b, vec2 p) {
	vec2 edge = b - a;
	vec2 relative = p - a;
	return (edge.x * relative.y - edge.y * relative.x) / length(edge);
}

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = SCREEN_UV * size;
	vec2 top_left = vec2(0.026, 0.037) * size;
	vec2 top_right = vec2(0.975, 0.037) * size;
	vec2 point = vec2(0.507, 0.966) * size;
	float left_edge = edge_distance(point, top_left, p);
	float right_edge = edge_distance(top_right, point, p);
	float top_edge = edge_distance(top_left, top_right, p);
	float d = min(top_edge, min(left_edge, right_edge));
	float inside = smoothstep(-0.75, 0.75, d);
	if (glass_plate) {
		float rim = exp(-abs(d) * 0.83);
		float bevel = inside * exp(-abs(d - 4.0) * 0.45);
		float wash = 0.023 + 0.028 * pow(1.0 - SCREEN_UV.y, 2.0);
		float reflection_axis = SCREEN_UV.x - 0.40 * SCREEN_UV.y;
		float reflection = exp(-abs(reflection_axis - 0.31) * 23.0)
			* smoothstep(0.62, 0.94, 1.0 - SCREEN_UV.y);
		float opacity = inside * (wash + 0.035 * reflection) + 0.42 * rim + 0.13 * bevel;
		vec3 glass = mix(vec3(0.66, 0.91, 1.0), vec3(0.97, 0.95, 1.0), smoothstep(0.15, 0.78, SCREEN_UV.x));
		COLOR = vec4(glass, min(opacity, 0.52) * lens_strength);
	} else {
		// The HUD is on a different CanvasLayer. Only actual rune pixels are masked.
		COLOR.a *= inside;
	}
}
