shader_type canvas_item;
render_mode unshaded;
#include "res://assets/meadows_slice/fx/prism_aperture.gdshaderinc"

uniform sampler2D world_screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float lens_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec3 edges = prism_edges(uv, size);
	float d = min(edges.x, min(edges.y, edges.z));
	float inside = prism_aperture(edges);
	vec3 scene = texture(world_screen, uv).rgb;
	float rose = smoothstep(0.16, 0.91, uv.x - 0.12 * uv.y);
	vec3 tint = mix(vec3(0.33, 0.58, 1.0), vec3(1.0, 0.52, 0.95), rose);
	float light = dot(scene, vec3(0.24, 0.62, 0.14));
	vec3 dyed = mix(tint * 0.32, mix(tint, vec3(0.97), 0.16), pow(light, 0.8));
	float white_rune = smoothstep(0.78, 0.985, min(scene.r, min(scene.g, scene.b)));
	vec3 glass = mix(scene, dyed, (0.56 + 0.11 * rose) * (1.0 - white_rune * 0.96));


	// Thicker lower and right bevels reinterpret the handheld Prism icon.
	float border = min(edges.x * 0.74, min(edges.y * 0.77, edges.z));
	float bevel = inside * (1.0 - smoothstep(2.2, 8.5, border));
	float seam = exp(-abs(d - 2.2) * 0.84) * inside;
	float edge = exp(-abs(d) * 0.78);
	vec3 iridescence = mix(vec3(0.62, 0.95, 1.0), vec3(1.0, 0.73, 0.93), smoothstep(0.2, 0.91, uv.x));
	glass = mix(glass, iridescence, 0.48 * bevel + 0.45 * seam);
	float streak = exp(-abs((uv.x - 0.43 + 0.53 * uv.y) - 0.04) * 21.0)
		* (1.0 - smoothstep(0.20, 0.67, uv.y)) * inside;
	glass = mix(glass, vec3(0.88, 0.95, 1.0), 0.11 * streak * (1.0 - white_rune));
	vec3 result = mix(scene, glass, inside);
	result = mix(result, mix(iridescence, vec3(0.98), 0.48), 0.50 * edge);
	COLOR = vec4(result, lens_strength * max(inside, edge));
}
