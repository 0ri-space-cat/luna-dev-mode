shader_type canvas_item;
render_mode unshaded;

// The tab glyphs and footer were downsampled into the approved PNGs.
// Narrow only existing high-contrast opaque transitions inside those regions.
uniform bool tab_art = false;
// Only the half-size corrupted wand instance supplies this hue.
uniform float echo_hue = -1.0;
uniform bool echo_detail = false;
uniform vec3 echo_matte_rgb = vec3(.59,.51,.76);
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
		// A matte pastel color ramp follows the existing light/dark shapes.
		// White lettering and non-violet semantic icons stay white/unchanged.
		float shadow = clamp((.43-hsv.z)/.43,0.0,1.0);
		float light = clamp((hsv.z-.43)/.57,0.0,1.0);
		vec3 matte = mix(echo_matte_rgb,echo_matte_rgb*.68,shadow);
		matte = mix(matte,vec3(1.0),light*.36);
		if (echo_detail) matte = mix(matte,echo_matte_rgb*.72,.45);
		if (footer && px.x > 164.0 && px.x < 291.0) matte *= .82;
		c.rgb = mix(c.rgb,matte,violet_mask);
		// Keep a colored softened frame, not a fluorescent outline.
		if (!echo_detail && !tab_art) {
			vec2 size = 1.0/TEXTURE_PIXEL_SIZE;
			float edge_distance = min(min(px.x,size.x-px.x),min(px.y,size.y-px.y));
			float frame_edge = 1.0-smoothstep(16.0,23.0,edge_distance);
			c.rgb = mix(c.rgb,mix(echo_matte_rgb,vec3(1.0),.42),frame_edge*.70);
			c.a *= mix(.27,1.0,smoothstep(.45,.97,c.a));
		}
	}
	COLOR = c * tint;
}
