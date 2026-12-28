shader_type canvas_item;
render_mode unshaded;

// The tab glyphs and footer were downsampled into the approved PNGs.
// Narrow only existing high-contrast opaque transitions inside those regions.
uniform bool tab_art = false;
// Only the half-size corrupted wand instance supplies this hue.
uniform float echo_hue = -1.0;
uniform bool echo_detail = false;
varying vec4 tint;
void vertex() { tint = COLOR; }
vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -0.33333333, 0.66666667, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0*d + 0.00001)), d / (q.x + 0.00001), q.x);
}
vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(0.0, 0.66666667, 0.33333333)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	bool footer = px.y > 352.0 && px.y < 385.0 && px.x > 28.0 && px.x < 290.0;
	vec4 c = texture(TEXTURE, UV);
	if ((tab_art || footer) && c.a > 0.98) {
		vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x, 0.0);
		vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
		vec4 a = texture(TEXTURE, UV - dx);
		vec4 b = texture(TEXTURE, UV + dx);
		vec4 d = texture(TEXTURE, UV - dy);
		vec4 e = texture(TEXTURE, UV + dy);
		vec3 lo = min(min(a.rgb,b.rgb),min(d.rgb,e.rgb));
		vec3 hi = max(max(a.rgb,b.rgb),max(d.rgb,e.rgb));
		float opaque = smoothstep(0.9, 1.0, min(min(a.a,b.a),min(d.a,e.a)));
		float contrast = smoothstep(0.16,0.42,dot(hi-lo,vec3(0.25,0.6,0.15)));
		vec3 delta = c.rgb - (a.rgb+b.rgb+d.rgb+e.rgb)*0.25;
		c.rgb = clamp(c.rgb + delta * (0.38 * opaque * contrast), min(lo,c.rgb), max(hi,c.rgb));
	}
	// Recolor only the violet UI chrome; preserve native value icons/buttons,
	// white lettering, alpha, and the original ordinary wand appearance.
	if (echo_hue >= 0.0) {
		vec3 hsv = rgb_to_hsv(c.rgb);
		float violet_mask = smoothstep(0.61, 0.68, hsv.x) * (1.0-smoothstep(0.86, 0.93, hsv.x)) * smoothstep(0.07, 0.22, hsv.y);
		// Rich but not fluorescent chrome. Warm hues keep their chroma:
		// orange is copper-orange, yellow is sun-gold rather than beige.
		float fill = smoothstep(0.31, 0.39, hsv.z) * (1.0 - smoothstep(0.50, 0.76, hsv.z));
		float body_value = 0.69;
		if (echo_hue > 0.04 && echo_hue < 0.20) body_value = 0.77;
		if (echo_hue > 0.25 && echo_hue < 0.55) body_value = 0.67;
		// A same-hue lower-contrast header keeps all tiny letters white.
		if (!echo_detail && px.y > 24.0 && px.y < 78.0 && px.x > 75.0 && px.x < 260.0) {
			body_value *= 1.0 - 0.13 * smoothstep(25.0,34.0,px.y) * (1.0-smoothstep(70.0,78.0,px.y));
		}
		if (echo_detail) body_value = 0.45;
		if (footer && px.x > 164.0 && px.x < 291.0) body_value = 0.45;
		float shade = mix(hsv.z + 0.04 * (1.0-hsv.z), body_value + (hsv.z-0.43)*0.38, fill);
		float saturation = clamp(mix(hsv.y, 0.78, fill), 0.0, 1.0);
		c.rgb = mix(c.rgb, hsv_to_rgb(vec3(echo_hue,saturation,clamp(shade,0.0,1.0))), violet_mask);
	}
	COLOR = c * tint;
}
