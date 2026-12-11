shader_type canvas_item;
render_mode unshaded;

// Independently draw light behind the original artwork, never recolor its fill or ink.
// Art shadows stay below the coverage threshold, so the band follows the actual sticker.
uniform sampler2D sticker_art : source_color, filter_linear;
uniform vec2 art_size = vec2(116.0, 112.0);
uniform vec4 glow_ink : source_color = vec4(0.82, 0.51, 1.0, 1.0);
uniform bool soft_only = false;
const float PAD = 11.0;

float coverage(vec2 p) {
	vec2 inside = step(vec2(0.0), p) * step(p, vec2(1.0));
	return smoothstep(0.48, 0.83, texture(sticker_art, clamp(p, vec2(0.0), vec2(1.0))).a) * inside.x * inside.y;
}

void fragment() {
	vec2 p = (UV * (art_size + 2.0 * PAD) - PAD) / art_size;
	float inside = coverage(p);
	float close = inside;
	float medium = inside;
	float far = inside;
	for (int i = 0; i < 16; i++) {
		float angle = float(i) * TAU / 16.0;
		vec2 ray = vec2(cos(angle), sin(angle)) / art_size;
		close = max(close, coverage(p + 3.2 * ray));
		medium = max(medium, coverage(p + 6.3 * ray));
		far = max(far, coverage(p + 9.2 * ray));
	}
	if (soft_only) {
		// Feather the diary glow across more radii rather than drawing a second rim.
		float halo = 0.0;
		for (int i = 0; i < 20; i++) {
			float angle = float(i) * TAU / 20.0;
			vec2 ray = vec2(cos(angle), sin(angle)) / art_size;
			halo += 0.52 * coverage(p + 3.5 * ray);
			halo += 0.31 * coverage(p + 6.0 * ray);
			halo += 0.17 * coverage(p + 9.0 * ray);
		}
		COLOR = vec4(vec3(0.93, 0.71, 1.0), clamp(halo * 0.076, 0.0, 0.60) * (1.0 - inside));
	} else {
		float alpha = (0.56 * close + 0.23 * medium + 0.08 * far) * (1.0 - inside);
		vec3 rgb = mix(glow_ink.rgb, vec3(1.0, 0.93, 1.0), 0.71 * close);
		COLOR = vec4(rgb, alpha * glow_ink.a);
	}
}
