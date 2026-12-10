shader_type canvas_item;
render_mode unshaded;

// Contract the baked outer alpha by a fraction of a source pixel. The straps,
// ink inside the folds, colors and the clickable rectangle stay untouched.
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float edge = 1.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * TAU / 8.0;
		vec2 uv = UV + vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE * 0.22;
		vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
		edge = min(edge, texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).a * inside.x * inside.y);
	}
	COLOR = vec4(tex.rgb, min(tex.a, edge));
}
