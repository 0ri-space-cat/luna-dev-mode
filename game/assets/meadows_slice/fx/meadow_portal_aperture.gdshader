shader_type canvas_item;
render_mode unshaded;

uniform sampler2D destination : hint_default_black, filter_linear, repeat_disable;
uniform vec4 rim : source_color = vec4(0.44, 0.81, 1.0, 1.0);
uniform bool has_view = false;
uniform bool paired = false;
uniform float phase = 0.0;
uniform float flash = 0.0;

float cloud_lobe(vec2 p, vec2 center, vec2 size) {
	return 1.0 - smoothstep(0.47, 1.0, length((p - center) / size));
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.4;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float aa = max(fwidth(radius), 0.005);
	float inside = 1.0 - smoothstep(0.918 - aa, 0.918 + aa, radius);
	float core = 1.0 - smoothstep(0.965 - aa, 0.965 + aa, abs(radius - 0.951) + 0.909);
	float hairline = 1.0 - smoothstep(0.016, 0.016 + aa, abs(radius - 0.953));
	float halo = exp(-24.0 * abs(radius - 0.956));
	float highlight = pow(max(0.0, cos(angle + 1.20)), 12.0) * 0.75
		+ pow(max(0.0, cos(angle - 1.65)), 23.0) * 0.42;
	float thread = pow(max(0.0, cos(angle * 2.0 - phase * 1.25)), 22.0) * 0.31;
	vec3 horizon = mix(vec3(0.086, 0.22, 0.42), vec3(0.24, 0.58, 0.81), clamp(p.y * 0.60 + 0.48, 0.0, 1.0));
	float cloud = max(cloud_lobe(p, vec2(-0.49, 0.19), vec2(0.57, 0.22)),
		max(cloud_lobe(p, vec2(-0.19, 0.29), vec2(0.56, 0.15)),
			cloud_lobe(p, vec2(0.51, 0.52), vec2(0.63, 0.23))));
	vec3 sky = mix(horizon, vec3(0.64, 0.82, 0.91), cloud * 0.34);
	vec3 vista = has_view ? texture(destination, p * 0.5 + 0.5).rgb : sky;
	if (!paired) {
		vista = mix(vec3(0.060, 0.092, 0.171), vista, 0.38 + radius * 0.15);
	}
	float bevel = smoothstep(0.62, 0.91, radius) * 0.20;
	vec3 edge = rim.rgb + vec3(0.25, 0.47, 0.64) * clamp(highlight + thread + flash, 0.0, 1.0);
	vec3 color = mix(vista * (1.0 - bevel), edge, clamp(hairline + core * 0.12 + halo * 0.18, 0.0, 0.93));
	float alpha = clamp(inside + hairline * 0.87 + halo * (paired ? 0.27 : 0.17), 0.0, 1.0);
	COLOR = vec4(color, alpha);
}
