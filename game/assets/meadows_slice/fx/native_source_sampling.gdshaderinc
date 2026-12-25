// Source-resolution area sampling shared by UI, loose items and animated
// bodies. Before inclusion define native_sample_uv and native_sample_bounds.
// COLOR is not touched here. Every tap has alpha-weighted coverage, and
// atlas-cell boundaries are never crossed by the footprint.
vec2 native_dx = dFdx(native_sample_uv);
vec2 native_dy = dFdy(native_sample_uv);
float native_footprint = max(length(native_dx / TEXTURE_PIXEL_SIZE), length(native_dy / TEXTURE_PIXEL_SIZE));
// Establish the undistorted footprint first: crossing a glitch strip is
// intentionally a discontinuity, not an enormous blurred sample.
native_sample_uv = hack_distort_uv(native_sample_uv,native_sample_bounds);
vec4 native_original = vec4(0.0);
if (all(greaterThanEqual(native_sample_uv,native_sample_bounds.xy)) &&
	all(lessThanEqual(native_sample_uv,native_sample_bounds.zw))) {
	native_original = texture(TEXTURE,native_sample_uv);
}
vec4 native_color = native_original;
if (native_footprint > 1.0) {
	vec4 native_sum = vec4(0.0);
	int native_grid = 4;
	if (native_footprint > 8.0) native_grid = 8;
	float native_count = float(native_grid);
	for (int native_y = 0; native_y < 8; native_y++) {
		if (native_y >= native_grid) break;
		for (int native_x = 0; native_x < 8; native_x++) {
			if (native_x >= native_grid) break;
			vec2 native_tap_uv = native_sample_uv
				+ native_dx * ((float(native_x) + 0.5) / native_count - 0.5)
				+ native_dy * ((float(native_y) + 0.5) / native_count - 0.5);
			if (all(greaterThanEqual(native_tap_uv, native_sample_bounds.xy)) &&
				all(lessThanEqual(native_tap_uv, native_sample_bounds.zw))) {
				vec4 native_tap = texture(TEXTURE, native_tap_uv);
				native_sum += vec4(native_tap.rgb * native_tap.a, native_tap.a);
			}
		}
	}
	vec4 native_pm = mix(vec4(native_original.rgb * native_original.a, native_original.a),
		native_sum / (native_count * native_count), smoothstep(1.0, 2.0, native_footprint));
	native_color = vec4(native_pm.rgb / max(native_pm.a, 0.00001), native_pm.a);
}
