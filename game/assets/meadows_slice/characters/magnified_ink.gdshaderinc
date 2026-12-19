// Sharpen only high-contrast paint transitions during significant magnification.
// Low-scale sprites use the original sample, and coverage never changes.
float magnified_ink_amount(vec4 center, float texels_per_pixel) {
	return center.a < 0.97 ? 0.0 : 1.0 - smoothstep(0.23, 0.69, texels_per_pixel);
}

vec3 magnified_ink(vec4 center, vec4 left, vec4 right, vec4 up, vec4 down, float amount) {
	// Treat uncovered neighbours as neutral; never pull invisible RGB inward.
	vec3 l = mix(center.rgb, left.rgb, smoothstep(0.88, 0.99, left.a));
	vec3 r = mix(center.rgb, right.rgb, smoothstep(0.88, 0.99, right.a));
	vec3 u = mix(center.rgb, up.rgb, smoothstep(0.88, 0.99, up.a));
	vec3 d = mix(center.rgb, down.rgb, smoothstep(0.88, 0.99, down.a));
	vec3 lo = min(center.rgb, min(min(l, r), min(u, d)));
	vec3 hi = max(center.rgb, max(max(l, r), max(u, d)));
	vec3 luma = vec3(0.2126, 0.7152, 0.0722);
	float contrast = dot(hi - lo, luma);
	float detail = dot(center.rgb - 0.25 * (l + r + u + d), luma);
	float correction = detail * 0.82 * amount * smoothstep(0.065, 0.25, contrast);
	// A neutral value adjustment keeps the brush colours. Local bounds remove
	// overshoot so ink cannot sprout light or dark ringing along the edge.
	float limit_lo = max(max(lo.r - center.r, lo.g - center.g), lo.b - center.b);
	float limit_hi = min(min(hi.r - center.r, hi.g - center.g), hi.b - center.b);
	return center.rgb + vec3(clamp(correction, limit_lo, limit_hi));
}
