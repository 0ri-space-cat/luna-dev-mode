shader_type canvas_item;
render_mode unshaded;

uniform bool hovered = false;

// Remove the baked dark exterior edging without changing the purple fabric,
// golden clasps, or any of the internal linework of either bag frame.
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float edge = 1.0;
	for (int i = 0; i < 16; i++) {
		float angle = float(i) * TAU / 16.0;
		vec2 uv = UV + vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE * 5.1;
		vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
		edge = min(edge, texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).a * inside.x * inside.y);
	}
	float dark_ink = 1.0 - smoothstep(0.30, 0.47, max(tex.r, tex.g));
	float exterior = 1.0 - smoothstep(0.11, 0.82, edge);
	vec3 rgb = tex.rgb;
	float opacity = tex.a * (1.0 - exterior * dark_ink);
	if (hovered) {
		rgb = mix(rgb, vec3(1.0, 0.77, 0.96), 0.17 + 0.72 * exterior);
		opacity = mix(opacity, tex.a, 0.78 * exterior);
	}
	COLOR = vec4(rgb, opacity);
}
