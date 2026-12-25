// Local fragment-body include: integrate the screen-pixel footprint of
// the exact source texture, alpha weighted, without using a custom sampler
// parameter (built-in TEXTURE is resolved by the canvas shader compiler).
vec2 ground_dx = dFdx(UV);
vec2 ground_dy = dFdy(UV);
float ground_footprint = max(length(ground_dx / TEXTURE_PIXEL_SIZE), length(ground_dy / TEXTURE_PIXEL_SIZE));
vec4 ground_native = texture(TEXTURE, UV);
vec4 ground_color = ground_native;
if (ground_footprint > 1.0) {
	vec4 ground_area = vec4(0.0);
	for (int ground_y = 0; ground_y < 4; ground_y++) {
		for (int ground_x = 0; ground_x < 4; ground_x++) {
			vec2 ground_uv = UV + ground_dx * ((float(ground_x) + 0.5) / 4.0 - 0.5) + ground_dy * ((float(ground_y) + 0.5) / 4.0 - 0.5);
			if (all(greaterThanEqual(ground_uv, vec2(0.0))) && all(lessThanEqual(ground_uv, vec2(1.0)))) {
				vec4 ground_tap = texture(TEXTURE, ground_uv);
				ground_area += vec4(ground_tap.rgb * ground_tap.a, ground_tap.a);
			}
		}
	}
	vec4 ground_premult = mix(vec4(ground_native.rgb * ground_native.a, ground_native.a), ground_area / 16.0, smoothstep(1.0, 2.0, ground_footprint));
	ground_color = vec4(ground_premult.rgb / max(ground_premult.a, 0.00001), ground_premult.a);
}
