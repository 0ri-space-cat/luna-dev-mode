// Both the image and the rune aperture use the same SVG viewbox transform.
uniform float lens_zoom : hint_range(1.0, 6.6) = 1.0;

vec2 prism_asset_uv(vec2 uv, vec2 size) {
	float art_aspect = 1332.0 / 1181.0;
	float base_height = max(size.y * 0.96, size.x * 0.53 / art_aspect);
	vec2 art_size = vec2(art_aspect, 1.0) * base_height * lens_zoom;
	return (uv - vec2(0.50, 0.52)) * size / art_size + vec2(mix(0.50, 0.465, smoothstep(1.0, 6.6, lens_zoom)), 0.50);
}

float prism_asset_bounds(vec2 uv) {
	return step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
}
