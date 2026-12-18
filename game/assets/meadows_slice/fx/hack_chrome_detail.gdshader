shader_type canvas_item;
render_mode unshaded;

// The tab glyphs and footer were downsampled into the approved PNGs.
// Narrow only existing high-contrast opaque transitions inside those regions.
uniform bool tab_art = false;
varying vec4 tint;
void vertex() { tint = COLOR; }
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
	COLOR = c * tint;
}
