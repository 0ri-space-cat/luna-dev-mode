shader_type canvas_item;
render_mode unshaded;

uniform sampler2D map_art : source_color, filter_linear;
uniform vec4 ink : source_color = vec4(0.16, 0.095, 0.235, 1.0);

const float PAD = 0.036;
const float WIDTH = 0.025;

vec4 read_art(vec2 p) {
	vec2 inside = step(vec2(0.0), p) * step(p, vec2(1.0));
	return texture(map_art, clamp(p, vec2(0.0), vec2(1.0))) * inside.x * inside.y;
}

void fragment() {
	vec2 p = UV * (1.0 + 2.0 * PAD) - PAD;
	vec4 art = read_art(p);
	float rim = art.a;
	for (int i = 0; i < 12; i++) {
		float angle = float(i) * TAU / 12.0;
		vec2 sample_point = p + WIDTH * vec2(cos(angle), sin(angle));
		rim = max(rim, read_art(sample_point).a);
	}
	float alpha = art.a + (1.0 - art.a) * rim * ink.a;
	vec3 rgb = mix(ink.rgb, art.rgb, art.a / max(alpha, 0.001));
	COLOR = vec4(rgb, alpha);
}
