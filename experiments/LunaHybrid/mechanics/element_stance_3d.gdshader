shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 element_color : source_color = vec4(1.0, 0.6, 0.4, 1.0);
uniform float flow_phase = 0.0;
uniform float charge_strength = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// This is an optical aura, not a painted cloud or a tint on the hero.
	// y rises from the soles to a little above the hat; motion scrolls
	// only the light texture, not the extent or the silhouette of the aura.
	float y = 1.0 - UV.y;
	float center = 0.5 + 0.022 * sin(y * 10.0 - flow_phase * 6.283185);
	float x = abs(UV.x - center);
	float width = mix(0.34, 0.46, smoothstep(0.0, 0.36, y)) * mix(1.0, 0.45, smoothstep(0.67, 1.0, y));
	float edge = 1.0 - smoothstep(width * 0.20, width, x);
	float vertical = smoothstep(0.0, 0.14, y) * (1.0 - smoothstep(0.66, 0.99, y));
	float travel = y * 4.0 - flow_phase;
	float shimmer = 0.86 + 0.14 * sin(travel * 6.283185 + (UV.x - 0.5) * 5.0);
	float core = pow(edge, 1.7) * vertical;
	float body = edge * vertical * shimmer;
	// Small, sparse motes moving in the same upward direction. Soft edges
	// retain the luminous look at the small actual gameplay scale.
	vec2 grid = vec2(UV.x * 11.0, y * 15.0 - flow_phase * 3.75);
	vec2 cell = floor(grid);
	cell.y = mod(cell.y, 240.0);
	vec2 fleck = fract(grid) - vec2(0.28 + 0.44 * hash21(cell), 0.53);
	float mote = (1.0 - smoothstep(0.055, 0.15, length(fleck))) * step(0.76, hash21(cell + 17.0));
	mote *= edge * vertical;
	// The sunny meadow is already very bright. A saturated inner light
	// preserves the element identity there instead of leaving white fog.
	float low = min(element_color.r, min(element_color.g, element_color.b));
	float high = max(element_color.r, max(element_color.g, element_color.b));
	vec3 saturated = (element_color.rgb - vec3(low)) / max(0.01, high - low);
	vec3 luminous = mix(element_color.rgb, saturated, 0.38);
	vec3 tint = mix(luminous, vec3(1.0), core * 0.24 + mote * 0.52);
	float opacity = clamp(body * 0.74 + core * 0.17 + mote * 0.35, 0.0, 0.90);
	ALBEDO = tint;
	ALPHA = opacity * charge_strength;
}
