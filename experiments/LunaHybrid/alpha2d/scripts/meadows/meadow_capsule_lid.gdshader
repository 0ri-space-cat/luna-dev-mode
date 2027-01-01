shader_type canvas_item;
render_mode blend_premul_alpha;

uniform float openness : hint_range(0.0, 1.0) = 0.0;
uniform float handedness = 1.0;
varying vec4 ink;

void vertex() {
	// One draw surface, wide enough for the hinged lid at full opening.
	VERTEX *= 2.2;
	ink = COLOR;
}

vec2 rotate_point(vec2 p, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

float below_seam(vec2 p) {
	float seam = 0.572 - 0.105 * pow(abs((p.x - 0.49) * 2.0), 3.0);
	float latch = length((p - vec2(0.742, 0.562)) / vec2(0.166, 0.186));
	float edge = smoothstep(-0.002, 0.002, p.y - seam);
	return max(edge, 1.0 - smoothstep(0.992, 1.015, latch));
}

vec4 premultiplied_texel(vec4 c, vec2 p) {
	vec2 covered = step(vec2(0.0), p) * step(p, vec2(1.0));
	c.a *= covered.x * covered.y;
	return vec4(c.rgb * c.a, c.a);
}

void fragment() {
	vec2 aspect = vec2(1.0, TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y);
	vec2 at = (UV - vec2(0.5)) * 2.2 * aspect;
	// Transform each half backward into the same source texture. At rest the
	// two samples and their masks sum to exactly the original closed ball.
	vec2 top = rotate_point(at - vec2(-0.10 * handedness, -0.41) * openness,
		0.24 * handedness * openness) / aspect + vec2(0.5);
	vec2 bottom = rotate_point(at - vec2(0.025 * handedness, 0.064) * openness,
		-0.06 * handedness * openness) / aspect + vec2(0.5);
	vec4 upper = premultiplied_texel(texture(TEXTURE, clamp(top, vec2(0.0), vec2(1.0))), top) * (1.0 - below_seam(top));
	vec4 lower = premultiplied_texel(texture(TEXTURE, clamp(bottom, vec2(0.0), vec2(1.0))), bottom) * below_seam(bottom);
	// Composite in premultiplied space, preserving the painted seam while
	// closed and giving the hinged face priority where it overlaps.
	float lower_weight = min(1.0, (1.0 - upper.a) / max(0.0001, lower.a));
	vec4 paint = upper + lower * lower_weight;
	COLOR = vec4(paint.rgb * ink.rgb * ink.a, paint.a * ink.a);
}
