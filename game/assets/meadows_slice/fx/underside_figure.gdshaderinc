uniform float underside_figure : hint_range(0.0, 1.0) = 0.0;

vec3 underside_pigment(vec3 base, vec2 screen_px) {
	float light = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 blue = mix(vec3(0.08, 0.23, 0.36), vec3(0.57, 0.93, 1.0), pow(light, 0.83));
	float band = 1.0 - smoothstep(0.12, 0.25, fract(screen_px.y * 0.20));
	return mix(base, blue + vec3(0.024, 0.066, 0.083) * band * smoothstep(0.18, 0.56, light), underside_figure);
}
